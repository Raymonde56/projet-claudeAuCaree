extends TestCase
## Personnages : poses, foules et réactions à la simulation.

const MilitiaView: GDScript = preload("res://gameplay/proto/proto_militia_view.gd")
const TICK: float = 0.1
const AREA: AABB = AABB(Vector3.ZERO, Vector3(40.0, 3.0, 40.0))
const MAX_TRIANGLES: int = 12500
## Plus grand déplacement d'une articulation entre deux images de l'atlas, en mètres. Le coup de masse fait exception.
const MAX_JUMP: float = 0.1
## Au-delà, un poignet ou un avant-bras se casse.
const MAX_WRIST_BEND: float = deg_to_rad(65.0)
const MAX_WRIST_TWIST: float = deg_to_rad(125.0)
## Comme GRIP dans assets/modeles/source/construire.py.
const HANDLE_RADIUS: float = 0.009
## Rayon d'un câble électrique, en mètres.
const CABLE_RADIUS: float = 0.032
## Du menton à la racine des cheveux, sur le modèle de l'ouvrier.
const FACE_LENGTH: float = 0.080
const MODELS: Array[StringName] = [&"worker", &"robot", &"technician", &"saboteur", &"militiaman", &"villager", &"console"]

var _factory: FactorySystem
var _network: NetworkSystem
var _sabotage: SabotageSystem
var _infiltration: InfiltrationSystem
var _smelter: Building
var _tick: int = 0
var _rest_joints: Array[Vector3] = FigureRig.get_rest_joints()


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


# Mouvement une fois l'opérateur installé : il a pu se réfugier, ou revenir à pied.
func _get_clip(view: OperatorsView, state: StringName) -> FigureClips.Clip:
	_smelter.state = state
	for i: int in 40:
		view.refresh(view._time + TICK)
	var post: OperatorsView.Post = view._posts[_smelter.id]
	return (view.robots if post.is_robot else view.workers).get_clip(post.slot)


func test_models_use_known_parts() -> void:
	for model_id: StringName in MODELS:
		var arrays: Array = ModelLibrary.get_mesh(model_id).surface_get_arrays(0)
		var known: bool = true
		for second: Vector2 in arrays[Mesh.ARRAY_TEX_UV2] as PackedVector2Array:
			known = known and second.x > 0.0 and second.x < FigureRig.PART_COUNT and second.y > -0.01 and second.y < 1.01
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
		var duty: float = FigureClips.GAITS[clip][2]
		# À plat, entre l'attaque du talon et le départ de la pointe.
		var first: float = _solve(clip, duty * 0.25)[FigureRig.Part.FOOT_L].origin.x + stride * duty * 0.25
		var last: float = _solve(clip, duty * 0.5)[FigureRig.Part.FOOT_L].origin.x + stride * duty * 0.5
		check(absf(first - last) < 0.004, "%s : le pied posé glisse de %.3f m" % [FigureClips.Clip.keys()[clip], absf(first - last)])


func test_hands_hold_without_breaking_a_wrist() -> void:
	for clip: FigureClips.Clip in FigureClips.Clip.values():
		if FigureClips.is_robot(clip):
			continue
		var gap: float = 0.0
		var slant: float = 0.0
		var bend: float = 0.0
		var twist: float = 0.0
		for frame: int in PoseAtlas.FRAMES:
			var phase: float = float(frame) / PoseAtlas.FRAMES
			var pose: FigurePose = FigureClips.pose_human(clip, phase)
			var parts: Array[Transform3D] = _solve(clip, phase)
			for side: int in 2:
				var forearm: Transform3D = parts[FigureRig.Part.FOREARM_L if side == 0 else FigureRig.Part.FOREARM_R]
				var hand: Transform3D = parts[FigureRig.Part.HAND_L if side == 0 else FigureRig.Part.HAND_R]
				var target: Vector3 = pose.hand_l if side == 0 else pose.hand_r
				var bar: Vector3 = (pose.thumb_l if side == 0 else pose.thumb_r).normalized()
				if pose.hands_follow_torso:
					target = pose.get_torso() * (target - FigureRig.JOINTS[FigureRig.Part.TORSO])
				var palm: float = 1.0 if side == 0 else -1.0
				var hold: Vector2 = FigureRig.get_hold(pose.grip_l if side == 0 else pose.grip_r)
				gap = maxf(gap, target.distance_to(hand * Vector3(0.0, -hold.x, hold.y * palm)))
				if (pose.grip_l if side == 0 else pose.grip_r) >= 1.0:
					slant = maxf(slant, hand.basis.x.angle_to(bar))
				bend = maxf(bend, hand.basis.y.angle_to(forearm.basis.y))
				twist = maxf(twist, 2.0 * absf(forearm.basis.x.signed_angle_to(hand.basis.x.slide(forearm.basis.y), forearm.basis.y)))
		var name: String = FigureClips.Clip.keys()[clip]
		check(gap < 0.004, "%s : une main à %.3f m de sa prise" % [name, gap])
		check(slant < FigureRig.GRIP_TILT + 0.01, "%s : manche en travers du poing, %.0f°" % [name, rad_to_deg(slant)])
		check(bend < MAX_WRIST_BEND, "%s : poignet plié de %.0f°" % [name, rad_to_deg(bend)])
		check(twist < MAX_WRIST_TWIST, "%s : avant-bras tordu de %.0f°" % [name, rad_to_deg(twist)])


