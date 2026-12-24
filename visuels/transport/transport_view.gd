class_name TransportView
extends Node3D
## Routes, places de quai, camion et marchandises d'une carte à routes. Lit la simulation, sans la modifier.

const VEHICLE_SHADER: Shader = preload("res://visuels/transport/vehicule.gdshader")
const YARD_WALL: StringName = &"yard_wall"
const ROCK: StringName = &"deposit"
## Dalle entourée d'un muret : la première de la carte, l'usine.
const WALLED_SLAB: int = 0
## Les autres sont bordées de rochers : [taille, écart], tirés au hasard d'une graine fixe.
const ROCK_SEED: int = 7
const ROCK_SIZES: Vector2 = Vector2(1.1, 2.3)
const ROCK_STEP: float = 1.15
const ROCK_OFFSET: Vector2 = Vector2(0.9, 2.2)
const WALL_OFFSET: float = 0.555
## Quai : premier item, écarts, colonnes. Un item montré pour plusieurs en stock.
const DOCK_CORNER: Vector3 = Vector3(-0.22, 0.202, -0.27)
const DOCK_GAP: Vector3 = Vector3(0.17, 0.085, 0.18)
const DOCK_COLUMNS: Vector2i = Vector2i(4, 4)
const DOCK_SHOWN: int = 32
## Milieu du plateau d'un quai, d'où partent les items chargés.
## Cadre du quai choisi, et chevrons qui glissent sur le trajet de la ligne ouverte.
const MARKER_HALF: float = 0.56
const MARKER_BEATS: float = 1.2
const TRAIL_SHADER: Shader = preload("res://visuels/transport/ligne.gdshader")
## Le vert pâle des câbles actifs de la vue réseau.
const ACTIVE_COLOR: Color = Color("a9d9b4")
const TRAIL_HALF_WIDTH: float = 0.13
const GUIDE_HEIGHT: float = 0.04
const DECK: Vector3 = Vector3(0.0, 0.3, 0.0)

var _factory: FactorySystem
var _transport: TransportSystem
var _vehicle_material: ShaderMaterial
var _truck: TruckModel
var _places: Dictionary[Vector2i, MeshInstance3D] = {}
var _dock_piles: Dictionary[int, CargoPile] = {}
var _last_time: float = 0.0
var _marker: MeshInstance3D
var _marker_material: StandardMaterial3D
var _guide: MeshInstance3D
var _arrows: MeshInstance3D
var _clock: float = 0.0


func setup(factory: FactorySystem, transport: TransportSystem, control_map: ControlMap) -> void:
	_factory = factory
	_transport = transport
	_vehicle_material = FactoryMaterials.make(VEHICLE_SHADER)
	_vehicle_material.set_shader_parameter("signal_color", FactoryMaterials.AI_SIGNAL)
	var material: ShaderMaterial = FactoryMaterials.make_tiled_material()
	control_map.apply_to(material)
	_add_mesh(RoadMesh.build(transport.roads, transport.settings.corner_radius, null), material)
	_arrows = _add_mesh(RoadMesh.build_arrows(transport.roads, transport.settings.corner_radius, null), material)
	var place_mesh: ArrayMesh = RoadMesh.build_place(null)
	for bay: RoadMap.Bay in transport.roads.bays:
		_places[bay.dock] = _add_mesh(place_mesh, material)
		_places[bay.dock].position = Vector3(bay.dock.x, 0.0, bay.dock.y)
	_add_walls(material)
	_add_rocks(material)
	_marker_material = StandardMaterial3D.new()
	_marker_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_marker_material.albedo_color = FactoryMaterials.AI_SIGNAL
	_marker = _add_mesh(RoadMesh.build_frame(MARKER_HALF, null), _marker_material)
	_marker.hide()
	var trail_material: ShaderMaterial = ShaderMaterial.new()
	trail_material.shader = TRAIL_SHADER
	trail_material.set_shader_parameter("color", ACTIVE_COLOR)
	_guide = _add_mesh(ArrayMesh.new(), trail_material)
	transport.line_changed.connect(_draw_line)
	_draw_line()


## Quai choisi pour ouvrir une ligne, ou null.
func show_selection(dock: Building) -> void:
	_marker.visible = dock != null and fposmod(_clock * MARKER_BEATS, 1.0) < 0.7
	if dock != null:
		_marker.position = Vector3(dock.cell.x, GUIDE_HEIGHT, dock.cell.y)


# Chevrons sur le trajet de la ligne, aller et retour.
func _draw_line() -> void:
	var paths: Array[TruckPath] = _transport.get_line_paths()
	_guide.visible = not paths.is_empty()
	_arrows.visible = paths.is_empty()
	if not paths.is_empty():
		_guide.mesh = RoadMesh.build_trail(paths, TRAIL_HALF_WIDTH, GUIDE_HEIGHT)


## À appeler à chaque image. `share` : avancée entre deux ticks. `game_time` : secondes de jeu.
func refresh(share: float, game_time: float) -> void:
	var game_delta: float = maxf(game_time - _last_time, 0.0)
	_last_time = game_time
	_clock = Time.get_ticks_msec() / 1000.0
	_show_docks(game_delta)
	_show_truck(share, game_delta)


