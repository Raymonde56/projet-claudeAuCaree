class_name MachinesView
extends Node3D
## Dessine le sol, les gisements et tous les bâtiments sauf les convoyeurs. Lit la simulation, sans la modifier.
## Une cellule de la grille mesure 1 mètre.

const VALID_COLOR: Color = Color(0.85, 0.92, 0.86, 0.55)
const INVALID_COLOR: Color = Color(0.72, 0.25, 0.18, 0.55)
const ARROW_SIZE: Vector3 = Vector3(0.3, 0.2, 0.02)
const ARROW_PLACE: Vector3 = Vector3(0.62, 0.3, 0.0)
## Emprise à partir de laquelle une porte est tenue par l'IA.
const HELD: float = 0.5
## Sol visible autour de la zone, en cellules.
const GROUND_BORDER: float = 60.0
## Un bâtiment hors de l'image n'est relu qu'une image sur HIDDEN_SHARE.
const HIDDEN_SHARE: int = 8
## Rayon d'un bâtiment pour savoir s'il est dans l'image, portée de ses lampes comprise, en mètres.
const VIEW_RADIUS: float = 4.5
## Même valeur que dans sol.gdshader.
const MAX_SLABS: int = 8
## Sol d'un site selon son décor, 0 par défaut (béton). Mêmes numéros que `slab_ground` dans sol.gdshader.
const GROUNDS: Dictionary[StringName, float] = {Zone.QUARRY_KIND: 1.0, Zone.VILLAGE_KIND: 2.0}
## Campagne autour d'une carte à routes : elle s'assombrit peu à peu, sans bord net.
const OPEN_LAND_LIGHT: float = 0.62
const OPEN_LAND_EDGE: float = 14.0
const WHOLE_GROUND: Vector2 = Vector2.ONE * 100000.0

## Emprise de l'IA, partagée avec la vue des convoyeurs.
var control_map: ControlMap
## Matière du sol, partagée avec le terrain des carrières.
var ground_material: ShaderMaterial

var _factory: FactorySystem
var _network: NetworkSystem
var _models: Dictionary[int, MachineModel] = {}
var _material: ShaderMaterial
var _control_changed: bool = true
var _last_time: float = 0.0
var _clock: float = 0.0
var _frame: int = 0
## Temps de jeu et temps réel que chaque bâtiment hors de l'image n'a pas encore montrés.
var _missed: Dictionary[int, Vector2] = {}
var _preview: Node3D
var _preview_type: StringName
var _preview_material: StandardMaterial3D = StandardMaterial3D.new()


func setup(factory: FactorySystem, network: NetworkSystem) -> void:
	_factory = factory
	_network = network
	control_map = ControlMap.new(factory.zone.size)
	_material = FactoryMaterials.make_object_material()
	control_map.apply_to(_material)
	_preview_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_build_ground()
	_build_deposits(&"deposit", factory.zone.deposits)
	_build_deposits(&"silicon_deposit", factory.zone.silicon_deposits)
	_build_deposits(&"sand_deposit", factory.zone.sand_deposits)
	Events.building_placed.connect(_on_building_placed)
	Events.building_removed.connect(_on_building_removed)
	Events.building_rotated.connect(_on_building_rotated)
	Events.network_link_added.connect(func(_id: int, _from: int, _to: int) -> void: _control_changed = true)
	Events.network_link_removed.connect(func(_id: int) -> void: _control_changed = true)
	Events.network_link_changed.connect(func(_id: int, _state: StringName) -> void: _control_changed = true)
	for id: int in _factory.buildings:
		_add_model(id)