# Les doigts entourent le manche et le touchent, sans y entrer de plus de deux millimètres.
func test_closed_hand_wraps_the_handle() -> void:
	var parts: Array[Transform3D] = _solve(FigureClips.Clip.CUT, 0.0)
	var arrays: Array = ModelLibrary.get_mesh(&"saboteur").surface_get_arrays(0)
	var hand: Transform3D = parts[FigureRig.Part.HAND_R]
	var closest: float = 1.0
	var around: Array[bool] = [false, false, false, false]
	for i: int in arrays[Mesh.ARRAY_VERTEX].size():
		var part: int = floori(arrays[Mesh.ARRAY_TEX_UV][i].y)
		if part < FigureRig.Part.HAND_R or part > FigureRig.Part.THUMB_TIP_R:
			continue
		var point: Vector3 = hand.affine_inverse() * _get_vertex(arrays, i, parts) - Vector3(0.0, -FigureRig.GRIP.x, -FigureRig.GRIP.y)
		var flat: Vector2 = Vector2(point.y, point.z)
		closest = minf(closest, flat.length())
		if flat.length() < HANDLE_RADIUS + 0.004:
			around[wrapi(roundi(flat.angle() / (PI / 2.0)), 0, 4)] = true
	check(closest > HANDLE_RADIUS - 0.0025, "la main entre dans le manche : %.4f" % closest)
	check(not around.has(false), "un côté du manche n'est pas tenu : %s" % [around])


# Même calcul que personnage.gdshader : modèle aux bras écartés, peau qui tourne autour de l'articulation commune.
func _get_vertex(arrays: Array, index: int, parts: Array[Transform3D]) -> Vector3:
	var rest: Vector3 = arrays[Mesh.ARRAY_VERTEX][index]
	var part: int = floori(arrays[Mesh.ARRAY_TEX_UV][index].y)
	var second: Vector2 = arrays[Mesh.ARRAY_TEX_UV2][index]
	var here: Transform3D = _from_rest(part, parts)
	if second.y <= 0.01:
		return here * rest
	var other: int = floori(second.x)
	var there: Transform3D = _from_rest(other, parts)
	var hinge: Vector3 = _rest_joints[maxi(part, other)]
	var size: float = here.basis.get_scale().x
	var turn: Quaternion = here.basis.get_rotation_quaternion().slerp(there.basis.get_rotation_quaternion(), second.y)
	return (here * hinge).lerp(there * hinge, second.y) + turn * (rest - hinge) * size


# Du modèle au corps posé, pour un membre.
func _from_rest(part: int, parts: Array[Transform3D]) -> Transform3D:
	return parts[part] * Transform3D(FigureRig.get_rest_turn(part).inverse(), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -_rest_joints[part])


# Quelques centaines de câbles tirés au hasard, à toutes les hauteurs et pentes que le jeu peut donner : vus dans le monde, les deux
# tranchants touchent le câble, de part et d'autre, puis y mordent. Aucune hauteur n'est écrite ici : tout vient du tracé.
func test_cutter_bites_any_cable() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 11
	var blades: Array[Array] = _get_blades()
	var footing: Footing = Footing.new(_factory, _network)
	var link: NetworkLink = _network.get_links(_smelter)[0]
	var worst_touch: float = 0.0
	var steepest: float = 0.0
	for i: int in 300:
		var from: Vector3 = Vector3(random.randf_range(3.0, 9.0), random.randf_range(0.55, 0.85), random.randf_range(3.0, 12.0))
		var way: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, random.randf_range(0.0, TAU)) * random.randf_range(0.8, 5.0)
		way.y = clampf(random.randf_range(-0.4, 0.4) * way.length(), 0.5 - from.y, 0.9 - from.y)
		footing.routes.get_path(link)
		footing.routes._routes[link.id].path = CablePath.new(from, from + way)
		var stance: WorkStance = WorkStance.to_cut(footing, link, Vector2(from.x, from.z), VisitorsView.SIZE)
		steepest = maxf(steepest, absf(stance.cable_slope))
		var gap: float = _check_bite(footing, link, stance, blades, "câble %d (%.2f m, pente %.0f°)" % [i, stance.cable_height * VisitorsView.SIZE, rad_to_deg(stance.cable_slope)])
		worst_touch = maxf(worst_touch, gap)
	check(steepest > deg_to_rad(15.0), "pentes trop douces pour éprouver la pince : %.0f°" % rad_to_deg(steepest))
	check(worst_touch < 0.004, "une lame à %.4f m du câble" % worst_touch)


