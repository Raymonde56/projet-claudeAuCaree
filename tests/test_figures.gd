extends TestCase
## Personnages : poses, foules et réactions à la simulation.

const TICK: float = 0.1
const AREA: AABB = AABB(Vector3.ZERO, Vector3(40.0, 3.0, 40.0))
const MAX_TRIANGLES: int = 1100
## Plus grand déplacement d'une articulation entre deux images de l'atlas, en mètres. Le coup de masse fait exception.
const MAX_JUMP: float = 0.1
const MODELS: Array[StringName] = [&"worker", &"robot", &"technician", &"saboteur", &"militiaman"]

var _factory: FactorySystem
var _network: NetworkSystem
var _sabotage: SabotageSystem
var _infiltration: InfiltrationSystem
var _smelter: Building
var _tick: int = 0


func _init() -> void:
	var zone: Zone = Zone.new()
	zone.size = Vector2i(24, 16)
	zone.start_credits = 100000
	zone.buildings = [{"type": &"core", "cell": Vector2i(12, 8), "rotation": 0}]
	_factory = FactorySystem.new(FactoryCatalog.load_from_file(), zone)
	_network = NetworkSystem.new(_factory)
	var mistrust: MistrustSystem = MistrustSystem.new()
	_sabotage = SabotageSystem.new(_factory, _network, mistrust, 7)
	_infiltration = InfiltrationSystem.new(_network, mistrust, _sabotage, 5)
	_smelter = _factory.place(&"smelter", Vector2i(15, 8), 0)
	_network.update_network()


func _make_operators() -> OperatorsView:
	var view: OperatorsView = OperatorsView.new()
	view.setup(_factory, _network, _sabotage, AREA)
	return view


func _solve(clip: FigureClips.Clip, phase: float) -> Array[Transform3D]:
	var parts: Array[Transform3D] = []
	parts.resize(FigureRig.PART_COUNT)
	parts.fill(Transform3D.IDENTITY)
	if FigureClips.is_robot(clip):
		FigureClips.pose_robot(clip, phase, parts)
	else:
		FigureRig.solve(FigureClips.pose_human(clip, phase), parts)
	return parts


func _get_clip(view: OperatorsView, state: StringName) -> FigureClips.Clip:
	_smelter.state = state
	view.refresh(view._time + TICK)
	var post: OperatorsView.Post = view._posts[_smelter.id]
	return (view.robots if post.is_robot else view.workers).get_clip(post.slot)