## À appeler à chaque image, après la simulation. `game_time` : secondes de jeu. `delta` : secondes réelles.
func refresh(game_time: float, delta: float) -> void:
	_network.update_network()
	if _control_changed:
		_control_changed = false
		control_map.update_targets(_factory, _network)
	control_map.advance(delta)
	var game_delta: float = maxf(game_time - _last_time, 0.0)
	_last_time = game_time
	_clock += delta
	_frame += 1
	var planes: Array[Plane] = _get_view_planes()
	for id: int in _models:
		var elapsed: Vector2 = Vector2(game_delta, delta) + _missed.get(id, Vector2.ZERO)
		if (id + _frame) % HIDDEN_SHARE != 0 and not _is_in_view(_models[id].position, planes):
			_missed[id] = elapsed
			continue
		_missed.erase(id)
		var building: Building = _factory.buildings[id]
		var operator_speed: float = _factory.get_operator_speed(building)
		var control: float = control_map.get_value(building.cell)
		# Une porte ou un aiguillage n'a pas de câble : il suit le terrain où il est posé.
		var held: bool = control > HELD if building.is_conveyor() else _network.is_cabled(building)
		var look: MachineLook = MachineLook.read(building, held and _network.is_core_enabled(), operator_speed, _clock)
		_models[id].show_look(look, elapsed.x, elapsed.y, control)


# Vide sans caméra (tests) : tout est alors considéré dans l'image.
func _get_view_planes() -> Array[Plane]:
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var planes: Array[Plane] = []
	if camera != null:
		planes = camera.get_frustum()
	return planes


static func _is_in_view(place: Vector3, planes: Array[Plane]) -> bool:
	for plane: Plane in planes:
		if plane.distance_to(place) > VIEW_RADIUS:
			return false
	return true


## Intensité des lampes d'un bâtiment, de 0 (éteintes) à 1, en plus de son état. Pour les effets de coupure.
func set_lamp_level(id: int, level: float) -> void:
	if _models.has(id):
		_models[id].lamp_level = clampf(level, 0.0, 1.0)


## Ne montre qu'une partie de la carte : le reste du sol est sombre, comme hors de la zone. `edge` : lisière, en cellules.
func show_ground(size: Vector2, edge: float) -> void:
	ground_material.set_shader_parameter("shown_size", size)
	ground_material.set_shader_parameter("shown_edge", edge)


func show_whole_ground() -> void:
	show_ground(WHOLE_GROUND, 0.0)


## Modèle d'un bâtiment, ou null pour un convoyeur.
func get_model(id: int) -> MachineModel:
	return _models.get(id)


func show_preview(type_id: StringName, cell: Vector2i, rotation_steps: int, valid: bool) -> void:
	if _preview == null or _preview_type != type_id:
		hide_preview()
		_preview = make_ghost(type_id, _preview_material)
		_preview_type = type_id
		add_child(_preview)
	_preview_material.albedo_color = VALID_COLOR if valid else INVALID_COLOR
	_preview.position = _to_world(cell)
	_preview.rotation.y = _get_angle(rotation_steps)


func hide_preview() -> void:
	if _preview != null:
		_preview.queue_free()
		_preview = null


func _on_building_placed(id: int, _type: StringName, _cell: Vector2i, _steps: int) -> void:
	# Un tapis ne change pas l'emprise de l'IA : en poser une ligne ne la recalcule pas à chaque cellule.
	if not _factory.buildings[id].is_conveyor():
		_control_changed = true
	_add_model(id)


func _on_building_removed(id: int, _cause: StringName) -> void:
	if _models.has(id):
		_control_changed = true
		_models[id].queue_free()
		_models.erase(id)
		_missed.erase(id)


func _on_building_rotated(id: int, steps: int) -> void:
	if _models.has(id):
		_models[id].rotation.y = _get_angle(steps)


func _add_model(id: int) -> void:
	var building: Building = _factory.buildings[id]
	# Un convoyeur est dessiné par ConveyorsView ; une porte ajoute son portique au tapis.
	if not ModelLibrary.has_model(building.type.id):
		return
	var model: MachineModel = MachineModel.new(building.type.id, _material)
	model.position = _to_world(building.cell)
	model.rotation.y = _get_angle(building.rotation_steps)
	add_child(model)
	_models[id] = model