# Les vrais tracés d'usines tirées au hasard : bornes, machines à contourner, câbles qui enjambent.
func test_cutter_bites_the_cables_of_real_factories() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 5
	for i: int in 70:
		var cell: Vector2i = Vector2i(random.randi_range(1, 22), random.randi_range(1, 14))
		if _factory.get_building_at(cell) == null:
			_factory.place([&"smelter", &"relay", &"relay", &"generator", &"floodlight"][random.randi_range(0, 4)], cell, random.randi_range(0, 3))
			_network.update_network()
	var blades: Array[Array] = _get_blades()
	var footing: Footing = Footing.new(_factory, _network)
	check(_network.links.size() > 25, "câbles : %d" % _network.links.size())
	for link: NetworkLink in _network.links.values():
		var stance: WorkStance = WorkStance.to_cut(footing, link, Vector2(link.from.cell), VisitorsView.SIZE)
		var gap: float = _check_bite(footing, link, stance, blades, "câble %s vers %s" % [link.from.cell, link.to.cell])
		# Un câble qui enjambe une machine est trop raide pour que les lames soient d'équerre : elles le serrent un peu de biais.
		check(gap < (0.012 if footing.routes.get_path(link).is_raised() else 0.004), "câble %s vers %s : une lame à %.4f m" % [link.from.cell, link.to.cell, gap])


# Sommets de chaque moitié de la pince, dans le modèle.
func _get_blades() -> Array[Array]:
	var arrays: Array = ModelLibrary.get_mesh(&"saboteur").surface_get_arrays(0)
	var blades: Array[Array] = [[], []]
	for i: int in arrays[Mesh.ARRAY_VERTEX].size():
		var part: int = floori(arrays[Mesh.ARRAY_TEX_UV][i].y)
		var point: Vector3 = arrays[Mesh.ARRAY_VERTEX][i] - FigureRig.JOINTS[FigureRig.Part.TOOL_A]
		if part == FigureRig.Part.TOOL_A:
			blades[0].append(point)
		elif part == FigureRig.Part.TOOL_C:
			blades[1].append(arrays[Mesh.ARRAY_VERTEX][i] - FigureRig.JOINTS[FigureRig.Part.TOOL_C])
	return blades


# Place le saboteur comme le fait VisitorsView et mesure dans le monde. Renvoie l'écart entre les lames ouvertes et le câble.
func _check_bite(footing: Footing, link: NetworkLink, stance: WorkStance, blades: Array[Array], name: String) -> float:
	var turn: Basis = Basis(Vector3.UP, FigureWalker.get_heading(stance.facing)).scaled(Vector3.ONE * VisitorsView.SIZE)
	var figure: Transform3D = Transform3D(turn, Vector3(stance.place.x, footing.get_ground(stance.place), stance.place.y))
	var ahead: Vector2 = stance.place + stance.facing * FigureClips.CUT_REACH * VisitorsView.SIZE
	# Point du câble pris entre les lames : le plus proche de l'aplomb de la pince.
	var path: CablePath = footing.routes.get_path(link)
	var u: float = 0.0
	for i: int in 2001:
		var place: Vector3 = path.get_point(i / 2000.0)
		var nearest: Vector3 = path.get_point(u)
		if Vector2(place.x, place.z).distance_to(ahead) < Vector2(nearest.x, nearest.z).distance_to(ahead):
			u = i / 2000.0
	var cable: Vector3 = path.get_point(u)
	var along: Vector3 = (path.get_point(u + 0.005) - path.get_point(u - 0.005)).normalized()
	check(Vector2(cable.x, cable.z).distance_to(ahead) < 0.005, "%s : la pince est à côté" % name)
	var widest: float = 0.0
	for phase: float in [0.05, 0.35]:
		var pose: FigurePose = FigureClips.pose_cut(phase, stance.cable_height, stance.cable_slope)
		var parts: Array[Transform3D] = []
		parts.resize(FigureRig.PART_COUNT)
		FigureRig.solve(pose, parts)
		var contacts: Array[Vector3] = []
		for half: int in 2:
			var blade: Transform3D = figure * parts[FigureRig.Part.TOOL_A if half == 0 else FigureRig.Part.TOOL_C]
			var contact: Vector3 = Vector3.INF
			for point: Vector3 in blades[half]:
				var away: Vector3 = blade * point - cable
				away -= along * away.dot(along)
				if away.length() < contact.length():
					contact = away
			contacts.append(contact)
			widest = maxf(widest, contact.length() - CABLE_RADIUS)
			if phase > 0.3:
				check(contact.length() < CABLE_RADIUS, "%s : la lame %d ne mord pas" % [name, half])
			check(contact.length() > CABLE_RADIUS - 0.016, "%s : la lame %d traverse le câble" % [name, half])
		check(contacts[0].dot(contacts[1]) < 0.0, "%s : le câble n'est pas entre les lames" % name)
		for side: int in 2:
			var hand: Transform3D = parts[FigureRig.Part.HAND_L if side == 0 else FigureRig.Part.HAND_R]
			var fist: Vector3 = hand * Vector3(0.0, -FigureRig.GRIP.x, FigureRig.GRIP.y * (1.0 if side == 0 else -1.0))
			var grip_gap: float = fist.distance_to(pose.hand_l if side == 0 else pose.hand_r)
			check(grip_gap < 0.004, "%s : une main à %.3f m du manche" % [name, grip_gap])
	return widest


