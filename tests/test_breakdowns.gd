extends TestCase
## Camions en panne : qui est visé, ce que la panne bloque, la réparation et la sauvegarde.

const TICK: float = 0.1
const CITY: int = 5
const QUARRY_CELL: Vector2i = Vector2i(50, 5)
const FACTORY_CELL: Vector2i = Vector2i(23, 5)
## Milieu de la route : loin des deux quais.
const BLOCK_RANK: int = 14
const WALK_SECONDS: float = 120.0

var _config: SimulationConfig = SimulationConfig.load_from_file()
var _game: Game
var _line: TransportLine


func _start(trucks: int = 1) -> void:
	var values: Dictionary = Game.new(_config, 3).save_for_next_chapter()
	values["chapter"] = CITY
	_game = Game.new(_config, 5, true, values)
	check_equal(_game.errors, [] as Array[String], "ouverture")
	_game.factory.locked.clear()
	_game.factory.credits = 20000
	var from: Building = _game.factory.place(TransportSystem.DOCK, QUARRY_CELL, 2)
	var to: Building = _game.factory.place(TransportSystem.DOCK, FACTORY_CELL, 0)
	_line = _game.transport.add_line(from, to)
	for i: int in trucks - 1:
		_game.transport.add_truck(_line)
	_game.mistrust.value = 0.0


# La route et les saboteurs seulement. La méfiance reste sous le seuil des arrivées : le test envoie lui-même ses saboteurs.
func _run(seconds: float) -> void:
	for i: int in roundi(seconds / TICK):
		for dock: Building in [_line.from, _line.to]:
			dock.network_speed = 1.0
		_line.from.stock_in[&"metal"] = 20
		_line.to.stock_out.clear()
		_game.transport.step(i, TICK)
		_game.sabotage.step(i, TICK)


# Barrage posé à la main au milieu de la route, puis le temps que le premier camion s'y arrête assez longtemps.
func _stop_first_truck() -> Truck:
	_game.transport.blocked_cell = _line.road[BLOCK_RANK]
	_run(40.0)
	return _line.trucks[0]


func _break_first_truck() -> Truck:
	var truck: Truck = _stop_first_truck()
	check(_game.sabotage.send_saboteur(false, true) != null, "un saboteur entre")
	for i: int in roundi(WALK_SECONDS):
		if truck.is_broken:
			return truck
		_run(1.0)
	check(false, "camion jamais saboté")
	return truck


func test_a_moving_truck_is_left_alone() -> void:
	_start()
	_run(8.0)
	check_equal(_line.trucks[0].state, Truck.LOADED, "en route")
	var saboteur: Saboteur = _game.sabotage.send_saboteur(false, true)
	check(saboteur == null or saboteur.truck == null, "personne ne vise un camion qui roule")


func test_a_truck_near_a_dock_is_left_alone() -> void:
	_start()
	_game.transport.blocked_cell = _line.road[3]
	_run(40.0)
	check(_line.trucks[0].still_seconds > 20.0 or _line.trucks[0].is_docked(), "arrêté")
	var saboteur: Saboteur = _game.sabotage.send_saboteur(false, true)
	check(saboteur == null or saboteur.truck == null, "trop près du quai")


func test_a_stopped_truck_breaks_and_blocks_the_line() -> void:
	_start(2)
	var truck: Truck = _break_first_truck()
	var cargo: int = truck.count_cargo()
	check(cargo > 0, "chargé")
	_game.transport.blocked_cell = TransportSystem.NO_CELL
	var place: float = truck.position
	_run(60.0)
	check_equal([truck.position, truck.count_cargo()], [place, cargo], "il garde sa place et son chargement")
	check(_line.trucks[1].position < place and _line.trucks[1].still_seconds > 10.0, "le suivant attend derrière")
	check_equal(_game.transport.breakdowns, 1, "une panne")
	check(_game.sabotage.saboteurs.is_empty(), "le saboteur est reparti")


