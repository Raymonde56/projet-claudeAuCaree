extends TestCase

const FRAME: float = 0.1
const SETTLED_FRAMES: int = 80
## Un modèle peut dépasser un peu de sa cellule (goulotte de sortie), jamais gêner la voisine.
const MAX_REACH: float = 0.53
const MAX_TRIANGLES: int = 2500
const STROKE_STEPS: int = 12


func _make_factory() -> FactorySystem:
	var zone: Zone = Zone.new()
	zone.size = Vector2i(20, 12)
	zone.start_credits = 100000
	zone.deposits[Vector2i(4, 6)] = true
	zone.buildings = [{"type": &"core", "cell": Vector2i(4, 2), "rotation": 0}]
	return FactorySystem.new(FactoryCatalog.load_from_file(), zone)


func _settle(map: ControlMap) -> void:
	for i: int in SETTLED_FRAMES:
		map.advance(FRAME)


func _get_meshes(model_id: StringName) -> Array[MeshInstance3D]:
	var meshes: Array[MeshInstance3D] = []
	var scene: Node3D = ModelLibrary.instantiate(model_id)
	for node: Node in scene.find_children("*", "MeshInstance3D", true, false):
		var copy: MeshInstance3D = MeshInstance3D.new()
		copy.name = node.name
		copy.mesh = (node as MeshInstance3D).mesh
		copy.position = (node as MeshInstance3D).position
		meshes.append(copy)
	scene.free()
	return meshes


func test_every_building_and_item_has_a_model() -> void:
	var catalog: FactoryCatalog = FactoryCatalog.load_from_file()
	for type_id: StringName in catalog.types:
		if type_id != &"conveyor":
			check(ModelLibrary.has_model(type_id), "modèle manquant : %s" % type_id)
	for type_id: StringName in catalog.types:
		for item: StringName in catalog.types[type_id].outputs:
			check(ModelLibrary.has_model(item), "modèle manquant : %s" % item)


func test_models_fit_their_cell_and_use_known_materials() -> void:
	for type_id: StringName in FactoryCatalog.load_from_file().types:
		if not ModelLibrary.has_model(type_id):
			continue
		var triangles: int = 0
		for part: MeshInstance3D in _get_meshes(type_id):
			var box: AABB = part.mesh.get_aabb()
			box.position += part.position
			for edge: float in [-box.position.x, -box.position.z, box.end.x, box.end.z]:
				check(edge <= MAX_REACH, "%s dépasse de sa cellule : %.2f" % [type_id, edge])
			check(box.position.y > -0.01, "%s passe sous le sol" % type_id)
			var arrays: Array = part.mesh.surface_get_arrays(0)
			triangles += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			var known: bool = true
			for uv: Vector2 in arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array:
				known = known and FactoryMaterials.TABLE.has(floori(uv.x))
			check(known, "%s : numéro de matière inconnu" % type_id)
			check_equal(part.mesh.get_surface_count(), 1, "%s : surfaces" % type_id)
			part.free()
		check(triangles <= MAX_TRIANGLES, "%s : %d triangles" % [type_id, triangles])


func test_moving_parts_match_their_motion() -> void:
	for type_id: StringName in FactoryCatalog.load_from_file().types:
		if not ModelLibrary.has_model(type_id):
			continue
		var scene: Node3D = ModelLibrary.instantiate(type_id)
		check_equal(scene.has_node(NodePath(ModelLibrary.MOVING)), MachineModel.get_motion(type_id) != null, "pièce mobile de %s" % type_id)
		scene.free()


