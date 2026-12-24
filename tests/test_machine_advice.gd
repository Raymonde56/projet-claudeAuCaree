extends TestCase
## Conseil au survol : le goulot est nommé, et un robot inutile est annoncé avant l'achat.

const TICK: float = 0.1
## Durée d'extraction qui donne à l'extracteur exactement le débit de la fonderie.
const BALANCED_SECONDS: float = 1.5

var _game: Game
var _factory: FactorySystem
var _advice: MachineAdvice
var _extractor: Building
var _smelter: Building


func _run(seconds: float) -> void:
	for i: int in roundi(seconds / TICK):
		_game.mistrust.value = 10.0
		_game.simulation.advance(TICK)


func _line(from: Vector2i, count: int, rotation_steps: int) -> void:
	for i: int in count:
		_factory.place(&"conveyor", from + Building.DIRECTIONS[rotation_steps] * i, rotation_steps)


# Un extracteur et une fonderie, jusqu'à la livraison.
func _start(is_balanced: bool = false) -> void:
	_game = Game.new(SimulationConfig.load_from_file(), 3)
	_factory = _game.factory
	if is_balanced:
		_factory.catalog.types[&"extractor"].recipe_seconds = BALANCED_SECONDS
	_factory.locked.clear()
	_factory.credits = 5000
	_factory.place(&"relay", Vector2i(7, 2), 0)
	_factory.place(&"generator", Vector2i(8, 0), 0)
	_extractor = _factory.place(&"extractor", Vector2i(3, 4), 0)
	_line(Vector2i(4, 4), 5, 0)
	_smelter = _factory.place(&"smelter", Vector2i(9, 4), 0)
	_line(Vector2i(10, 4), 4, 0)
	_line(Vector2i(14, 4), 2, 1)
	_line(Vector2i(14, 6), 7, 0)
	_advice = MachineAdvice.new(_factory, _game.stats)


func _count_plates(seconds: float) -> int:
	var before: int = _factory.produced.get(&"plate", 0)
	_run(seconds)
	return _factory.produced.get(&"plate", 0) - before


func test_new_machine_is_not_judged() -> void:
	_start()
	_run(5.0)
	check_equal(_advice.read(_extractor), "", "trop tôt")


# La raison de poser un premier robot : la fonderie est la machine lente, et la remplacer suffit.
func test_one_robot_on_the_slowest_machine_pays_off() -> void:
	_start()
	_run(180.0)
	check(_advice.read(_extractor).ends_with(MachineAdvice.USELESS_TEXT), "extracteur : %s" % _advice.read(_extractor))
	check_equal(_advice.read(_smelter), "", "rien contre un robot à la fonderie")
	var before: int = _count_plates(120.0)
	_factory.set_operator(_smelter.id, Building.ROBOT)
	_run(120.0)
	check(_count_plates(120.0) >= before * 1.4, "un seul robot accélère toute la ligne")


func test_a_robot_alone_is_useless_on_a_balanced_line() -> void:
	_start(true)
	_run(180.0)
	check_equal(_advice.read(_extractor), MachineAdvice.OUTPACED_TEXT % "fonderie", "extracteur")
	check_equal(_advice.read(_smelter), MachineAdvice.STARVED_TEXT % "métal", "fonderie")
	var before: int = _count_plates(120.0)
	_factory.set_operator(_extractor.id, Building.ROBOT)
	_run(180.0)
	check(absi(_count_plates(120.0) - before) <= 1, "le conseil disait vrai")


func test_the_second_robot_is_welcome() -> void:
	_start()
	_factory.set_operator(_extractor.id, Building.ROBOT)
	_run(180.0)
	check(_advice.read(_extractor).begins_with("attend"), "l'extracteur attend : %s" % _advice.read(_extractor))
	check(not _advice.read(_extractor).contains("robot"), "il a déjà son robot")
	check_equal(_advice.read(_smelter), "", "rien contre un robot à la fonderie")
	var before: int = _count_plates(120.0)
	_factory.set_operator(_smelter.id, Building.ROBOT)
	_run(120.0)
	check(_count_plates(120.0) > before * 1.5, "et il accélère bien la ligne")


func test_missing_input_is_named() -> void:
	_start(true)
	_factory.set_operator(_smelter.id, Building.ROBOT)
	_run(180.0)
	check(_advice.read(_smelter).contains("il manque du métal"), _advice.read(_smelter))


func test_a_cut_or_stopped_machine_is_left_to_other_alerts() -> void:
	_start()
	_run(120.0)
	for state: StringName in [Building.SLOWED, Building.UNLINKED, Building.BROKEN]:
		_smelter.state = state
		check_equal(_advice.read(_smelter), "", String(state))


func test_every_item_can_be_named() -> void:
	_start()
	for item: StringName in _factory.catalog.prices:
		check(not MachineAdvice._name_missing(item).is_empty() and UiTexts.NAMES.has(item), String(item))
