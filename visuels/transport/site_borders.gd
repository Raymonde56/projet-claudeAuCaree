class_name SiteBorders
extends Node3D
## Bords des sites d'une carte à routes : un muret autour de l'usine, ouvert devant chaque quai, et des rochers autour
## des sites d'extraction.

const YARD_WALL: StringName = &"yard_wall"
const ROCK: StringName = &"deposit"
## Le premier site de la carte est l'usine.
const WALLED_SITE: int = 0
const WALL_OFFSET: float = 0.555
## Rochers tirés au hasard d'une graine fixe.
const ROCK_SEED: int = 7
const ROCK_SIZES: Vector2 = Vector2(1.1, 2.3)
const ROCK_STEP: float = 1.15
const ROCK_OFFSET: Vector2 = Vector2(0.9, 2.2)

var _factory: FactorySystem
var _walls: MultiMesh


## `road_cells` : cellules de route, y compris celles qui dépassent de la carte.
func setup(factory: FactorySystem, road_cells: Dictionary[Vector2i, bool], material: Material) -> void:
	_factory = factory
	_walls = _add_copies(YARD_WALL, material)
	_set_places(_add_copies(ROCK, material), _find_rocks(road_cells))
	Events.building_placed.connect(_on_building_placed)
	Events.building_removed.connect(_on_building_removed)
	_open_walls()


func _on_building_placed(_id: int, type: StringName, _cell: Vector2i, _rotation: int) -> void:
	if type == TransportSystem.DOCK:
		_open_walls()


func _on_building_removed(_id: int, _cause: StringName) -> void:
	_open_walls()


# Une plaque de muret par bord de cellule, sauf devant un quai.
func _open_walls() -> void:
	var area: Rect2i = _factory.zone.sites[WALLED_SITE]
	var places: Array[Transform3D] = []
	for side: int in Building.DIRECTIONS.size():
		var out: Vector2i = Building.DIRECTIONS[side]
		var turn: Basis = Basis(Vector3.UP, PI / 2.0 if out.y == 0 else 0.0)
		for x: int in range(area.position.x, area.end.x):
			for y: int in range(area.position.y, area.end.y):
				var cell: Vector2i = Vector2i(x, y)
				if area.has_point(cell + out):
					continue
				var building: Building = _factory.get_building_at(cell)
				if building == null or not building.is_dock() or building.rotation_steps != side:
					places.append(Transform3D(turn, Vector3(x + out.x * WALL_OFFSET, 0.0, y + out.y * WALL_OFFSET)))
	_set_places(_walls, places)


func _find_rocks(road_cells: Dictionary[Vector2i, bool]) -> Array[Transform3D]:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = ROCK_SEED
	var places: Array[Transform3D] = []
	for index: int in _factory.zone.sites.size():
		if index == WALLED_SITE:
			continue
		var area: Rect2 = Rect2(_factory.zone.sites[index])
		area.position -= Vector2.ONE * 0.5
		var corners: PackedVector2Array = [area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)]
		for i: int in corners.size():
			var from: Vector2 = corners[i]
			var to: Vector2 = corners[(i + 1) % corners.size()]
			var way: Vector2 = (to - from).normalized()
			var outward: Vector2 = Vector2(way.y, -way.x)
			for step: int in int(from.distance_to(to) / ROCK_STEP):
				var place: Vector2 = from + way * (step + 0.5) * ROCK_STEP + outward * random.randf_range(ROCK_OFFSET.x, ROCK_OFFSET.y)
				var size: float = random.randf_range(ROCK_SIZES.x, ROCK_SIZES.y)
				var turn: Basis = Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * size)
				if not _is_near_road(road_cells, place, size):
					places.append(Transform3D(turn, Vector3(place.x, 0.0, place.y)))
	return places


func _is_near_road(road_cells: Dictionary[Vector2i, bool], place: Vector2, reach: float) -> bool:
	for x: int in range(floori(place.x - reach), ceili(place.x + reach) + 1):
		for y: int in range(floori(place.y - reach), ceili(place.y + reach) + 1):
			if road_cells.has(Vector2i(x, y)):
				return true
	return false


func _add_copies(model_id: StringName, material: Material) -> MultiMesh:
	var copies: MultiMesh = MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.mesh = ModelLibrary.get_mesh(model_id)
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	instance.multimesh = copies
	instance.material_override = material
	add_child(instance)
	return copies


func _set_places(copies: MultiMesh, places: Array[Transform3D]) -> void:
	copies.instance_count = places.size()
	for i: int in places.size():
		copies.set_instance_transform(i, places[i])