# Une tige qui monte et descend garde son bout dans son fourreau : ni vide en bas de course, ni dépassement en haut.
func test_sliding_rods_never_leave_their_sleeve() -> void:
	for type_id: StringName in [&"extractor", &"smelter", &"drill", &"arm_line"]:
		var model: Node3D = ModelLibrary.instantiate(type_id)
		var parts: MovingParts = MovingParts.new(model, MachineModel.get_motion(type_id))
		var body: MeshInstance3D = model.get_node(NodePath(ModelLibrary.BODY))
		for part_name: StringName in [ModelLibrary.MOVING, ModelLibrary.SLIDING]:
			var part: MeshInstance3D = model.get_node_or_null(NodePath(part_name))
			if part == null:
				continue
			var ends: Array[Vector3] = _get_top_points(part.mesh)
			for step: int in STROKE_STEPS:
				parts.show_phase(float(step) / STROKE_STEPS / MachineModel.get_motion(type_id).strokes)
				for end: Vector3 in ends:
					var point: Vector3 = part.transform * end
					check(_is_inside(body.mesh, body.transform.affine_inverse() * point),
							"%s : %s hors de son fourreau à %.3f m" % [type_id, part_name, point.y])
		model.free()


func _get_top_points(mesh: Mesh) -> Array[Vector3]:
	var top: float = mesh.get_aabb().end.y
	var points: Array[Vector3] = []
	for vertex: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
		if vertex.y > top - 0.001 and vertex not in points:
			points.append(vertex)
	return points


# Vers le haut, on sort d'un volume de plus qu'on n'y entre : le point est dans la matière.
func _is_inside(mesh: Mesh, point: Vector3) -> bool:
	var depth: int = 0
	var faces: PackedVector3Array = mesh.get_faces()
	for i: int in range(0, faces.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(point, Vector3.UP, faces[i], faces[i + 1], faces[i + 2])
		if hit != null:
			# Les faces de Godot tournent dans le sens des aiguilles d'une montre.
			depth += 1 if (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i]).y > 0.0 else -1
	return depth > 0


func test_material_table_matches_the_shader() -> void:
	var code: String = FileAccess.get_file_as_string("res://visuels/matieres/usure.gdshaderinc")
	check(code.contains("MATERIAL_COUNT = %d;" % FactoryMaterials.Id.size()), "MATERIAL_COUNT différent de FactoryMaterials.Id")
	check(code.contains("RUBBER = %d;" % FactoryMaterials.Id.RUBBER), "numéro du caoutchouc")
	check(code.contains("SIGNAL = %d;" % FactoryMaterials.Id.SIGNAL), "numéro du signal")
	check(code.contains("EMBER = %d;" % FactoryMaterials.Id.EMBER), "numéro de la braise")
	check_equal(FactoryMaterials.TABLE.size(), FactoryMaterials.Id.size(), "lignes de la table")


func test_each_state_looks_different() -> void:
	var factory: FactorySystem = _make_factory()
	var smelter: Building = factory.place(&"smelter", Vector2i(6, 4), 0)
	var looks: Dictionary[StringName, MachineLook] = {}
	for state: StringName in [Building.RUNNING, Building.IDLE, Building.SLOWED, Building.UNLINKED, Building.BROKEN]:
		smelter.state = state
		smelter.network_speed = 0.4 if state == Building.SLOWED else 1.0
		looks[state] = MachineLook.read(smelter, state != Building.UNLINKED, 1.0, 0.0)
	check(looks[Building.RUNNING].speed > looks[Building.SLOWED].speed, "ralentie : plus lente qu'en marche")
	check(looks[Building.SLOWED].speed > 0.0, "ralentie : encore en mouvement")
	check(looks[Building.IDLE].speed == 0.0 and looks[Building.IDLE].power > 0.0, "en attente : immobile mais alimentée")
	check(looks[Building.IDLE].power < looks[Building.RUNNING].power, "en attente : lampe plus faible")
	check(looks[Building.UNLINKED].power == 0.0 and looks[Building.UNLINKED].heat == 0.0, "à l'arrêt : éteinte")
	check(looks[Building.UNLINKED].old_lamp > 0.0, "à l'arrêt : vieille lampe")
	var broken: MachineLook = looks[Building.BROKEN]
	check(broken.wreck == 1.0 and broken.power + broken.old_lamp + broken.heat + broken.speed == 0.0, "épave : plus aucune lampe")


func test_slowed_lamp_beats() -> void:
	var factory: FactorySystem = _make_factory()
	var smelter: Building = factory.place(&"smelter", Vector2i(6, 4), 0)
	smelter.state = Building.SLOWED
	var levels: Dictionary[float, bool] = {}
	for i: int in 20:
		levels[MachineLook.read(smelter, true, 1.0, i * FRAME).power] = true
	check_equal(levels.size(), 2, "niveaux de lampe")