func test_repair_costs_like_a_machine() -> void:
	_start()
	var truck: Truck = _break_first_truck()
	_game.transport.blocked_cell = TransportSystem.NO_CELL
	var cost: int = _game.transport.get_repair_cost()
	check_equal(cost, ceili(_game.transport.truck_cost * _game.factory.catalog.repair_share), "même part que les machines")
	check_equal(_game.transport.get_refund(_line), _game.transport.truck_cost - cost, "la panne se paie aussi en fermant la ligne")
	_game.factory.credits = cost - 1
	check(not _game.transport.repair_truck(truck), "pas assez de crédits")
	_game.factory.credits = cost
	check(_game.transport.repair_truck(truck), "réparé")
	check_equal(_game.factory.credits, 0, "payé")
	check(not _game.transport.repair_truck(truck), "rien à réparer")
	var place: float = truck.position
	_run(5.0)
	check(truck.position > place, "il repart")


func test_the_saboteur_gives_up_when_the_road_opens() -> void:
	_start()
	var truck: Truck = _stop_first_truck()
	var saboteur: Saboteur = _game.sabotage.send_saboteur(false, true)
	check(saboteur != null and saboteur.truck == truck, "il vise le camion")
	_game.transport.blocked_cell = TransportSystem.NO_CELL
	_run(1.0)
	check(saboteur.truck == null, "il change d'avis")
	_run(WALK_SECONDS)
	check(not truck.is_broken, "le camion roule")


func test_closing_the_line_sends_the_saboteur_away() -> void:
	_start()
	_stop_first_truck()
	var saboteur: Saboteur = _game.sabotage.send_saboteur(false, true)
	_game.transport.remove_line(_line)
	var saved: Dictionary = _game.sabotage.save_state()
	check(saboteur.truck == null, "plus de cible")
	check(not saved.is_empty(), "sauvegarde possible")


func test_breakdowns_are_saved() -> void:
	_start()
	_stop_first_truck()
	_game.sabotage.send_saboteur(false, true)
	_run(5.0)
	var copy: Game = _copy()
	check_equal(copy.sabotage.saboteurs[0].truck, copy.transport.lines[0].trucks[0], "même cible")
	check_equal(copy.transport.lines[0].trucks[0].still_seconds, _line.trucks[0].still_seconds, "même attente")
	_game.transport.break_truck(_line.trucks[0])
	copy = _copy()
	check(copy.transport.lines[0].trucks[0].is_broken, "toujours en panne")
	check_equal(copy.transport.breakdowns, 1, "compteur")


func _copy() -> Game:
	var values: Dictionary = JSON.parse_string(JSON.stringify(_game.save_state(), "", false, true))
	values["version"] = SaveFile.VERSION
	var game: Game = Game.new(_config, 1, true, values)
	check_equal(game.errors, [] as Array[String], "reprise")
	return game


# Une partie d'avant les pannes n'a aucun de ces champs.
func test_older_saves_open() -> void:
	_start()
	_stop_first_truck()
	_game.factory.place(&"relay", Vector2i(7, 2), 0)
	_game.factory.place(&"relay", Vector2i(6, 6), 0)
	_game.network.update_network()
	check(_game.sabotage.send_saboteur() != null, "un saboteur de câble")
	var values: Dictionary = JSON.parse_string(JSON.stringify(_game.save_state(), "", false, true))
	for entry: Dictionary in values["sabotage"]["saboteurs"]:
		entry.erase("truck")
	for entry: Dictionary in values["transport"]["lines"][0]["trucks"]:
		entry.erase("is_broken")
		entry.erase("still_seconds")
	values["transport"].erase("breakdowns")
	var game: Game = Game.new(_config, 1, true, values)
	check_equal(game.errors, [] as Array[String], "reprise")
	check(not game.transport.lines[0].trucks[0].is_broken, "camion en état")


# En jeu, la méfiance suffit : personne n'appelle le saboteur à la main.
func test_mistrust_brings_them_to_stopped_trucks() -> void:
	_start(3)
	_stop_first_truck()
	for i: int in 600:
		_game.mistrust.value = 45.0
		_run(1.0)
		if _game.transport.breakdowns > 0:
			return
	check(false, "aucune panne en dix minutes")
