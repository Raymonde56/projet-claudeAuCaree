extends TestCase
## Chapitre 3 : le syndicat, ses grèves et son accord, puis le chapitre joué du début à la fin.

const VillageTest: GDScript = preload("res://tests/test_village.gd")
const TICK: float = 0.1
const PATH: String = "user://test_union.json"

var _config: SimulationConfig = SimulationConfig.load_from_file()
var _game: Game
var _factory: FactorySystem
var _union: UnionSystem
var _play: TestCase


# Salle d'essai avec des machines à l'arrêt : seul le nombre d'ouvriers et de robots compte ici.
func _start(humans: int, robots: int) -> void:
	_game = Game.new(_config, 3, false)
	check_equal(_game.errors, [] as Array[String], "réglages")
	_use(_game)
	_factory.credits = 10000
	for i: int in humans + robots:
		var machine: Building = _factory.place(&"smelter", Vector2i(10 + i, 13), 0)
		if i >= humans:
			_factory.set_operator(machine.id, Building.ROBOT)
	_game.mistrust.scar = 0.0
	_game.mistrust.value = 50.0


func _use(game: Game) -> void:
	_game = game
	_factory = game.factory
	_union = game.union


func _step(seconds: float) -> void:
	for i: int in roundi(seconds / TICK):
		_union.step(i, TICK)


func _get_worker(operator: StringName) -> Building:
	for building: Building in _factory.buildings.values():
		if building.is_machine() and building.operator == operator:
			return building
	return null


func test_too_many_robots_lead_to_a_strike() -> void:
	_start(1, 5)
	_step(1.0)
	check_equal(_union.phase, UnionSystem.NOTICE, "préavis")
	_step(30.0)
	check_equal(_union.phase, UnionSystem.STRIKE, "grève")
	check(_factory.is_on_strike, "ouvriers arrêtés")
	_step(46.0)
	check_equal(_union.phase, UnionSystem.CALM, "reprise")
	check(not _factory.is_on_strike, "ouvriers au travail")
	_step(60.0)
	check_equal(_union.strikes, 1, "un répit entre deux grèves")
	_step(100.0)
	check_equal(_union.strikes, 2, "puis une nouvelle grève")


func test_hiring_back_cancels_the_notice() -> void:
	_start(2, 4)
	_step(1.0)
	check_equal(_union.phase, UnionSystem.NOTICE, "préavis")
	_factory.set_operator(_get_worker(Building.ROBOT).id, Building.HUMAN)
	_step(60.0)
	check_equal(_union.strikes, 0, "pas de grève")


func test_balanced_crew_is_left_alone() -> void:
	_start(2, 3)
	_step(300.0)
	check_equal(_union.strikes, 0, "60 % de robots sont tolérés")


func test_only_humans_strike() -> void:
	_start(1, 1)
	for machine: Building in [_get_worker(Building.HUMAN), _get_worker(Building.ROBOT)]:
		machine.stock_in[&"metal"] = 4
		_factory.set_network_speed(machine, 1.0)
	_factory.is_on_strike = true
	for i: int in 10:
		_factory.step(i + 1, TICK)
	check_equal(_get_worker(Building.HUMAN).state, Building.IDLE, "ouvrier en grève")
	check_equal(_get_worker(Building.ROBOT).state, Building.RUNNING, "robot au travail")
	_factory.is_on_strike = false
	_factory.step(11, TICK)
	check_equal(_get_worker(Building.HUMAN).state, Building.RUNNING, "reprise")


func test_agreement_needs_enough_workers() -> void:
	_start(3, 5)
	check_equal(_union.check_agreement(), UnionSystem.TOO_FEW_WORKERS, "trois ouvriers")
	check(not _union.sign_agreement(), "refusé")
	_factory.set_operator(_get_worker(Building.ROBOT).id, Building.HUMAN)
	_step(35.0)
	_union.phase = UnionSystem.STRIKE
	_factory.is_on_strike = true
	check(_union.sign_agreement(), "quatre ouvriers suffisent")
	check_equal(_union.phase, UnionSystem.CALM, "fin de la grève")
	check(not _factory.is_on_strike, "reprise du travail")
	var before: float = _game.mistrust.value
	_step(60.0)
	check(absf(_game.mistrust.value - (before - 0.75)) < 0.001, "l'accord tenu calme les habitants")


func test_broken_agreement_leaves_a_scar() -> void:
	_start(4, 1)
	check(_union.sign_agreement(), "accord")
	var worker: Building = _get_worker(Building.HUMAN)
	_factory.remove(worker.id)
	_step(15.0)
	check(_union.is_signed, "le temps de réembaucher")
	_game.mistrust.scar = 0.0
	var before: float = _game.mistrust.value
	_step(6.0)
	check(not _union.is_signed, "accord rompu")
	check_equal(_union.broken_agreements, 1, "rupture comptée")
	check_equal(_union.phase, UnionSystem.STRIKE, "grève immédiate")
	check_equal(_game.mistrust.scar, 4.0, "trace définitive")
	check(absf(_game.mistrust.value - (before + 12.0)) < 0.001, "méfiance")
	_factory.place(&"smelter", Vector2i(23, 13), 0)
	check_equal(_union.check_agreement(), UnionSystem.DISTRUST, "le syndicat refuse d'abord")
	_step(121.0)
	check_equal(_union.check_agreement(), UnionSystem.VALID, "puis accepte")


func test_no_hall_no_strike() -> void:
	_use(Game.new(_config, 3))
	_factory.locked.clear()
	_factory.credits = 10000
	for i: int in 6:
		_factory.set_operator(_factory.place(&"smelter", Vector2i(10 + i, 13), 0).id, Building.ROBOT)
	_step(200.0)
	check_equal(_union.strikes, 0, "aucun syndicat au chapitre 1")
	check(not _union.sign_agreement(), "rien à signer")