func test_control_follows_the_cables() -> void:
	var factory: FactorySystem = _make_factory()
	var network: NetworkSystem = NetworkSystem.new(factory)
	var smelter: Building = factory.place(&"smelter", Vector2i(6, 4), 0)
	network.update_network()
	check(network.is_online(smelter), "fonderie reliée au départ")
	var map: ControlMap = ControlMap.new(factory.zone.size)
	map.update_targets(factory, network)
	map.advance(FRAME)
	var started: float = map.get_value(smelter.cell)
	check(started > 0.0 and started < 1.0, "la prise est progressive : %.2f" % started)
	_settle(map)
	check_equal(map.get_value(smelter.cell), 1.0, "fonderie tenue par l'IA")
	check_equal(map.get_value(Vector2i(18, 10)), 0.0, "cellule lointaine")
	network.set_dark_area(Rect2i(0, 0, 20, 12))
	network.update_network()
	map.update_targets(factory, network)
	_settle(map)
	check_equal(map.get_value(smelter.cell), 1.0, "une coupure de quartier ne fait pas rouiller")
	network.set_dark_area(Rect2i())
	network.cut_link(network.get_links(smelter)[0].id)
	network.update_network()
	map.update_targets(factory, network)
	_settle(map)
	check_equal(map.get_value(smelter.cell), 0.0, "câble coupé : l'IA perd la fonderie")


func test_view_follows_buildings_and_pause() -> void:
	var factory: FactorySystem = _make_factory()
	var network: NetworkSystem = NetworkSystem.new(factory)
	var view: MachinesView = MachinesView.new()
	view.setup(factory, network)
	var smelter: Building = factory.place(&"smelter", Vector2i(6, 4), 1)
	factory.place(&"conveyor", Vector2i(6, 6), 0)
	check_equal(view._models.size(), 2, "noyau et fonderie, sans le convoyeur")
	# Le premier rafraîchissement met le réseau à jour, et donc l'état des machines.
	view.refresh(0.0, FRAME)
	smelter.state = Building.RUNNING
	for i: int in 10:
		view.refresh(i * FRAME, FRAME)
	var phase: float = view._models[smelter.id].phase
	check(phase > 0.0, "la fonderie bouge")
	view.refresh(9 * FRAME, FRAME)
	check_equal(view._models[smelter.id].phase, phase, "phase pendant la pause")
	view.set_lamp_level(smelter.id, 0.0)
	for i: int in 20:
		view.refresh(9 * FRAME, FRAME)
	check(view._models[smelter.id]._power < 0.01, "lampe éteinte de l'extérieur")
	factory.remove(smelter.id)
	check_equal(view._models.size(), 1, "après démontage")
	view.free()


func test_stopped_core_turns_the_lamps_off_without_rust() -> void:
	var factory: FactorySystem = _make_factory()
	var network: NetworkSystem = NetworkSystem.new(factory)
	var view: MachinesView = MachinesView.new()
	view.setup(factory, network)
	var core: Building = network.get_core()
	for i: int in SETTLED_FRAMES:
		view.refresh(0.0, FRAME)
	check(view._models[core.id]._power > 0.9, "noyau allumé")
	network.set_core_enabled(false)
	for i: int in SETTLED_FRAMES:
		view.refresh(0.0, FRAME)
	check(view._models[core.id]._power < 0.01, "noyau éteint")
	check_equal(view.control_map.get_value(core.cell), 1.0, "le noyau arrêté ne rouille pas")
	view.free()


func test_conveyor_mesh_keeps_its_two_surfaces() -> void:
	for turn: int in [-1, 0, 1]:
		var mesh: ArrayMesh = ConveyorMesh.build(turn, null, null)
		check_equal(mesh.get_surface_count(), 2, "surfaces du virage %d" % turn)
		check(mesh.surface_get_array_len(0) > 0 and mesh.get_aabb().end.y < 0.3, "hauteur du virage %d" % turn)