# Pendant l'approche, les lames ouvertes passent de part et d'autre du câble sans jamais le traverser.
func test_open_blades_never_cross_the_cable() -> void:
	var blades: Array[Array] = _get_blades()
	for height: float in [0.47, 0.52, 0.58, 0.66]:
		for slope: float in [FigureClips.CUT_SLOPES.x, 0.0, 0.25, FigureClips.CUT_SLOPES.y]:
			var center: Vector3 = Vector3(FigureClips.CUT_REACH, height, 0.0)
			var along: Vector3 = Basis(Vector3.RIGHT, -slope).z
			for frame: int in 24:
				var pose: FigurePose = FigureClips.pose_reach(frame / 24.0, height, slope)
				var name: String = "câble à %.2f, pente %.1f, image %d" % [height, slope, frame]
				var nearest: float = 1.0
				for half: int in 2:
					var blade: Transform3D = Transform3D(pose.tool_a_turn, pose.tool_a) if half == 0 else pose.get_tool_c()
					for point: Vector3 in blades[half]:
						var away: Vector3 = blade * point - center
						nearest = minf(nearest, (away - along * away.dot(along)).length())
				check(nearest > CABLE_RADIUS / VisitorsView.SIZE - 0.004, "%s : une lame entre de %.4f m" % [name, CABLE_RADIUS / VisitorsView.SIZE - nearest])
				var parts: Array[Transform3D] = []
				parts.resize(FigureRig.PART_COUNT)
				FigureRig.solve(pose, parts)
				for side: int in 2:
					var hand: Transform3D = parts[FigureRig.Part.HAND_L if side == 0 else FigureRig.Part.HAND_R]
					var fist: Vector3 = hand * Vector3(0.0, -FigureRig.GRIP.x, FigureRig.GRIP.y * (1.0 if side == 0 else -1.0))
					check(fist.distance_to(pose.hand_l if side == 0 else pose.hand_r) < 0.006, "%s : une main lâche la pince" % name)


# Un geste sur mesure est bien celui que lit la carte graphique, même quand tous les emplacements ont déjà servi.
func test_fitted_cuts_are_written_in_the_atlas() -> void:
	for i: int in PoseAtlas.FITTED_CLIPS + 3:
		var height: float = 0.45 + i * 0.01
		var clip: int = PoseAtlas.fit_cut(height, 0.1)
		check(clip < FigureCrowd.CLIP_BASE, "numéro de geste trop grand : %d" % clip)
		check_equal(PoseAtlas.fit_cut(height, 0.1), clip, "même câble, même geste")
		var wanted: Vector3 = FigureClips.pose_cut(0.25, height, 0.1).tool_a
		var texel: Color = PoseAtlas._image.get_pixel(FigureRig.Part.TOOL_A * 2 + 1, clip * PoseAtlas.FRAMES + PoseAtlas.FRAMES / 4)
		check(Vector3(texel.r, texel.g, texel.b).distance_to(wanted) < 0.0001, "pose du câble à %.2f" % height)


# Une vraie main : le majeur est un peu plus court que la paume, et la main entière pas plus longue que le visage.
func test_hands_have_human_proportions() -> void:
	for model_id: StringName in [&"worker", &"technician", &"saboteur", &"militiaman"]:
		var arrays: Array = ModelLibrary.get_mesh(model_id).surface_get_arrays(0)
		for first: int in [FigureRig.Part.HAND_L, FigureRig.Part.HAND_R]:
			var way: Vector3 = (_rest_joints[first + 1] - _rest_joints[first]).normalized()
			var palm: float = _rest_joints[first].distance_to(_rest_joints[first + 1])
			var reach: float = 0.0
			for i: int in arrays[Mesh.ARRAY_VERTEX].size():
				var part: int = floori(arrays[Mesh.ARRAY_TEX_UV][i].y)
				if part == first + 1 or part == first + 2:
					reach = maxf(reach, (arrays[Mesh.ARRAY_VERTEX][i] - _rest_joints[first]).dot(way))
			var finger: float = reach - palm
			check(finger > palm * 0.65 and finger < palm * 1.0, "%s : doigts de %.0f mm pour une paume de %.0f mm" % [model_id, finger * 1000.0, palm * 1000.0])
			check(reach < FACE_LENGTH * 1.1, "%s : main de %.0f mm" % [model_id, reach * 1000.0])