func test_models_use_known_parts() -> void:
	for model_id: StringName in MODELS:
		var arrays: Array = ModelLibrary.get_mesh(model_id).surface_get_arrays(0)
		var known: bool = true
		for uv: Vector2 in arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array:
			known = known and uv.y > 0.0 and uv.y < FigureRig.PART_COUNT and FactoryMaterials.TABLE.has(floori(uv.x))
		check(known, "%s : membre ou matière inconnu" % model_id)
		var triangles: int = (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		check(triangles <= MAX_TRIANGLES, "%s : %d triangles" % [model_id, triangles])


func test_shader_matches_the_rig() -> void:
	var code: String = FigureCrowd.SHADER.code
	check(code.contains("PART_COUNT = %d;" % FigureRig.PART_COUNT), "PART_COUNT")
	check(code.contains("MATERIAL_COUNT = %d;" % FactoryMaterials.Id.size()), "MATERIAL_COUNT")
	check(code.contains("SIGNAL = %d;" % FactoryMaterials.Id.SIGNAL), "SIGNAL")
	check(code.contains("CLOTH = %d;" % FactoryMaterials.Id.CLOTH), "CLOTH")
	check(FigureClips.Clip.size() <= FigureCrowd.CLIP_BASE, "trop de mouvements pour CLIP_BASE")
	check_equal(FigureRig.JOINTS.size(), FigureRig.PART_COUNT, "articulations")
	check_equal(FigureRig.ROBOT_JOINTS.size(), FigureRig.PART_COUNT, "articulations du robot")


func test_every_pose_is_valid_and_loops() -> void:
	for clip: FigureClips.Clip in FigureClips.Clip.values():
		var name: String = FigureClips.Clip.keys()[clip]
		var before: Array[Transform3D] = _solve(clip, 1.0 - 1.0 / PoseAtlas.FRAMES)
		var finite: bool = true
		var lowest: float = 1.0
		var jump: float = 0.0
		for frame: int in PoseAtlas.FRAMES:
			var parts: Array[Transform3D] = _solve(clip, float(frame) / PoseAtlas.FRAMES)
			for part: int in FigureRig.Part.TOOL_A:
				finite = finite and parts[part].is_finite() and absf(parts[part].basis.determinant() - 1.0) < 0.01
				jump = maxf(jump, parts[part].origin.distance_to(before[part].origin))
			if not FigureClips.is_robot(clip):
				lowest = minf(lowest, minf(parts[FigureRig.Part.FOOT_L].origin.y, parts[FigureRig.Part.FOOT_R].origin.y))
			before = parts
		check(finite, "%s : pose impossible" % name)
		check(lowest > FigureRig.ANKLE_HEIGHT - 0.003, "%s : un pied sous le sol" % name)
		check(clip == FigureClips.Clip.HIT or jump < MAX_JUMP, "%s : saut de %.3f m" % [name, jump])


func test_planted_foot_does_not_slide() -> void:
	for clip: FigureClips.Clip in FigureClips.GAITS:
		var stride: float = FigureClips.get_stride(clip)
		var duty: float = FigureClips.GAITS[clip][1]
		var first: float = _solve(clip, duty * 0.2)[FigureRig.Part.FOOT_L].origin.x + stride * duty * 0.2
		var last: float = _solve(clip, duty * 0.8)[FigureRig.Part.FOOT_L].origin.x + stride * duty * 0.8
		check(absf(first - last) < 0.012, "%s : le pied posé glisse de %.3f m" % [FigureClips.Clip.keys()[clip], absf(first - last)])


func test_crowd_reuses_places_and_keeps_the_phase() -> void:
	var crowd: FigureCrowd = FigureCrowd.new(&"worker", FigureRig.JOINTS, AREA)
	var slot: int = crowd.add(FigureClips.Clip.WORK, 0.25, 0.5, 0.0)
	crowd.commit(1.0)
	check(absf(crowd.get_phase(slot) - 0.75) < 0.001, "phase après une seconde")
	crowd.play(slot, FigureClips.Clip.WORK, 0.0, 0.1)
	check(absf(crowd.get_phase(slot) - 0.75) < 0.001, "changer de cadence ne fait pas sauter le geste")
	crowd.play(slot, FigureClips.Clip.WAIT, 0.5, 0.1)
	check_equal(crowd.get_clip(slot), FigureClips.Clip.WAIT, "mouvement")
	check(absf(crowd._buffer[slot * FigureCrowd.STRIDE + FigureCrowd.COLOR_AT] - 0.75) < 0.001, "le fondu part de la pose quittée")
	crowd.remove(slot)
	check_equal(crowd.get_count(), 0, "personnages")
	check_equal(crowd.add(FigureClips.Clip.WORK, 0.0, 1.0, 0.0), slot, "place réutilisée")
	for i: int in 40:
		crowd.add(FigureClips.Clip.WORK, 0.0, 1.0, 0.0)
	check_equal(crowd.get_count(), 41, "personnages après agrandissement")
	check_equal(crowd.multimesh.instance_count * FigureCrowd.STRIDE, crowd._buffer.size(), "taille du tampon")
	crowd.free()


func test_worker_shows_the_machine_state() -> void:
	var view: OperatorsView = _make_operators()
	check_equal(_get_clip(view, Building.RUNNING), FigureClips.Clip.WORK, "en marche")
	check_equal(_get_clip(view, Building.IDLE), FigureClips.Clip.WAIT, "en attente")
	check_equal(_get_clip(view, Building.UNLINKED), FigureClips.Clip.WAIT, "jamais reliée")
	check_equal(_get_clip(view, Building.BROKEN), FigureClips.Clip.WORRY, "épave")
	_network.cut_link(_network.get_links(_smelter)[0].id)
	_network.update_network()
	check_equal(_get_clip(view, Building.SLOWED), FigureClips.Clip.WORRY, "câble coupé")
	view.free()


func test_robot_never_worries() -> void:
	_factory.set_operator(_smelter.id, Building.ROBOT)
	var view: OperatorsView = _make_operators()
	var slot: int = view._posts[_smelter.id].slot
	check_equal(_get_clip(view, Building.RUNNING), FigureClips.Clip.ROBOT_WORK, "en marche")
	check_equal(view.robots._buffer[slot * FigureCrowd.STRIDE + FigureCrowd.COLOR_AT + 2], 1.0, "lampe allumée")
	check_equal(_get_clip(view, Building.IDLE), FigureClips.Clip.ROBOT_WAIT, "en attente")
	check_equal(_get_clip(view, Building.BROKEN), FigureClips.Clip.ROBOT_OFF, "épave")
	check_equal(view.robots._buffer[slot * FigureCrowd.STRIDE + FigureCrowd.COLOR_AT + 2], 0.0, "lampe éteinte")
	view.free()


func test_replaced_worker_walks_away_and_scares_the_others() -> void:
	var neighbour: Building = _factory.place(&"smelter", Vector2i(15, 11), 0)
	_network.update_network()
	neighbour.state = Building.RUNNING
	var view: OperatorsView = _make_operators()
	_smelter.state = Building.RUNNING
	view.refresh(TICK)
	_factory.set_operator(_smelter.id, Building.ROBOT)
	for i: int in 10:
		view.refresh((i + 2) * TICK)
	check_equal(view.robots.get_count(), 1, "robots")
	check_equal(view.workers.get_count(), 2, "le voisin et celui qui part")
	check_equal(view.workers.get_clip(view._posts[neighbour.id].slot), FigureClips.Clip.WORRY, "le voisin a vu")
	for i: int in 800:
		view.refresh((i + 12) * TICK)
	check_equal(view.workers.get_count(), 1, "il a quitté l'usine")
	check_equal(view.workers.get_clip(view._posts[neighbour.id].slot), FigureClips.Clip.WORK, "le voisin a repris")
	_factory.remove(_smelter.id)
	check_equal(view.robots.get_count(), 0, "le robot part avec sa machine")
	view.free()


func test_worker_avoids_the_belts() -> void:
	_factory.place(&"conveyor", _smelter.cell + Vector2i.DOWN, 3)
	var view: OperatorsView = _make_operators()
	check_equal(view._posts[_smelter.id].side, 2, "de l'autre côté du tapis")
	_factory.place(&"conveyor", _smelter.cell + Vector2i.UP, 1)
	view.refresh(TICK)
	check_equal(view._posts[_smelter.id].side, 3, "derrière la machine")
	view.free()


func test_visitors_follow_their_state() -> void:
	var operators: OperatorsView = _make_operators()
	var view: VisitorsView = VisitorsView.new()
	view.setup(_sabotage, _infiltration, _factory, _network, operators, 0.8, AREA)
	var saboteur: Saboteur = _sabotage.send_saboteur(true)
	_infiltration.send_technician()
	check_equal(view.saboteurs.get_count(), 1, "saboteurs")
	check_equal(view.technicians.get_count(), 1, "techniciens")
	var seen: Dictionary[FigureClips.Clip, bool] = {}
	for i: int in 400:
		_tick += 1
		_network.step(_tick, TICK)
		_sabotage.step(_tick, TICK)
		view.refresh(_tick * TICK, 1.0, TICK)
		if view._figures.has(saboteur.id):
			seen[view.saboteurs.get_clip(view._figures[saboteur.id].walker.slot)] = true
	for clip: FigureClips.Clip in [FigureClips.Clip.SNEAK_HAMMER, FigureClips.Clip.HIT, FigureClips.Clip.FLEE]:
		check(seen.has(clip), "%s jamais joué" % FigureClips.Clip.keys()[clip])
	check_equal(view.saboteurs.get_count(), 0, "saboteur sorti")
	view.free()
	operators.free()


func test_resumed_game_shows_the_visitors() -> void:
	_sabotage.send_saboteur(false)
	_infiltration.send_technician()
	var operators: OperatorsView = _make_operators()
	var view: VisitorsView = VisitorsView.new()
	view.setup(_sabotage, _infiltration, _factory, _network, operators, 0.8, AREA)
	check_equal(view.saboteurs.get_count() + view.technicians.get_count(), 2, "visiteurs déjà présents")
	view.free()
	operators.free()
