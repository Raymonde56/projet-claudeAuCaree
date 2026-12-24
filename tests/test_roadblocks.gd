extends TestCase
## Barrages routiers et grève des conducteurs : camions arrêtés, réponses du joueur, pylônes, vagues, sauvegarde.

const TICK: float = 0.1
const PATH: String = "user://test_roadblocks.json"
const CITY: int = 6
const UNION: int = 3
const QUARRY_CELL: Vector2i = Vector2i(50, 5)
const FACTORY_CELL: Vector2i = Vector2i(23, 5)

var _config: SimulationConfig = SimulationConfig.load_from_file()
var _game: Game
var _line: TransportLine


# Une ligne de la carrière à l'usine, ses deux quais toujours reliés et le premier toujours plein.
func _start(chapter: int = CITY) -> void:
	var values: Dictionary = Game.new(_config, 3).save_for_next_chapter()
	values["chapter"] = chapter
	_use(Game.new(_config, 5, true, values))
	_game.factory.locked.clear()
	_game.factory.credits = 20000
	var from: Building = _game.factory.place(TransportSystem.DOCK, QUARRY_CELL, 2)
	var to: Building = _game.factory.place(TransportSystem.DOCK, FACTORY_CELL, 0)
	_line = _game.transport.add_line(from, to)
	check(_line != null, "ligne ouverte")


func _use(game: Game) -> void:
	_game = game
	check_equal(game.errors, [] as Array[String], "ouverture")


# Seulement la route : les habitants n'ont pas à intervenir ici.
func _run(seconds: float) -> void:
	for i: int in roundi(seconds / TICK):
		for dock: Building in [_line.from, _line.to]:
			dock.network_speed = 1.0
		_line.from.stock_in[&"metal"] = 20
		_line.to.stock_out.clear()
		_game.transport.step(i, TICK)
		_game.roadblocks.step(i, TICK)


# Avance jusqu'au prochain barrage.
func _wait_block() -> void:
	for i: int in 3000:
		if _game.roadblocks.is_blocked():
			return
		_run(TICK)
	check(false, "aucun barrage")


func test_nothing_blocks_the_road_before_the_story_asks() -> void:
	_start()
	_run(300.0)
	check(not _game.roadblocks.is_blocked() and _game.roadblocks.ended == 0, "route libre")


func test_trucks_wait_on_both_sides_then_go_on() -> void:
	_start()
	for i: int in 5:
		_game.transport.add_truck(_line)
	_run(60.0)
	_game.roadblocks.start()
	_wait_block()
	check(_line.road.has(_game.roadblocks.cell), "barrage sur la ligne")
	check(_game.roadblocks.cell.x in range(27, 47), "sur la route, pas dans une cour (%s)" % _game.roadblocks.cell)
	check(_game.transport.is_line_blocked(_line), "la ligne le sait")
	var index: int = _line.road.find(_game.roadblocks.cell)
	var lap: float = 2.0 * _line.get_length()
	for i: int in 900:
		_run(TICK)
		for truck: Truck in _line.trucks:
			for place: float in [float(index), lap - index]:
				if absf(truck.position - place) < TransportSystem.BLOCK_GAP - 0.01:
					check(false, "un camion est dans le barrage")
					return
	var before: int = _game.transport.hauled
	_run(20.0)
	check_equal(_game.transport.hauled, before, "plus rien ne passe")
	_run(15.0)
	check_equal([_game.roadblocks.phase, _game.roadblocks.ended], [RoadblockSystem.OPEN, 1], "il finit par partir")
	_run(60.0)
	check(_game.transport.hauled > before, "les camions repartent")


func test_a_short_line_can_be_blocked_too() -> void:
	_start()
	_game.transport.remove_line(_line)
	var from: Building = _game.factory.place(TransportSystem.DOCK, Vector2i(61, 3), 0)
	var to: Building = _game.factory.place(TransportSystem.DOCK, Vector2i(63, 9), 2)
	_line = _game.transport.add_line(from, to)
	_run(30.0)
	_game.roadblocks.start()
	_wait_block()
	check_equal(_game.roadblocks.cell, Vector2i(62, 6), "au milieu")
	check(_line.trucks.all(func(truck: Truck) -> bool: return absf(truck.position - 3.0) > 1.5), "pas sur un camion")


# Six camions sur une route de sept cellules, ou une file que rien ne vide : l'histoire avance quand même.
func test_a_crowded_road_never_stops_the_story() -> void:
	_start()
	_game.transport.remove_line(_line)
	var from: Building = _game.factory.place(TransportSystem.DOCK, Vector2i(61, 3), 0)
	var to: Building = _game.factory.place(TransportSystem.DOCK, Vector2i(63, 9), 2)
	_line = _game.transport.add_line(from, to)
	for i: int in 5:
		_game.transport.add_truck(_line)
	_run(30.0)
	_game.roadblocks.start()
	_run(500.0)
	check(_game.roadblocks.ended >= 2, "ils finissent par venir, ou par renoncer (%d)" % _game.roadblocks.ended)
	var before: int = _game.roadblocks.ended
	for i: int in 6000:
		_line.to.stock_out[&"metal"] = _line.to.type.capacity
		_game.transport.step(i, TICK)
		_game.roadblocks.step(i, TICK)
	check(_game.roadblocks.ended >= before + 2, "route engorgée (%d)" % _game.roadblocks.ended)