func test_robot_holds_the_lever() -> void:
	for frame: int in PoseAtlas.FRAMES:
		var parts: Array[Transform3D] = _solve(FigureClips.Clip.ROBOT_WORK, float(frame) / PoseAtlas.FRAMES)
		var bar: Vector3 = parts[FigureRig.Part.TOOL_A] * Vector3(0.0, FigureClips.LEVER_LENGTH, 0.0)
		var claw: Vector3 = parts[FigureRig.RobotPart.CLAW] * Vector3(0.0, -FigureRig.CLAW_LENGTH, 0.0)
		check(bar.distance_to(claw) < 0.005, "pince à %.3f m du levier" % bar.distance_to(claw))


# La pointe reste sur la vraie vis du modèle, de tous les côtés du noyau, pendant tout le geste.
func test_screwdriver_turns_a_screw_of_the_core() -> void:
	var core: Building = _network.get_core()
	var shape: MachineShape = MachineShape.get_shape(core.type.id)
	var footing: Footing = Footing.new(_factory, _network)
	for side: int in 4:
		var way: Vector2 = Vector2.RIGHT.rotated(side * PI / 2.0)
		var stance: WorkStance = WorkStance.to_repair(footing, core, Vector2(core.cell) + way * 2.0, VisitorsView.SIZE)
		var figure: Transform3D = _place_figure(stance, footing)
		for frame: int in 24:
			var pose: FigurePose = FigureClips.pose_human(FigureClips.Clip.REPAIR, frame / 24.0)
			var tip: Vector3 = figure * (pose.tool_b + pose.tool_b_turn.y * FigureClips.SCREWDRIVER) - Vector3(core.cell.x, 0.0, core.cell.y)
			var ahead: Vector3 = Vector3(stance.facing.x, 0.0, stance.facing.y)
			var gap: float = shape.get_distance(tip - ahead * 0.2, ahead) - 0.2
			check(absf(gap) < 0.004, "côté %d : pointe à %.3f m de la vis" % [side, gap])
			# Au bord de la vis, la surface est plus loin : c'est bien une tête de vis, pas la trappe.
			var beside: float = shape.get_distance(tip - ahead * 0.2 + Vector3.UP * 0.04, ahead) - 0.2
			check(beside - gap > 0.005, "côté %d : pas de vis sous la pointe" % side)


