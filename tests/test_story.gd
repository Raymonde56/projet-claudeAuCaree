extends TestCase
## Joue l'acte 1 comme une personne : mêmes crédits, mêmes déblocages, aucun raccourci.

const TICK: float = 0.1
const LIMIT_SECONDS: float = 900.0
const REPAIR_TICKS: int = 100
const PATH: String = "user://test_story.json"

var _game: Game
var _factory: FactorySystem
var _highest_mistrust: float = 0.0
var _received: Array[StringName] = []


func _init() -> void:
	_game = Game.new(SimulationConfig.load_from_file(), 11)
	_factory = _game.factory


func _run(seconds: float) -> void:
	for i: int in roundi(seconds / TICK):
		_game.simulation.advance(TICK)


# Avance jusqu'à la fin de l'objectif. Renvoie false si le temps limite est dépassé.
func _finish(id: StringName) -> bool:
	check_equal(_game.story.get_objective().id, id, "objectif en cours")
	for i: int in roundi(LIMIT_SECONDS / TICK):
		if _game.story.is_finished() or _game.story.get_objective().id != id:
			return true
		_live()
	check(false, "objectif jamais atteint : %s" % id)
	return false


# Comme une personne : attend d'avoir de quoi payer.
func _place(type_id: StringName, cell: Vector2i, rotation_steps: int = 0) -> void:
	_wait_credits(_factory.catalog.types[type_id].cost)
	check(_factory.place(type_id, cell, rotation_steps) != null, "%s posé en %s (%s, %d crédits)" % [
			type_id, cell, _factory.check_placement(type_id, cell), _factory.credits])


func _place_line(from: Vector2i, count: int, rotation_steps: int) -> void:
	for i: int in count:
		_place(&"conveyor", from + Building.DIRECTIONS[rotation_steps] * i, rotation_steps)


func _wait_credits(amount: int) -> void:
	for i: int in roundi(LIMIT_SECONDS / TICK):
		if _factory.credits >= amount:
			return
		_live()


# Un tick de jeu, en réparant ce qui est cassé toutes les dix secondes.
func _live() -> void:
	_game.simulation.advance(TICK)
	if _game.simulation.tick % REPAIR_TICKS != 0:
		return
	for link: NetworkLink in _game.network.links.values():
		_game.network.repair_link(link.id)
	for building: Building in _factory.buildings.values():
		if building.is_broken():
			_factory.repair_building(building.id)
	for line: TransportLine in _game.transport.lines:
		for truck: Truck in line.trucks:
			_game.transport.repair_truck(truck)


func _hire_robot(cell: Vector2i) -> void:
	_wait_credits(_factory.catalog.operator_costs[Building.ROBOT])
	check(_factory.set_operator(_factory.get_building_at(cell).id, Building.ROBOT), "robot en %s" % cell)
	_highest_mistrust = maxf(_highest_mistrust, _game.mistrust.value)


# Extracteur, fonderie et deux robots : 36 plaques par minute.
func _place_foundry(row: int) -> void:
	_place(&"extractor", Vector2i(3, row))
	_place_line(Vector2i(4, row), 5, 0)
	_place(&"smelter", Vector2i(9, row))


func test_first_zone_can_be_finished() -> void:
	_place(&"relay", Vector2i(7, 2))
	_place(&"extractor", Vector2i(3, 4))
	_finish(&"wake_extractor")
	_place_line(Vector2i(4, 4), 10, 0)
	_place_line(Vector2i(14, 4), 2, 1)
	_place_line(Vector2i(14, 6), 7, 0)
	_finish(&"first_metal")
	_factory.remove(_factory.get_building_at(Vector2i(9, 4)).id)
	_place(&"smelter", Vector2i(9, 4))
	_finish(&"first_plates")
	_hire_robot(Vector2i(3, 4))
	_finish(&"first_robot")
	_hire_robot(Vector2i(9, 4))
	_finish(&"steady_flow")
	_place(&"relay", Vector2i(6, 7))
	_place_foundry(9)
	_place_line(Vector2i(10, 9), 11, 0)
	_place_line(Vector2i(21, 9), 3, 3)
	for cell: Vector2i in [Vector2i(3, 9), Vector2i(9, 9)]:
		_hire_robot(cell)
	_finish(&"robot_shift")
	for cell: Vector2i in [Vector2i(8, 0), Vector2i(9, 0), Vector2i(11, 0), Vector2i(12, 0)]:
		_place(&"generator", cell)
	_finish(&"restore_power")
	_open_quarry()
	_finish(&"open_quarry")
	_wait_credits(_game.transport.truck_cost)
	var line: TransportLine = _game.transport.add_line(_at(Vector2i(50, 3)), _at(Vector2i(23, 12)))
	check(line != null, "ligne")
	_finish(&"first_line")
	_finish(&"quarry_loads")
	_check_copy()
	_grow_quarry()
	for i: int in 2:
		_wait_credits(_game.transport.truck_cost)
		_game.transport.add_truck(line)
	_finish(&"central_zone")
	check(_game.story.is_finished(), "chapitre terminé")
	check_equal(_game.story.unlocked.back().type, StoryEntry.ENDING, "la fin est le dernier texte")
	var minutes: float = _game.simulation.tick * TICK / 60.0
	check(minutes > 15.0 and minutes < 40.0, "le chapitre dure une demi-heure (%.1f min)" % minutes)
	check(_highest_mistrust > 20.0, "la méfiance passe le seuil des premiers saboteurs (%.1f)" % _highest_mistrust)
	check_equal(_factory.locked.keys(), [&"drill", &"assembler", &"workshop", &"wire_mill", &"winder", &"arm_line", &"sand_pit", &"glass_furnace", &"mast", &"pylon"] as Array[StringName], "seul le chapitre suivant reste bloqué")