func test_paying_opens_the_road_and_costs_more_each_time() -> void:
	_start()
	_game.mistrust.value = 40.0
	_game.roadblocks.start()
	check(not _game.roadblocks.pay(), "rien à payer")
	_wait_block()
	var price: int = _game.roadblocks.get_price()
	var credits: int = _game.factory.credits
	check(_game.roadblocks.pay(), "payé")
	check_equal(credits - _game.factory.credits, price, "au prix annoncé")
	check(not _game.roadblocks.is_blocked() and _game.transport.blocked_cell == TransportSystem.NO_CELL, "route libre")
	check(_game.mistrust.value < 40.0, "la milice se calme un peu")
	_game.mistrust.value = 40.0
	check(_game.roadblocks.get_price() > price, "plus cher la fois suivante")
	_wait_block()
	_game.factory.credits = 10
	check(not _game.roadblocks.pay() and _game.roadblocks.is_blocked(), "sans argent, il reste")


func test_forcing_is_immediate_and_leaves_a_scar() -> void:
	_start()
	_game.roadblocks.start()
	_wait_block()
	var mistrust: float = _game.mistrust.value
	var scar: float = _game.mistrust.scar
	check(_game.roadblocks.force(), "forcé")
	check(not _game.roadblocks.is_blocked(), "route libre")
	check(_game.mistrust.value > mistrust + 3.0 and _game.mistrust.scar > scar, "la trace reste")
	check(not _game.roadblocks.force(), "plus rien à forcer")


func test_armed_pylons_keep_their_part_of_the_road() -> void:
	_start()
	var pylon: Building = _game.factory.place(MilitiaSystem.PYLON, Vector2i(36, 5), 0)
	check(pylon != null, "pylône posé")
	check(not _game.militia.is_guarded(Vector2i(36, 6)), "débranché, il ne garde rien")
	for cell: Vector2i in [Vector2i(15, 2), Vector2i(21, 3), Vector2i(27, 3), Vector2i(33, 3)]:
		check(_game.factory.place(&"relay", cell, 0) != null, "relais en %s" % cell)
	for cell: Vector2i in [Vector2i(12, 2), Vector2i(12, 0)]:
		_game.factory.place(&"generator", cell, 0)
	_game.network.step(0, TICK)
	check(_game.militia.is_guarded(Vector2i(36, 6)), "relié, il garde la route")
	check(not _game.militia.is_guarded(Vector2i(45, 10)), "mais pas plus loin")
	for cell: Vector2i in _game.roadblocks._find_cells(true):
		check(cell.distance_to(pylon.cell) > _game.militia.pylon_range, "pas de barrage en %s" % cell)
	# Toute la route gardée : personne ne vient, et l'objectif avance quand même.
	_game.militia.pylon_range = 100.0
	_game.roadblocks.start()
	_run(60.0)
	check_equal([_game.roadblocks.phase, _game.roadblocks.ended], [RoadblockSystem.OPEN, 1], "aucun barrage")


func test_closing_the_line_ends_the_block() -> void:
	_start()
	_game.roadblocks.start()
	_wait_block()
	_game.transport.remove_line(_line)
	_game.roadblocks.step(0, TICK)
	check(not _game.roadblocks.is_blocked(), "plus rien à barrer")
	for i: int in 3000:
		_game.roadblocks.step(i, TICK)
	check_equal(_game.roadblocks.ended, 1, "sans ligne, personne ne revient")


func test_a_wave_closes_the_road_until_it_ends() -> void:
	_start()
	_run(20.0)
	_game.offensive.phase = OffensiveSystem.WAVE
	_wait_block()
	check_equal(_game.roadblocks.phase, RoadblockSystem.WAVE, "fermée par la vague")
	_run(200.0)
	check(_game.roadblocks.is_blocked() and not _game.roadblocks.pay(), "ni départ ni négociation")
	_game.offensive.phase = OffensiveSystem.WARNING
	_run(TICK)
	check(not _game.roadblocks.is_blocked(), "rouverte avec la fin de la vague")
	_game.offensive.phase = OffensiveSystem.WAVE
	_wait_block()
	check(_game.roadblocks.force(), "forcée")
	_run(30.0)
	check(not _game.roadblocks.is_blocked(), "elle reste ouverte jusqu'à la fin de la vague")
	check_equal([_game.roadblocks.waves, _game.roadblocks.ended], [2, 0], "une vague n'est pas un barrage")