# Chaque machine que l'on peut casser, dans les quatre sens, abordée de partout : la face de la masse touche la vraie tôle.
func test_hammer_lands_on_every_machine() -> void:
	var types: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/militia.json"))["breakable"]
	types.append_array(JSON.parse_string(FileAccess.get_file_as_string("res://data/sabotage.json"))["breakable"])
	var face: Array[Vector3] = _get_hammer_face()
	for i: int in types.size():
		var type_id: StringName = StringName(types[i])
		var shape: MachineShape = MachineShape.get_shape(type_id)
		var building: Building = Building.new()
		building.id = 1000 + i
		building.type = _factory.catalog.types[type_id]
		building.cell = Vector2i(5, 4)
		building.rotation_steps = i % 4
		var footing: Footing = Footing.new(_factory, _network)
		for angle: int in 12:
			var from: Vector2 = Vector2(building.cell) + Vector2.RIGHT.rotated(angle * TAU / 12.0) * 2.0
			var stance: WorkStance = WorkStance.to_hit(footing, building, from, VisitorsView.SIZE)
			var world: Transform3D = Transform3D(Basis(Vector3.UP, -building.rotation_steps * PI / 2.0), Vector3(building.cell.x, 0.0, building.cell.y))
			var figure: Transform3D = world.affine_inverse() * _place_figure(stance, footing)
			var parts: Array[Transform3D] = []
			parts.resize(FigureRig.PART_COUNT)
			FigureRig.solve(FigureClips.pose_hit(0.0, stance.hit_height, stance.hit_lean), parts)
			var hammer: Transform3D = figure * parts[FigureRig.Part.TOOL_B]
			var way: Vector3 = hammer.basis.x.normalized()
			var nearest: float = 1.0
			for point: Vector3 in face:
				nearest = minf(nearest, shape.get_distance(hammer * point - way * 0.1, way) - 0.1)
			# Un choc enfonce la tôle : un centimètre au plus.
			check(nearest < 0.005 and nearest > -0.012, "%s : masse à %.3f m de la tôle" % [type_id, nearest])
			var contact: Vector3 = world.affine_inverse() * stance.hit_point
			check(contact.distance_to(hammer * FigureClips.HAMMER_FACE) < 0.004, "%s : étincelles loin du coup" % type_id)
			# Armée, puis en pleine chute, la masse est dehors et les deux poings la tiennent.
			for phase: float in [0.0, 0.05, 0.3, 0.6, 0.8, 0.9, 0.97]:
				var pose: FigurePose = FigureClips.pose_hit(phase, stance.hit_height, stance.hit_lean)
				FigureRig.solve(pose, parts)
				var loose: float = HammerStrikes.get_grip_gap(pose, parts)
				check(loose < 0.005, "%s : un poing à %.3f m du manche (%.2f)" % [type_id, loose, phase])
				for hand: Vector2i in [Vector2i(FigureRig.Part.HAND_L, FigureRig.Part.FOREARM_L), Vector2i(FigureRig.Part.HAND_R, FigureRig.Part.FOREARM_R)]:
					var bend: float = parts[hand.x].basis.y.angle_to(parts[hand.y].basis.y)
					check(bend < MAX_WRIST_BEND, "%s : poignet plié de %.0f° (%.2f, manche %.1f)" % [type_id, rad_to_deg(bend), phase, stance.hit_lean])
				hammer = figure * parts[FigureRig.Part.TOOL_B]
				check(not shape.is_crossed(hammer * HammerStrikes.HANDLE_END, hammer * HammerStrikes.HANDLE_TOP)
						and not shape.is_crossed(hammer * HammerStrikes.HEAD_BACK, hammer * HammerStrikes.HEAD_FRONT),
						"%s : la masse traverse la machine avant l'impact (%.2f)" % [type_id, phase])
		check(HammerStrikes.get_strikes(type_id, VisitorsView.SIZE).size() > 1, "%s : une seule place pour frapper" % type_id)


# Points répartis sur la face avant de la masse, dans son repère, d'après les sommets du modèle.
func _get_hammer_face() -> Array[Vector3]:
	var arrays: Array = ModelLibrary.get_mesh(&"militiaman").surface_get_arrays(0)
	var half: float = 0.0
	for i: int in arrays[Mesh.ARRAY_VERTEX].size():
		var point: Vector3 = arrays[Mesh.ARRAY_VERTEX][i] - FigureRig.JOINTS[FigureRig.Part.TOOL_B]
		if floori(arrays[Mesh.ARRAY_TEX_UV][i].y) == FigureRig.Part.TOOL_B and absf(point.x - FigureClips.HAMMER_FACE.x) < 0.001:
			half = maxf(half, absf(point.z))
	check(half > 0.015, "face de la masse introuvable dans le modèle")
	var points: Array[Vector3] = []
	for y: int in range(-4, 5):
		for z: int in range(-4, 5):
			points.append(FigureClips.HAMMER_FACE + Vector3(0.0, y, z) / 4.0 * half)
	return points


func _place_figure(stance: WorkStance, footing: Footing) -> Transform3D:
	var turn: Basis = Basis(Vector3.UP, FigureWalker.get_heading(stance.facing)).scaled(Vector3.ONE * VisitorsView.SIZE)
	return Transform3D(turn, Vector3(stance.place.x, footing.get_ground(stance.place), stance.place.y))


# Tous les sommets, comme dans personnage.gdshader : rien sous le sol, rien dans le pupitre.
func test_bodies_stay_above_ground_and_out_of_the_console() -> void:
	var desk: AABB = AABB(Vector3(0.181, 0.0, -0.06), Vector3(0.078, 0.15, 0.12))
	var models: Dictionary[StringName, Array] = {
		&"worker": [FigureClips.Clip.WORK, FigureClips.Clip.WAIT, FigureClips.Clip.WORRY, FigureClips.Clip.TRUDGE],
		&"technician": [FigureClips.Clip.STRIDE, FigureClips.Clip.REPAIR],
		&"saboteur": [FigureClips.Clip.SNEAK, FigureClips.Clip.SNEAK_HAMMER, FigureClips.Clip.HIT, FigureClips.Clip.CUT, FigureClips.Clip.FLEE],
		&"villager": [FigureClips.Clip.PULL, FigureClips.Clip.WALK, FigureClips.Clip.TRUDGE],
	}
	for model_id: StringName in models:
		var arrays: Array = ModelLibrary.get_mesh(model_id).surface_get_arrays(0)
		for clip: FigureClips.Clip in models[model_id]:
			var lowest: float = 1.0
			var inside: int = 0
			for frame: int in 6:
				var parts: Array[Transform3D] = _solve(clip, frame / 6.0)
				var pose: FigurePose = FigureClips.pose_human(clip, frame / 6.0)
				var hidden: Dictionary[int, bool] = {
					FigureRig.Part.TOOL_A: pose.tool_a_scale == 0.0, FigureRig.Part.TOOL_B: pose.tool_b_scale == 0.0, FigureRig.Part.TOOL_C: pose.tool_a_scale == 0.0,
				}
				for i: int in range(0, arrays[Mesh.ARRAY_VERTEX].size(), 3):
					var part: int = floori(arrays[Mesh.ARRAY_TEX_UV][i].y)
					if hidden.get(part, false):
						continue
					var point: Vector3 = _get_vertex(arrays, i, parts)
					lowest = minf(lowest, point.y)
					inside += int(model_id == &"worker" and clip != FigureClips.Clip.TRUDGE and desk.has_point(point))
			check(lowest > -0.006, "%s : %.3f m sous le sol" % [FigureClips.Clip.keys()[clip], -lowest])
			check_equal(inside, 0, "%s : sommets dans le pupitre" % FigureClips.Clip.keys()[clip])


