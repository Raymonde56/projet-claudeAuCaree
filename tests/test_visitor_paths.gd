extends TestCase
## Les visiteurs marchent comme des piétons : ils ne coupent pas les coins et franchissent un tapis tout droit.

var _factory: FactorySystem


func _init() -> void:
	var zone: Zone = Zone.new()
	zone.size = Vector2i(16, 16)
	zone.start_credits = 100000
	_factory = FactorySystem.new(FactoryCatalog.load_from_file(), zone)


func test_does_not_cut_corners() -> void:
	_factory.place(&"smelter", Vector2i(8, 8), 0)
	var paths: VisitorPaths = VisitorPaths.new(_factory)
	for from: Vector2i in [Vector2i(4, 4), Vector2i(12, 4), Vector2i(4, 9), Vector2i(8, 3)]:
		for to: Vector2i in [Vector2i(9, 9), Vector2i(7, 9), Vector2i(9, 7), Vector2i(8, 12)]:
			_check_walk(paths, from, to)


func test_crosses_a_belt_straight() -> void:
	for y: int in 16:
		_factory.place(&"conveyor", Vector2i(8, y), 1)
	var paths: VisitorPaths = VisitorPaths.new(_factory)
	var crossed: int = 0
	for cell: Vector2i in _check_walk(paths, Vector2i(3, 4), Vector2i(13, 11)):
		crossed += int(_factory.get_building_at(cell) != null)
	check_equal(crossed, 1, "un seul tapis franchi")


func test_same_path_every_time() -> void:
	for y: int in range(3, 13):
		_factory.place(&"conveyor", Vector2i(8, y), 1)
	var first: Array[Vector2i] = VisitorPaths.new(_factory).find_path(Vector2(2, 8), Vector2i(14, 7))
	var second: Array[Vector2i] = VisitorPaths.new(_factory).find_path(Vector2(2, 8), Vector2i(14, 7))
	check_equal(first, second, "deux calculs donnent le même trajet")


func test_goes_straight_once_demolished() -> void:
	var smelter: Building = _factory.place(&"smelter", Vector2i(8, 8), 0)
	var paths: VisitorPaths = VisitorPaths.new(_factory)
	_factory.remove(smelter.id)
	check_equal(paths.find_path(Vector2(4, 4), Vector2i(12, 12)).size(), 8, "plus rien à contourner")


func _check_walk(paths: VisitorPaths, from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = paths.find_path(Vector2(from), to)
	var previous: Vector2i = from
	for cell: Vector2i in path:
		var step: Vector2i = cell - previous
		if step.x != 0 and step.y != 0:
			for touched: Vector2i in [previous, cell, previous + Vector2i(step.x, 0), previous + Vector2i(0, step.y)]:
				check(_factory.get_building_at(touched) == null, "pas en biais contre un bâtiment en %s" % touched)
		previous = cell
	check_equal(previous, to, "il arrive")
	return path
