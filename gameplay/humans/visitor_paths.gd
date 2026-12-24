class_name VisitorPaths
extends RefCounted
## Trajets des habitants dans la zone : ils contournent les bâtiments, et entrent et sortent par le bord.

## Un visiteur contourne les bâtiments, et ne les enjambe que s'il est cerné.
const BUILDING_WEIGHT: float = 30.0
const CONVEYOR_WEIGHT: float = 6.0
## Essais pour entrer par une cellule libre et sombre.
const ENTRY_TRIES: int = 12

## Change à chaque construction ou démontage : les trajets en cours sont alors à recalculer.
var revision: int = 0

var _factory: FactorySystem
var _grid: WalkGrid = WalkGrid.new()
var _border: Array[Vector2i] = []
## Prochain identifiant de visiteur.
var next_id: int = 1


func _init(factory: FactorySystem) -> void:
	_factory = factory
	_build_grid()
	factory.building_added.connect(_on_building_added)
	factory.building_dropped.connect(_on_building_dropped)
	for building: Building in factory.buildings.values():
		_on_building_added(building)


func take_id() -> int:
	next_id += 1
	return next_id - 1


## Cellule du bord, libre et hors de la lumière si possible. `is_lit` prend une position en cellules.
func find_entry(random: RandomNumberGenerator, is_lit: Callable) -> Vector2i:
	var cell: Vector2i = _border[0]
	for i: int in ENTRY_TRIES:
		cell = _border[random.randi_range(0, _border.size() - 1)]
		if _factory.get_building_at(cell) == null and not is_lit.call(Vector2(cell)):
			break
	return cell


func get_area() -> Rect2i:
	return _grid.region


func find_path(from: Vector2, destination: Vector2i) -> Array[Vector2i]:
	# Quelqu'un dessiné au ras du bord peut s'arrondir à une cellule hors de la zone.
	var start: Vector2i = Vector2i(from.round()).clamp(_grid.region.position, _grid.region.end - Vector2i.ONE)
	var path: Array[Vector2i] = _grid.get_id_path(start, destination)
	# La première cellule est celle où il se trouve : y revenir le ferait reculer.
	if path.size() > 1:
		path.pop_front()
	return path


func find_path_out(from: Vector2) -> Array[Vector2i]:
	return find_path(from, _get_nearest(_border, from))


## `avoided` : cellules où personne ne travaille, comme la route devant un camion.
func get_free_cell_near(point: Vector2, avoided: Array[Vector2i] = []) -> Vector2i:
	var center: Vector2i = Vector2i(point.round())
	var free: Array[Vector2i] = []
	for y: int in range(-1, 2):
		for x: int in range(-1, 2):
			var cell: Vector2i = center + Vector2i(x, y)
			if _factory.zone.contains(cell) and _factory.get_building_at(cell) == null and not cell in avoided:
				free.append(cell)
	return center if free.is_empty() else _get_nearest(free, point)


## Recalcule un trajet en cours, vers la même destination.
func update_path(visitor: Visitor) -> void:
	if not visitor.path.is_empty():
		visitor.path = find_path(visitor.position, visitor.path.back())


func _get_nearest(cells: Array[Vector2i], point: Vector2) -> Vector2i:
	var best: Vector2i = cells[0]
	for cell: Vector2i in cells:
		if point.distance_squared_to(cell) < point.distance_squared_to(best):
			best = cell
	return best


func _build_grid() -> void:
	var size: Vector2i = _factory.zone.size
	_grid.region = Rect2i(Vector2i.ZERO, size)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ALWAYS
	_grid.update()
	for y: int in size.y:
		for x: int in size.x:
			if x == 0 or y == 0 or x == size.x - 1 or y == size.y - 1:
				_border.append(Vector2i(x, y))


func _on_building_added(building: Building) -> void:
	_grid.obstacles[building.cell] = building.is_conveyor()
	_grid.set_point_weight_scale(building.cell, CONVEYOR_WEIGHT if building.is_conveyor() else BUILDING_WEIGHT)
	revision += 1


func _on_building_dropped(building: Building) -> void:
	_grid.obstacles.erase(building.cell)
	_grid.set_point_weight_scale(building.cell, 1.0)
	revision += 1