func test_crowd_reuses_places_and_keeps_the_phase() -> void:
	var crowd: FigureCrowd = FigureCrowd.new(&"worker", FigureRig.get_rest_joints(), AREA)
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
	crowd.place(slot, Transform3D.IDENTITY)
	for i: int in 40:
		crowd.place(crowd.add(FigureClips.Clip.WORK, 0.0, 1.0, 0.0), Transform3D.IDENTITY)
	check_equal(crowd.get_count(), 41, "personnages après agrandissement")
	check_equal(crowd.multimesh.instance_count * FigureCrowd.STRIDE, crowd._buffer.size(), "taille du tampon")
	crowd.commit(2.0)
	check_equal(crowd.count_by_tier().reduce(func(sum: int, count: int) -> int: return sum + count), 41, "chaque personnage est dessiné une seule fois")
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


func test_worker_moves_when_a_belt_takes_his_place() -> void:
	var view: OperatorsView = _make_operators()
	var post: OperatorsView.Post = view._posts[_smelter.id]
	check(post.stance.place.y > _smelter.cell.y + 0.5, "à droite de la machine")
	for x: int in range(-1, 2):
		_factory.place(&"conveyor", _smelter.cell + Vector2i(x, 1), 0)
	view.refresh(TICK)
	check(post.walker != null, "il s'en va à pied")
	for i: int in 60:
		view.refresh((i + 2) * TICK)
	check(post.walker == null, "il est arrivé")
	check(post.stance.place.y < _smelter.cell.y - 0.5, "de l'autre côté")
	_check_posts(view)
	view.free()


func test_worker_flees_the_hammer_and_comes_back() -> void:
	var view: OperatorsView = _make_operators()
	var post: OperatorsView.Post = view._posts[_smelter.id]
	var saboteur: Saboteur = _sabotage.send_saboteur(true)
	saboteur.building = _smelter
	saboteur.position = Vector2(_smelter.cell) + Vector2.DOWN
	for i: int in 30:
		view.refresh((i + 1) * TICK)
	check(post.refuge != null and post.walker == null, "réfugié")
	check(post.refuge.place.distance_to(_smelter.cell) > 1.4, "à distance")
	saboteur.position = Vector2.ZERO
	for i: int in 60:
		view.refresh((i + 40) * TICK)
	check(post.refuge == null and post.walker == null, "revenu au poste")
	view.free()


# Des centaines d'usines tirées au hasard : un opérateur n'est jamais dans un bâtiment s'il reste un côté libre.
func test_posts_are_clear_in_any_factory() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 3
	for x: int in range(1, 23, 1):
		for y: int in range(1, 15, 1):
			var cell: Vector2i = Vector2i(x, y)
			if _factory.get_building_at(cell) == null and random.randf() < 0.4:
				var type: StringName = [&"smelter", &"conveyor", &"conveyor", &"relay", &"floodlight"][random.randi_range(0, 4)]
				_factory.place(type, cell, random.randi_range(0, 3))
	var view: OperatorsView = _make_operators()
	for i: int in 200:
		view.refresh((i + 1) * TICK)
	_check_posts(view)
	view.free()


func _check_posts(view: OperatorsView) -> void:
	for id: int in view._posts:
		var building: Building = _factory.buildings[id]
		var has_free_side: bool = false
		for side: int in WorkStance.SIDES:
			var next: Vector2i = building.cell + Building.DIRECTIONS[(building.rotation_steps + side + 1) % 4]
			has_free_side = has_free_side or _factory.get_building_at(next) == null
		if has_free_side:
			var overlap: float = view.footing.get_overlap(view._posts[id].stance.area, id)
			check(overlap < 0.012, "machine %s : chevauche %.3f" % [building.cell, overlap])