func _show_truck(share: float, game_delta: float) -> void:
	var truck: Truck = _transport.truck
	if truck == null:
		if _truck != null:
			_truck.queue_free()
			_truck = null
		return
	if _truck == null:
		_truck = TruckModel.new(_vehicle_material)
		add_child(_truck)
	_truck.show_at(truck.path, truck.get_distance(share), truck.speed, game_delta)
	var hop: Vector3 = Vector3.ZERO
	if truck.bay != null:
		hop = _truck.to_local(Vector3(truck.bay.dock.x, DECK.y, truck.bay.dock.y))
	_truck.pile.show_items(truck.cargo, hop, not truck.is_moving())
	_truck.pile.advance(game_delta)


func _show_docks(game_delta: float) -> void:
	for cell: Vector2i in _places:
		var dock: Building = _factory.get_building_at(cell)
		_places[cell].visible = dock == null
	for id: int in _dock_piles.keys():
		if not _factory.buildings.has(id):
			_dock_piles[id].queue_free()
			_dock_piles.erase(id)
	for cell: Vector2i in _places:
		var dock: Building = _factory.get_building_at(cell)
		if dock == null or not dock.is_dock():
			continue
		if not _dock_piles.has(dock.id):
			_dock_piles[dock.id] = CargoPile.new(DOCK_CORNER, DOCK_GAP, DOCK_COLUMNS, TruckModel.ITEM_SIZE, _vehicle_material)
			_dock_piles[dock.id].position = Vector3(cell.x, 0.0, cell.y)
			_dock_piles[dock.id].rotation.y = -dock.rotation_steps * PI / 2.0
			add_child(_dock_piles[dock.id])
		_dock_piles[dock.id].show_items(_get_shown_stock(dock), DECK, false)
		_dock_piles[dock.id].advance(game_delta)


# Les items du quai, ramenés à ce que le plateau peut montrer.
func _get_shown_stock(dock: Building) -> Array[StringName]:
	var shown: Array[StringName] = []
	for stock: Dictionary[StringName, int] in [dock.stock_in, dock.stock_out]:
		for item: StringName in stock:
			for i: int in ceili(float(stock[item]) * DOCK_SHOWN / _factory.catalog.dock_capacity):
				shown.append(item)
	return shown.slice(0, DOCK_SHOWN)


# Muret autour de l'usine, ouvert devant chaque place de quai.
func _add_walls(material: Material) -> void:
	var area: Rect2i = _transport.roads.slabs[WALLED_SLAB].area
	var places: Array[Transform3D] = []
	for x: int in range(area.position.x, area.end.x):
		places.append(Transform3D(Basis.IDENTITY, Vector3(x, 0.0, area.position.y - WALL_OFFSET)))
		places.append(Transform3D(Basis.IDENTITY, Vector3(x, 0.0, area.end.y - 1 + WALL_OFFSET)))
	var turned: Basis = Basis(Vector3.UP, PI / 2.0)
	for y: int in range(area.position.y, area.end.y):
		for x: float in [area.position.x - WALL_OFFSET, area.end.x - 1 + WALL_OFFSET]:
			if _transport.roads.get_bay(Vector2i(roundi(x + signf(area.position.x - x) * WALL_OFFSET), y)) == null:
				places.append(Transform3D(turned, Vector3(x, 0.0, y)))
	_add_copies(YARD_WALL, places, material)


# Fronts de taille autour des sites : des rochers partout où ne passe pas la route.
func _add_rocks(material: Material) -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = ROCK_SEED
	var places: Array[Transform3D] = []
	for index: int in _transport.roads.slabs.size():
		if index == WALLED_SLAB:
			continue
		var area: Rect2 = Rect2(_transport.roads.slabs[index].area)
		area.position -= Vector2.ONE * 0.5
		var corners: PackedVector2Array = [area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)]
		for i: int in corners.size():
			var from: Vector2 = corners[i]
			var way: Vector2 = (corners[(i + 1) % corners.size()] - from).normalized()
			var outward: Vector2 = Vector2(way.y, -way.x)
			for step: int in int(from.distance_to(corners[(i + 1) % corners.size()]) / ROCK_STEP):
				var place: Vector2 = from + way * (step + 0.5) * ROCK_STEP + outward * random.randf_range(ROCK_OFFSET.x, ROCK_OFFSET.y)
				var size: float = random.randf_range(ROCK_SIZES.x, ROCK_SIZES.y)
				var turn: Basis = Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * size)
				if not _is_near_road(place, size):
					places.append(Transform3D(turn, Vector3(place.x, 0.0, place.y)))
	_add_copies(ROCK, places, material)


func _is_near_road(place: Vector2, reach: float) -> bool:
	for x: int in range(floori(place.x - reach), ceili(place.x + reach) + 1):
		for y: int in range(floori(place.y - reach), ceili(place.y + reach) + 1):
			if _transport.roads.is_road(Vector2i(x, y)):
				return true
	return false


func _add_copies(model_id: StringName, places: Array[Transform3D], material: Material) -> void:
	var copies: MultiMesh = MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.mesh = ModelLibrary.get_mesh(model_id)
	copies.instance_count = places.size()
	for i: int in places.size():
		copies.set_instance_transform(i, places[i])
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	instance.multimesh = copies
	instance.material_override = material
	add_child(instance)


func _add_mesh(mesh: Mesh, material: Material) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance
