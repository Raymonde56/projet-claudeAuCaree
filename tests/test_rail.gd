extends TestCase
## Trains : gares le long de la voie, remise en état, navette, voie unique partagée.

const MINE: Vector2i = Vector2i(70, 15)
const FACTORY_WEST: Vector2i = Vector2i(4, 15)
const FACTORY_EAST: Vector2i = Vector2i(19, 15)
const CITY: Vector2i = Vector2i(130, 15)
const PLATE: StringName = &"plate"
const TICK: float = 0.1

var _game: Game
var _factory: FactorySystem
var _transport: TransportSystem


func _start() -> void:
	var errors: Array[String] = []
	_game = Game.new(SimulationConfig.load_from_file(), 3, false, {}, FreeMap.find(&"region", errors))
	check_equal(errors + _game.errors, [] as Array[String], "ouverture")
	_factory = _game.factory
	_factory.credits = 20000
	_transport = _game.transport


func _place(cell: Vector2i) -> Building:
	var station: Building = _factory.place(TransportSystem.STATION, cell, 0)
	check(station != null, "gare en %s : %s" % [cell, _factory.check_placement(TransportSystem.STATION, cell)])
	return station


# La simulation des lignes seule, avec des gares servies par le noyau.
func _run(seconds: float) -> void:
	for i: int in roundi(seconds / TICK):
		for station: Building in _factory.buildings.values():
			station.network_speed = 1.0
		_transport.step(i, TICK)


func test_a_station_stands_along_the_track() -> void:
	_start()
	check_equal(_factory.check_placement(TransportSystem.STATION, Vector2i(5, 5)), FactorySystem.NO_RAIL, "loin de la voie")
	check_equal(_factory.check_placement(&"relay", Vector2i(5, 16)), FactorySystem.ON_RAIL, "rien sur la voie")
	check_equal(_place(FACTORY_WEST).get_direction(), Vector2i.DOWN, "tournée vers la voie")
	check_equal(_factory.check_placement(TransportSystem.STATION, FACTORY_WEST + Vector2i(5, 0)), FactorySystem.STATION_NEAR, "deux trains se toucheraient")
	_place(FACTORY_EAST)


func test_stations_only_exist_where_there_are_rails() -> void:
	var game: Game = Game.new(SimulationConfig.load_from_file(), 3)
	check(not game.factory.catalog.types.has(TransportSystem.STATION), "pas de gare dans l'histoire")


func test_the_first_line_restores_the_track_once() -> void:
	_start()
	var mine: Building = _place(MINE)
	var west: Building = _place(FACTORY_WEST)
	var dock: Building = _factory.place(TransportSystem.DOCK, Vector2i(23, 4), 0)
	check_equal(_transport.check_line(mine, dock), TransportSystem.MIXED, "une gare et un quai")
	var before: int = _factory.credits
	var line: TransportLine = _transport.add_line(mine, west)
	check_equal(before - _factory.credits, _transport.train_spec.cost + _transport.rail_repair_cost, "train et voie")
	check(_transport.is_rail_restored, "voie en état")
	check(_transport.add_truck(line) == null, "un seul train par ligne")
	before = _factory.credits
	_transport.add_line(_place(FACTORY_EAST), _place(CITY))
	check_equal(before - 300 - _factory.credits, _transport.train_spec.cost, "la voie ne se paie qu'une fois")
	before = _factory.credits
	_transport.remove_line(line)
	check_equal(_factory.credits - before, _transport.train_spec.cost, "train remboursé, pas la voie")
	check(_transport.is_rail_restored, "la voie reste")


func test_a_train_hauls_a_full_load() -> void:
	_start()
	var mine: Building = _place(MINE)
	var west: Building = _place(FACTORY_WEST)
	var line: TransportLine = _transport.add_line(mine, west)
	mine.stock_in[PLATE] = 130
	_run(40.0)
	check_equal(_transport.hauled, line.spec.capacity, "un train plein")
	check_equal(west.stock_out.get(PLATE, 0), line.spec.capacity, "déchargé à l'usine")
	check_equal(mine.stock_in[PLATE], 10, "le reste attend")


# Les deux trajets se recouvrent entre l'usine et les mines : jamais deux trains en route à la fois.
func test_two_trains_never_meet_on_the_single_track() -> void:
	_start()
	var lines: Array[TransportLine] = [_transport.add_line(_place(MINE), _place(FACTORY_WEST)), _transport.add_line(_place(FACTORY_EAST), _place(CITY))]
	var trips: PackedInt32Array = [0, 0]
	var has_waited: bool = false
	for i: int in 3000:
		for line: TransportLine in lines:
			line.from.stock_in[PLATE] = 120
			line.to.stock_out.clear()
		_run(TICK)
		var rolling: int = 0
		for k: int in lines.size():
			var is_rolling: bool = TransportSystem._is_rolling(lines[k], lines[k].trucks[0])
			rolling += 1 if is_rolling else 0
			trips[k] += 1 if is_rolling else 0
			has_waited = has_waited or _transport.is_waiting_for_track(lines[k])
		check(rolling < 2, "deux trains en route au pas %d" % i)
	check(trips[0] > 100 and trips[1] > 100, "chacun a roulé : %s" % trips)
	check(has_waited, "l'un a attendu l'autre")


