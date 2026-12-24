extends TestCase

const TICK: float = 0.1

var _factory: FactorySystem


func _init() -> void:
	var zone: Zone = Zone.new()
	zone.size = Vector2i(20, 10)
	zone.start_credits = 1000
	zone.deposits[Vector2i(2, 2)] = true
	_factory = FactorySystem.new(FactoryCatalog.load_from_file(), zone)


func _run(ticks: int) -> void:
	for i: int in ticks:
		_factory.step(i + 1, TICK)


func test_wreck_stops_and_blocks_the_line() -> void:
	_factory.place(&"extractor", Vector2i(2, 2), 0)
	_factory.place(&"conveyor", Vector2i(3, 2), 0)
	var smelter: Building = _factory.place(&"smelter", Vector2i(4, 2), 0)
	_run(200)
	check(_factory.count_items(smelter) > 0, "la fonderie travaille")
	_factory.break_building(smelter.id)
	_run(200)
	check_equal(smelter.state, Building.BROKEN, "elle reste détruite")
	check_equal(_factory.count_items(smelter), 0, "stocks perdus, rien n'entre")
	_factory.repair_building(smelter.id)
	_run(200)
	check(_factory.count_items(smelter) > 0, "elle repart après réparation")


func test_repair_cost() -> void:
	var smelter: Building = _factory.place(&"smelter", Vector2i(4, 2), 0)
	var credits: int = _factory.credits
	check(not _factory.repair_building(smelter.id), "rien à réparer")
	_factory.break_building(smelter.id)
	_factory.credits = 99
	check(not _factory.repair_building(smelter.id), "pas assez de crédits")
	_factory.credits = credits
	check(_factory.repair_building(smelter.id), "réparée")
	check_equal(_factory.credits, credits - 100, "la moitié du prix")


func test_removing_a_wreck_is_not_a_free_repair() -> void:
	var credits: int = _factory.credits
	var smelter: Building = _factory.place(&"smelter", Vector2i(4, 2), 0)
	_factory.break_building(smelter.id)
	_factory.remove(smelter.id)
	check_equal(_factory.credits, credits - 100, "démonter coûte autant que réparer")


func test_operator_stays_but_cannot_change() -> void:
	var smelter: Building = _factory.place(&"smelter", Vector2i(4, 2), 0)
	_factory.set_operator(smelter.id, Building.ROBOT)
	_factory.break_building(smelter.id)
	check(not _factory.set_operator(smelter.id, Building.HUMAN), "pas de changement sur une épave")
	_factory.repair_building(smelter.id)
	check_equal(smelter.operator, Building.ROBOT, "le robot est toujours là")