func test_drivers_strike_with_the_others() -> void:
	_start(UNION)
	_run(30.0)
	_game.factory.is_on_strike = true
	_run(60.0)
	var before: int = _game.transport.hauled
	var places: Array = _line.trucks.map(func(truck: Truck) -> float: return truck.position)
	check(_line.trucks.all(func(truck: Truck) -> bool: return truck.is_docked()), "ils finissent leur trajet")
	_run(60.0)
	check_equal(_line.trucks.map(func(truck: Truck) -> float: return truck.position), places, "puis restent à quai")
	check_equal(_game.transport.hauled, before, "rien ne passe")
	_game.factory.is_on_strike = false
	_run(60.0)
	check(_game.transport.hauled > before, "la grève finie, ils repartent")


# Un camion de l'IA roule pendant la grève, sauf derrière un conducteur garé à quai.
func test_the_mind_drives_through_a_strike() -> void:
	_start(UNION)
	_game.transport.add_truck(_line)
	_run(60.0)
	var credits: int = _game.factory.credits
	var mistrust: float = _game.mistrust.value
	check(_game.transport.replace_driver(_line), "un volant repris")
	check_equal(credits - _game.factory.credits, _game.transport.self_driving_cost, "au prix annoncé")
	check(_game.mistrust.value > mistrust, "cela se remarque")
	check_equal([_game.factory.drivers, _game.factory.robot_drivers], [1, 1], "un salaire de moins")
	_game.factory.is_on_strike = true
	_run(120.0)
	var before: int = _game.transport.hauled
	_run(60.0)
	check_equal(_game.transport.hauled, before, "le camion garé bloque l'autre")
	check(_game.transport.replace_driver(_line) and not _game.transport.replace_driver(_line), "puis plus aucun humain")
	_run(60.0)
	check(_game.transport.hauled > before, "la ligne ignore la grève")
	var copy: Game = Game.new(_config, 9, true, _saved())
	check_equal([copy.factory.drivers, copy.factory.robot_drivers], [0, 2], "gardé dans la sauvegarde")
	mistrust = _game.mistrust.value
	check(_game.transport.rehire_driver(_line), "un volant rendu")
	check(_game.mistrust.value < mistrust and _game.factory.drivers == 1, "cela calme")
	_game.factory.credits = 0
	check(not _game.transport.replace_driver(_line), "sans argent, rien")


func test_trucks_from_before_have_drivers() -> void:
	_start()
	_game.transport.replace_driver(_line)
	var values: Dictionary = _saved()
	values["transport"]["lines"][0]["trucks"][0].erase("is_self_driven")
	_use(Game.new(_config, 9, true, values))
	check_equal([_game.factory.drivers, _game.factory.robot_drivers], [1, 0], "un humain au volant")


func _saved() -> Dictionary:
	return JSON.parse_string(JSON.stringify(_game.save_state()))


func test_the_block_is_saved() -> void:
	_start()
	_game.roadblocks.start()
	_wait_block()
	_run(10.0)
	check(SaveFile.write(_game.save_state(), PATH), "écriture")
	var before: Dictionary = _game.roadblocks.save_state()
	var errors: Array[String] = []
	var values: Dictionary = SaveFile.read(PATH, Game.SAVE_SCHEMA, errors)
	check_equal(errors, [] as Array[String], "lecture")
	_use(Game.new(_config, 9, true, values))
	check_equal(str(_game.roadblocks.save_state()), str(before), "même barrage")
	check_equal(_game.transport.blocked_cell, _game.roadblocks.cell, "la route est fermée")
	# D'une carte à l'autre, celui en place s'en va.
	_use(Game.new(_config, 9, true, _game.save_for_next_chapter()))
	check(not _game.roadblocks.is_blocked() and _game.roadblocks.is_active, "chapitre suivant")
	SaveFile.remove(PATH)


# La version 23 a glissé un objectif au milieu du chapitre 5 : celui en cours ne change pas.
func test_a_save_from_before_keeps_its_objective() -> void:
	_start()
	var expected: Dictionary[int, StringName] = {0: &"city_window", 4: &"hospital_walls", 5: &"city_street", 13: &"city_modules"}
	for old_index: int in expected:
		var values: Dictionary = JSON.parse_string(JSON.stringify(_game.save_state(), "", false, true))
		values["version"] = 22.0
		forget_glass_village(values)
		values["story"]["objective"] = float(old_index)
		values.erase("roadblocks")
		var file: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
		file.store_string(JSON.stringify(values, "", false, true))
		file.close()
		var errors: Array[String] = []
		var game: Game = Game.new(_config, 1, true, SaveFile.read(PATH, Game.SAVE_SCHEMA, errors))
		check_equal(errors + game.errors, [] as Array[String], "reprise")
		check_equal(game.story.get_objective().id, expected[old_index], "ancien rang %d" % old_index)
	SaveFile.remove(PATH)