func test_a_saved_train_comes_back() -> void:
	_start()
	var line: TransportLine = _transport.add_line(_place(MINE), _place(FACTORY_WEST))
	line.from.stock_in[PLATE] = 120
	_run(14.0)
	check(line.trucks[0].position > 5.0, "en route : %.1f" % line.trucks[0].position)
	var errors: Array[String] = []
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_transport.save_state()))
	var copy: TransportSystem = TransportSystem.new(_factory)
	copy.load_state(saved, errors)
	check_equal(errors, [] as Array[String], "reprise")
	check(copy.is_rail_restored, "voie en état")
	check(copy.lines[0].is_rail, "ligne de train")
	check_equal(copy.lines[0].trucks[0].count_cargo(), 120, "chargement")
	check(is_equal_approx(copy.lines[0].trucks[0].position, line.trucks[0].position), "position")
	saved.erase("rail_restored")
	copy = TransportSystem.new(_factory)
	copy.load_state({"next_line": 1, "next_truck": 1, "lines": []}, errors)
	check(not copy.is_rail_restored, "ancienne partie : voie à l'abandon")


# À l'écran : le train tient sur sa voie, wagon par wagon, et celui qui passe ne touche pas celui qui est en gare.
func test_a_passing_train_clears_a_parked_one() -> void:
	_start()
	var passing: TransportLine = _transport.add_line(_place(MINE), _place(FACTORY_WEST))
	var parked: TransportLine = _transport.add_line(_place(FACTORY_EAST), _place(CITY))
	var route: TrainRoute = TrainRoute.new(passing)
	var other: TrainRoute = TrainRoute.new(parked)
	var parked_places: PackedVector2Array = []
	for offset: float in TrainModel.PLACES:
		parked_places.append(other.get_point(offset))
		check(absf(other.get_point(offset).y - 16.0) < 0.01, "en gare, sur l'évitement")
	for step: int in 400:
		var reach: float = route.length * step / 400.0
		for offset: float in TrainModel.PLACES:
			var place: Vector2 = route.get_point(reach + offset)
			check(place.y > 15.99 and place.y < 17.01, "hors de la voie : %s" % place)
			for spot: Vector2 in parked_places:
				var gap: Vector2 = (place - spot).abs()
				check(gap.x > 1.8 or gap.y > 0.72, "deux trains se touchent : %s et %s" % [place, spot])


func test_the_model_of_the_region_shows_the_same_trip() -> void:
	_start()
	var plan: RegionPlan = RegionPlan.new(_factory.zone)
	var lines: Array[TransportLine] = [_transport.add_line(_place(MINE), _place(FACTORY_WEST)), _transport.add_line(_place(FACTORY_EAST), _place(CITY))]
	for line: TransportLine in lines:
		var route: PackedVector2Array = plan.find_rail_route(line)
		var ends: Array[int] = [plan.find_site_place(line.from.cell), plan.find_site_place(line.to.cell)]
		for end: int in 2:
			var frame: Rect2 = plan.get_frame(ends[end])
			check(frame.grow(8.0).has_point(route[-end]), "bout du trajet près du lieu : %s" % route[-end])
		for i: int in route.size() - 1:
			check(route[i].distance_to(route[i + 1]) < 3.0, "saut dans le trajet en %s" % route[i])
	check(plan.has_branch(1) and not plan.has_branch(0), "embranchement des mines")


func test_a_train_has_a_driver_but_no_saboteur() -> void:
	_start()
	var mine: Building = _place(MINE)
	mine.stock_in[PLATE] = _transport.train_spec.capacity
	var line: TransportLine = _transport.add_line(mine, _place(FACTORY_WEST))
	_transport.break_truck(line.trucks[0])
	check_equal(_transport.breakdowns, 0, "on ne sabote pas un train")
	_factory.is_on_strike = true
	_run(20.0)
	check_equal(line.trucks[0].count_cargo(), 0, "en grève, le train reste en gare")
	check(_transport.replace_driver(line), "l'IA prend les commandes")
	_run(1.0)
	check_equal(line.trucks[0].count_cargo(), _transport.train_spec.capacity, "et charge malgré la grève")
	_transport.remove_line(line)
	check_equal(_factory.robot_drivers, 0, "plus personne aux commandes")
