extends TestCase
## Sortie de crise : l'alerte n'apparaît que sans argent pour réparer, et le montant annoncé est le vrai.

var _factory: FactorySystem
var _network: NetworkSystem
var _advice: WreckAdvice
var _extractor: Building
var _smelter: Building


func _init() -> void:
	var game: Game = Game.new(SimulationConfig.load_from_file(), 3)
	_factory = game.factory
	_network = game.network
	_factory.locked.clear()
	_factory.credits = 5000
	_factory.place(&"relay", Vector2i(7, 2), 0)
	_extractor = _factory.place(&"extractor", Vector2i(3, 4), 0)
	_smelter = _factory.place(&"smelter", Vector2i(9, 4), 0)
	_advice = WreckAdvice.new(_factory, _network)


func test_silent_while_a_repair_is_affordable() -> void:
	_factory.credits = 0
	check_equal(_advice.describe_crisis(), "", "aucune épave")
	_factory.break_building(_extractor.id)
	_factory.break_building(_smelter.id)
	_factory.credits = _factory.get_repair_cost(_extractor)
	check_equal(_advice.describe_crisis(), "", "la moins chère est réparable")
	_factory.credits -= 1
	check(_advice.describe_crisis().contains("mes 2 épaves en rendrait 160"), _advice.describe_crisis())
	_factory.remove(_smelter.id)
	check_equal(_advice.describe_crisis(), "", "les crédits rendus sortent de la crise")


func test_the_promised_credits_are_paid() -> void:
	_factory.break_building(_smelter.id)
	_network.cut_link(_network.get_links(_smelter)[0].id)
	_factory.credits = 30
	var promised: int = _advice.get_salvage(_smelter)
	check_equal(promised, 80, "moitié du prix, moins le câble coupé")
	check(_advice.describe_crisis().contains("mon épave en rendrait 80"), _advice.describe_crisis())
	_factory.remove(_smelter.id)
	check_equal(_factory.credits, 30 + promised, "promesse tenue")


func test_a_lost_robot_is_announced() -> void:
	_factory.set_operator(_smelter.id, Building.ROBOT)
	_factory.break_building(_smelter.id)
	check(_advice.describe_wreck(_smelter).ends_with("(+100 crédits, robot perdu)"), _advice.describe_wreck(_smelter))