# Deux extracteurs et deux fonderies à la carrière, puis les deux quais. Celui de l'usine rejoint la livraison.
func _open_quarry() -> void:
	for cell: Vector2i in [Vector2i(16, 3), Vector2i(22, 3), Vector2i(28, 4), Vector2i(34, 4), Vector2i(40, 4), Vector2i(46, 4), Vector2i(50, 6), Vector2i(55, 6), Vector2i(18, 8), Vector2i(19, 12)]:
		_place(&"relay", cell)
	for cell: Vector2i in [Vector2i(14, 2), Vector2i(16, 1)]:
		_place(&"generator", cell)
	for row: int in [2, 3]:
		_place_quarry_foundry(row)
	_place(&"merger_3", Vector2i(51, 3), 2)
	_place(&"conveyor", Vector2i(51, 2), 1)
	_place_line(Vector2i(22, 12), 6, 3)
	_place(&"conveyor", Vector2i(22, 6), 2)
	_place(&"dock", Vector2i(50, 3), 2)
	_place(&"dock", Vector2i(23, 12), 0)


func _place_quarry_foundry(row: int) -> void:
	_place(&"extractor", Vector2i(58, row), 2)
	_place_line(Vector2i(57, row), 3, 2)
	_place(&"smelter", Vector2i(54, row), 2)
	_place_line(Vector2i(53, row), 2, 2)


# La vieille veine s'épuise : une troisième fonderie, au sud de la carrière, la remplace.
func _grow_quarry() -> void:
	_place(&"relay", Vector2i(55, 10))
	_place_quarry_foundry(12)
	_place_line(Vector2i(51, 12), 9, 3)
	for cell: Vector2i in [Vector2i(58, 2), Vector2i(58, 3), Vector2i(58, 12), Vector2i(54, 3), Vector2i(54, 2), Vector2i(54, 12)]:
		_hire_robot(cell)


func _at(cell: Vector2i) -> Building:
	return _factory.get_building_at(cell)


func _check_copy() -> void:
	SaveFile.write(_game.save_state(), PATH)
	var errors: Array[String] = []
	var copy: Game = Game.new(SimulationConfig.load_from_file(), 1, true, SaveFile.read(PATH, Game.SAVE_SCHEMA, errors))
	SaveFile.remove(PATH)
	check_equal(errors + copy.errors, [] as Array[String], "lecture")
	check_equal(copy.transport.hauled, _game.transport.hauled, "objets déchargés")
	check_equal(JSON.stringify(copy.transport.save_state()), JSON.stringify(_game.transport.save_state()), "camions")
	check_equal(copy.story.get_objective().id, _game.story.get_objective().id, "objectif")


func test_locked_buildings_are_refused() -> void:
	check_equal(_factory.check_placement(&"smelter", Vector2i(9, 4)), FactorySystem.LOCKED, "fonderie")
	check(_factory.place(&"smelter", Vector2i(9, 4), 0) == null, "rien n'est posé")
	check_equal(_factory.check_placement(&"relay", Vector2i(9, 4)), FactorySystem.VALID, "relais")


func test_sandbox_has_no_locks() -> void:
	var sandbox: Game = Game.new(SimulationConfig.load_from_file(), 1, false)
	check(sandbox.errors.is_empty() and sandbox.story == null, "pas d'histoire")
	check(sandbox.factory.locked.is_empty(), "tout est ouvert")


func test_journal_waits_for_the_player() -> void:
	Events.journal_reached.connect(_on_journal_reached)
	_run(1.0)
	check(_game.story.reached_journals.is_empty(), "le noyau seul n'atteint rien")
	check(not _game.story.open_journal(&"journal_core"), "trop loin pour être ouvert")
	_place(&"relay", Vector2i(12, 3))
	_run(5.0)
	Events.journal_reached.disconnect(_on_journal_reached)
	check_equal(_received, [&"journal_core"] as Array[StringName], "annoncé une seule fois")
	check(_game.story.hidden_journals.has(&"journal_core"), "il ne s'ouvre pas tout seul")
	check(_game.story.open_journal(&"journal_core"), "ouvert par le joueur")
	check_equal(_game.story.unlocked.back().id, &"journal_core", "texte reçu")
	check_equal(_game.story.hidden_journals.size(), 4, "les autres attendent encore")
	check(not _game.story.open_journal(&"journal_core"), "déjà lu")


func test_journal_is_lost_with_its_network() -> void:
	_place(&"relay", Vector2i(12, 3))
	_run(1.0)
	_factory.remove(_factory.get_building_at(Vector2i(12, 3)).id)
	_run(1.0)
	check(not _game.story.open_journal(&"journal_core"), "le réseau ne va plus jusqu'à lui")


func _on_journal_reached(id: StringName) -> void:
	_received.append(id)


func test_journal_needs_a_linked_building() -> void:
	_place(&"relay", Vector2i(19, 12))
	_run(1.0)
	check(_game.story.reached_journals.is_empty(), "un relais isolé n'atteint rien")


func test_message_is_sent_once() -> void:
	Events.story_entry_unlocked.connect(_on_entry)
	_game.mistrust.value = 30.0
	_run(5.0)
	Events.story_entry_unlocked.disconnect(_on_entry)
	check_equal(_received, [&"awakening", &"mistrust_20"] as Array[StringName], "messages")


func _on_entry(id: StringName, _type: StringName) -> void:
	_received.append(id)


func test_ending_depends_on_mistrust() -> void:
	for expected: Array in [[5.0, &"ending_trusted"], [40.0, &"ending_watched"], [100.0, &"ending_feared"]]:
		_game.mistrust.value = expected[0]
		check_equal(_game.story._choose_ending(), expected[1], "méfiance %d" % expected[0])