func test_robot_cannot_run_a_workshop() -> void:
	_start(0, 0)
	var workshop: Building = _factory.place(&"workshop", Vector2i(10, 12), 0)
	check(not _factory.set_operator(workshop.id, Building.ROBOT), "robot refusé")
	check_equal(workshop.operator, Building.HUMAN, "ouvrier")


func test_union_state_is_saved() -> void:
	var village: TestCase = _open_union()
	_factory.set_operator(_get_worker(Building.ROBOT).id, Building.HUMAN)
	_step(3.0)
	_union.phase = UnionSystem.STRIKE
	_union.time_left = 12.0
	_union.strikes = 2
	SaveFile.write(_game.save_state(), PATH)
	var errors: Array[String] = []
	var copy: Game = Game.new(_config, 1, true, SaveFile.read(PATH, Game.SAVE_SCHEMA, errors))
	SaveFile.remove(PATH)
	check_equal(errors + copy.errors, [] as Array[String], "lecture")
	check_equal(copy.union.save_state(), _union.save_state(), "syndicat")
	check(copy.factory.is_on_strike, "grève en cours")
	check_equal(village.failures, PackedStringArray(), "chapitre 2")


func test_third_chapter_can_be_finished() -> void:
	var play: TestCase = _open_union()
	check_equal(_game.village.get_houses().size(), 14, "maisons")
	_factory.credits = 3000
	for cell: Vector2i in [Vector2i(75, 4), Vector2i(81, 4), Vector2i(87, 3), Vector2i(84, 8)]:
		play._place(&"relay", cell)
	for cell: Vector2i in [Vector2i(18, 1), Vector2i(18, 3), Vector2i(20, 1), Vector2i(20, 4), Vector2i(23, 1)]:
		play._place(&"generator", cell)
	play._repair_everything()
	play._finish(&"ninth_house")
	for cell: Vector2i in [Vector2i(9, 4), Vector2i(9, 9), Vector2i(75, 6), Vector2i(71, 6)]:
		_factory.set_operator(_factory.get_building_at(cell).id, Building.HUMAN)
	check(_union.sign_agreement(), "accord (%s)" % _union.check_agreement())
	play._finish(&"first_agreement")
	_build_workshop(play)
	play._finish(&"first_modules")
	play._finish(&"shared_modules")
	play._finish(&"union_orders")
	play._supply_work(&"school", 1)
	play._finish(&"school_walls")
	for x: int in [15, 16, 17]:
		play._place(&"smelter", Vector2i(x, 13))
	play._finish(&"hired_workers")
	play._supply_work(&"school", 2)
	play._finish(&"school_roof")
	play._repair_everything()
	play._finish(&"both_villages")
	_open_second_line(play)
	play._finish(&"second_line")
	play._buy_upgrades(3)
	play._finish(&"union_upgrades")
	play._supply_work(&"school", 3)
	play._finish(&"school_machines")
	play._finish_rate(&"union_modules")
	check(_game.story.is_finished(), "chapitre terminé")
	check_equal(_factory.locked.keys(), [&"wire_mill", &"winder", &"arm_line", &"sand_pit", &"glass_furnace", &"mast", &"pylon"] as Array[StringName], "il ne manque que les chapitres suivants")
	check(_union.is_signed, "accord tenu")
	check_equal(play.failures, PackedStringArray(), "partie")


# Une boucle par le sud : une seconde ligne de relais le long de la route, du noyau au bout du premier village.
func _open_second_line(play: TestCase) -> void:
	var path: Array[Vector2i] = [_game.network.get_core().cell, Vector2i(15, 5), Vector2i(20, 8), Vector2i(23, 8), Vector2i(27, 9), Vector2i(33, 9),
			Vector2i(39, 8), Vector2i(45, 8), Vector2i(51, 8), Vector2i(57, 8), Vector2i(61, 8), Vector2i(66, 8)]
	for cell: Vector2i in path.slice(1):
		play._place(&"relay", cell)
	play._repair_everything()
	for i: int in path.size() - 1:
		var from: Building = _factory.get_building_at(path[i])
		var to: Building = _factory.get_building_at(path[i + 1])
		if _game.network.find_link(from, to) == null:
			check(_game.network.add_link(from, to) != null, "câble %s à %s (%s)" % [path[i], path[i + 1], _game.network.check_link(from, to)])


# L'atelier prend la place d'un convoyeur entre l'assembleur et le marché. Une porte et une minuterie
# partagent les plaques entre les deux.
func _build_workshop(play: TestCase) -> void:
	for cell: Vector2i in [Vector2i(70, 6), Vector2i(70, 9), Vector2i(71, 9)]:
		_factory.remove(_factory.get_building_at(cell).id)
	play._line(Vector2i(70, 9), 1, 3)
	play._place(&"gate", Vector2i(70, 8), 3)
	play._line(Vector2i(70, 7), 1, 3)
	play._place(&"workshop", Vector2i(70, 6), 2)
	play._place(&"timer", Vector2i(69, 5))


# Partie arrivée au bout du chapitre 2, puis carte du chapitre 3.
func _open_union() -> TestCase:
	var play: TestCase = VillageTest.new()
	play.test_second_chapter_can_be_finished()
	var next: Game = Game.new(_config, 8, true, play._game.save_for_next_chapter())
	check_equal(next.errors, [] as Array[String], "ouverture")
	play._game = next
	play._factory = next.factory
	_play = play
	_use(next)
	return play