# Saboteurs et technicien traversent l'usine : jamais dans une machine ni dans un opérateur.
func test_visitors_never_walk_through_anything() -> void:
	for x: int in range(3, 15):
		_factory.place(&"conveyor", Vector2i(x, 11), 0)
	for cell: Vector2i in [Vector2i(5, 5), Vector2i(9, 6), Vector2i(18, 11), Vector2i(6, 13)]:
		_factory.place(&"smelter", cell, 0)
	_network.update_network()
	var operators: OperatorsView = _make_operators()
	var view: VisitorsView = VisitorsView.new()
	view.setup(_sabotage, _infiltration, _factory, _network, operators, 0.8, AREA)
	var worst: float = 0.0
	var where: String = ""
	for i: int in 1500:
		if i % 60 == 0:
			_sabotage.send_saboteur(i % 120 == 0)
			_infiltration.send_technician()
		_tick += 1
		_network.step(_tick, TICK)
		_sabotage.step(_tick, TICK)
		_infiltration.step(_tick, TICK)
		operators.refresh(_tick * TICK)
		view.refresh(_tick * TICK, 1.0, TICK)
		for figure: VisitorsView.Figure in view._figures.values():
			var point: Vector2 = figure.walker.point
			var body: Rect2 = Rect2(point - Vector2.ONE * 0.08, Vector2.ONE * 0.16)
			var building: Building = _factory.get_building_at(Vector2i(point.round()))
			var overlap: float = 0.0
			if building != null and not building.is_conveyor():
				overlap = body.intersection(operators.footing.get_footprint(building.cell)).get_area()
			for id: int in operators.footing.posts:
				overlap = maxf(overlap, body.intersection(operators.footing.posts[id]).get_area())
			if overlap > worst:
				worst = overlap
				where = "%s en %s, état %s" % ["technicien" if figure.visitor is Technician else "saboteur", point, figure.visitor.state]
	check(worst < 0.004, "%s : chevauche %.3f" % [where, worst])
	view.free()
	operators.free()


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
			var clip: FigureClips.Clip = view.saboteurs.get_clip(view._figures[saboteur.id].walker.slot)
			# Un geste fait sur mesure compte pour le geste dont il est tiré.
			seen[clip if clip < FigureClips.Clip.size() else FigureClips.Clip.HIT] = true
	for clip: FigureClips.Clip in [FigureClips.Clip.SNEAK_HAMMER, FigureClips.Clip.HIT, FigureClips.Clip.FLEE]:
		check(seen.has(clip), "%s jamais joué" % FigureClips.Clip.keys()[clip])
	check(not view._figures.has(saboteur.id), "saboteur sorti")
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


# Les miliciens frappent depuis une place dégagée, et l'opérateur recule devant eux comme devant un saboteur.
func test_militia_strikes_from_a_clear_place() -> void:
	for cell: Vector2i in [Vector2i(5, 5), Vector2i(9, 6), Vector2i(18, 11), Vector2i(6, 13)]:
		_factory.place(&"smelter", cell, 0)
	_network.update_network()
	var operators: OperatorsView = _make_operators()
	_factory._add_building(_factory.catalog.types[&"barracks"], Vector2i(21, 3), 0)
	var militia: MilitiaSystem = MilitiaSystem.new(_factory, _network, MistrustSystem.new(), _sabotage.paths)
	var view: Node3D = MilitiaView.new()
	view.setup(militia, _factory, operators)
	var simulation: Simulation = Simulation.new(SimulationConfig.load_from_file())
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 4
	militia.send_outsiders(3, 0, random)
	var worst: float = 0.0
	var strikes: int = 0
	var fled: bool = false
	for i: int in 900:
		_tick += 1
		simulation.tick = _tick
		_network.step(_tick, TICK)
		militia.step(_tick, TICK)
		operators.refresh(_tick * TICK)
		view.refresh(simulation)
		for figure: Object in view._figures.values():
			var body: Rect2 = Rect2(figure.walker.point - Vector2.ONE * 0.08, Vector2.ONE * 0.16)
			for id: int in operators.footing.posts:
				worst = maxf(worst, body.intersection(operators.footing.posts[id]).get_area())
			if figure.man.state == Militiaman.BREAKING:
				strikes += 1
				worst = maxf(worst, body.intersection(operators.footing.get_footprint(figure.man.building.cell)).get_area())
		for id: int in operators._posts:
			fled = fled or operators._posts[id].refuge != null
	check(strikes > 0, "aucun coup porté")
	check(fled, "aucun opérateur n'a reculé")
	check(worst < 0.004, "un milicien traverse un opérateur ou sa cible : %.3f" % worst)
	view.free()
	operators.free()