## Forme d'un bâtiment dans la matière donnée, avec sa flèche de sortie : aperçu avant la pose, ou conseil du guide.
func make_ghost(type_id: StringName, material: Material) -> Node3D:
	var root: Node3D = Node3D.new()
	if ModelLibrary.has_model(type_id):
		root.add_child(ModelLibrary.instantiate(type_id))
	if type_id in [&"conveyor", &"gate"]:
		var belt: MeshInstance3D = MeshInstance3D.new()
		belt.mesh = ConveyorMesh.build(0, null, null)
		root.add_child(belt)
	if type_id in [&"conveyor", &"gate", &"extractor", &"smelter", &"drill", &"assembler", &"workshop", &"wire_mill", &"winder", &"arm_line", &"sand_pit", &"glass_furnace", &"counter"]:
		root.add_child(make_arrow())
	if type_id in [TransportSystem.DOCK, TransportSystem.STATION]:
		root.add_child(make_arrow())
	if _factory.catalog.types.has(type_id):
		for side: int in _factory.catalog.types[type_id].output_sides:
			var pivot: Node3D = Node3D.new()
			pivot.rotation.y = _get_angle(side)
			pivot.add_child(make_arrow())
			root.add_child(pivot)
	for mesh: Node in root.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_override = material
		(mesh as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


## Pointe vers la sortie, le temps de choisir l'orientation.
func make_arrow() -> MeshInstance3D:
	var prism: PrismMesh = PrismMesh.new()
	prism.size = ARROW_SIZE
	var arrow: MeshInstance3D = MeshInstance3D.new()
	arrow.mesh = prism
	arrow.position = ARROW_PLACE
	arrow.rotation = Vector3(-PI / 2.0, -PI / 2.0, 0.0)
	return arrow


func _build_ground() -> void:
	ground_material = FactoryMaterials.make_ground_material()
	control_map.apply_to(ground_material)
	if not _factory.zone.sites.is_empty():
		_lay_slabs()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(_factory.zone.size) + Vector2.ONE * GROUND_BORDER * 2.0
	var ground: MeshInstance3D = MeshInstance3D.new()
	ground.mesh = plane
	ground.material_override = ground_material
	var center: Vector2 = Vector2(_factory.zone.size - Vector2i.ONE) / 2.0
	ground.position = Vector3(center.x, 0.0, center.y)
	add_child(ground)


# Du béton sur les sites, du gravier au fond d'une carrière, de la terre battue dans un village, de la terre nue ailleurs.
func _lay_slabs() -> void:
	var slabs: PackedVector4Array = []
	var grounds: PackedFloat32Array = []
	for index: int in _factory.zone.sites.size():
		var site: Rect2i = _factory.zone.sites[index]
		slabs.append(Vector4(site.position.x, site.position.y, site.size.x, site.size.y))
		grounds.append(GROUNDS.get(_factory.zone.site_kinds[index], 0.0))
		if _factory.zone.site_kinds[index] == Zone.VILLAGE_KIND:
			ground_material.set_shader_parameter("path_map", VillagePaths.draw(_factory.zone, site))
	ground_material.set_shader_parameter("slab_count", mini(slabs.size(), MAX_SLABS))
	slabs.resize(MAX_SLABS)
	grounds.resize(MAX_SLABS)
	ground_material.set_shader_parameter("slab_ground", grounds)
	ground_material.set_shader_parameter("slabs", slabs)
	ground_material.set_shader_parameter("wildness", 0.0 if _factory.zone.region.is_empty() else 1.0)
	ground_material.set_shader_parameter("outside_light", OPEN_LAND_LIGHT)
	ground_material.set_shader_parameter("outside_fade", OPEN_LAND_EDGE)


func _build_deposits(model_id: StringName, cells: Dictionary[Vector2i, bool]) -> void:
	if cells.is_empty():
		return
	var rocks: MultiMesh = MultiMesh.new()
	rocks.transform_format = MultiMesh.TRANSFORM_3D
	rocks.mesh = ModelLibrary.get_mesh(model_id)
	rocks.instance_count = cells.size()
	var index: int = 0
	for cell: Vector2i in cells:
		# Quart de tour tiré de la cellule : le même modèle ne se répète pas à l'œil.
		var turn: Basis = Basis(Vector3.UP, _get_angle(posmod(cell.x * 3 + cell.y * 5, 4)))
		rocks.set_instance_transform(index, Transform3D(turn, _to_world(cell)))
		index += 1
	var material: ShaderMaterial = FactoryMaterials.make_tiled_material()
	control_map.apply_to(material)
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	instance.multimesh = rocks
	instance.material_override = material
	add_child(instance)


func _to_world(cell: Vector2i) -> Vector3:
	return Vector3(cell.x, 0.0, cell.y)


func _get_angle(rotation_steps: int) -> float:
	return -rotation_steps * PI / 2.0
