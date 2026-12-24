extends TestCase
## Ligne de camion de la carte d'essai (Issue 105) : terrain, quais, trajet, chargement et débit.

const TICK: float = 0.1
const EAST: int = 0
const WEST: int = 2
const NORTH: int = 3
## De quoi tenir quatre extracteurs et trois fonderies avant le premier générateur.
const SPARE_ENERGY: int = 10
const FACTORY_BAY: Vector2i = Vector2i(23, 4)
const QUARRY_BAY: Vector2i = Vector2i(45, 20)
## Longueur entre les deux essieux du plus grand camion.
const WHEELBASE: float = 1.0
## Plus grand écart de vitesse d'un tick au suivant, en cellules par seconde.
const MAX_JOLT: float = 0.45

var _config: SimulationConfig = SimulationConfig.load_from_file()


func _start() -> Game:
	var errors: Array[String] = []
	var map: FreeMap = FreeMap.load_trial(errors)
	check_equal(errors, [] as Array[String], "carte d'essai")
	var game: Game = Game.new(_config, 3, false, {}, map)
	check_equal(game.errors, [] as Array[String], "partie d'essai")
	game.factory.credits = 5000
	return game


func _run(game: Game, seconds: float) -> void:
	for i: int in roundi(seconds / TICK):
		game.simulation.advance(TICK)


func _open_line(game: Game) -> void:
	var quarry: Building = game.factory.place(&"dock", QUARRY_BAY, EAST)
	var factory: Building = game.factory.place(&"dock", FACTORY_BAY, EAST)
	check_equal(game.transport.open_line(quarry, factory), TransportSystem.VALID, "ligne ouverte")


func test_other_maps_have_no_trucks() -> void:
	var errors: Array[String] = []
	var free: Game = Game.new(_config, 3, false, {}, FreeMap.load_all(errors)[0])
	var story: Game = Game.new(_config, 3)
	for game: Game in [free, story]:
		check(game.transport == null and game.factory.zone.roads == null, "aucun camion ailleurs")
		check(not game.factory.catalog.types.has(&"dock"), "aucun quai ailleurs")


func test_ground_rules() -> void:
	var factory: FactorySystem = _start().factory
	check_equal(factory.check_placement(&"conveyor", Vector2i(5, 5)), FactorySystem.VALID, "tapis dans l'usine")
	check_equal(factory.check_placement(&"conveyor", Vector2i(35, 20)), RoadMap.OFF_SLAB, "tapis en pleine nature")
	check_equal(factory.check_placement(&"relay", Vector2i(35, 20)), FactorySystem.VALID, "relais en pleine nature")
	check_equal(factory.check_placement(&"relay", Vector2i(36, 7)), RoadMap.ON_ROAD, "relais sur la route")
	check_equal(factory.check_placement(&"dock", Vector2i(5, 5)), RoadMap.NEEDS_BAY, "quai loin de la route")
	check_equal(factory.check_placement(&"dock", FACTORY_BAY), FactorySystem.VALID, "quai à sa place")
	var dock: Building = factory.place(&"dock", FACTORY_BAY, NORTH)
	check_equal(dock.rotation_steps, WEST, "arrière contre la route")
	factory.rotate_building(dock.id, NORTH)
	check_equal(dock.rotation_steps, WEST, "un quai ne se tourne pas")


func test_quarry_is_wired_from_the_start() -> void:
	var game: Game = _start()
	game.simulation.advance(TICK)
	for building: Building in game.factory.buildings.values():
		if building.type.id in [&"mast", &"relay"]:
			check(game.network.is_online(building), "%s relié au noyau" % building.cell)
	check(game.network.energy_produced - game.network.energy_used >= SPARE_ENERGY, "énergie pour démarrer")


func test_cables_let_trucks_through() -> void:
	var game: Game = _start()
	var routes: CableRoutes = CableRoutes.new(game.factory)
	var crossings: int = 0
	for link: NetworkLink in game.network.links.values():
		var path: CablePath = routes.get_path(link)
		for i: int in 101:
			var point: Vector3 = path.get_point(i / 100.0)
			for lane: PackedVector2Array in game.transport.roads.lanes:
				for k: int in lane.size() - 1:
					var place: Vector2 = Vector2(point.x, point.z)
					if Geometry2D.get_closest_point_to_segment(place, lane[k], lane[k + 1]).distance_to(place) < RoadMap.HALF_WIDTH:
						crossings += 1
						check(point.y > CableRoutes.TRUCK_TOP, "câble à %.2f m au-dessus de la route en %s" % [point.y, place])
	check(crossings > 0, "des câbles passent au-dessus de la route")


func test_line_needs_two_places() -> void:
	var game: Game = _start()
	var first: Building = game.factory.place(&"dock", QUARRY_BAY, 0)
	var second: Building = game.factory.place(&"dock", QUARRY_BAY + Vector2i(0, 4), 0)
	check_equal(game.transport.open_line(first, second), TransportSystem.SAME_SLAB, "deux quais du même site")
	check_equal(game.transport.open_line(first, null), TransportSystem.NOT_A_DOCK, "aucun quai visé")
	check(not game.transport.buy_truck(), "pas de camion sans ligne")


func test_belts_fill_and_empty_docks() -> void:
	var game: Game = _start()
	_open_line(game)
	var quarry: Building = game.transport.source
	var belt: Building = game.factory.place(&"conveyor", QUARRY_BAY + Vector2i.RIGHT, WEST)
	game.factory.update_layout()
	check_equal(belt.exits.get(Building.FRONT), quarry, "le tapis remplit le quai")
	for i: int in 200:
		if belt.segment.has_room():
			belt.segment.push_back(&"metal", 0)
		game.simulation.advance(TICK)
	check(game.factory.count_items(quarry) > 10, "le quai se remplit")
	var target: Building = game.transport.target
	var out: Building = game.factory.place(&"conveyor", FACTORY_BAY + Vector2i.LEFT, WEST)
	game.factory.update_layout()
	check_equal(target.exits.get(Building.FRONT), out, "le quai alimente le tapis")
	target.stock_out[&"metal"] = 5
	_run(game, 1.0)
	check(target.stock_out[&"metal"] < 5, "le quai se vide")


func test_truck_makes_round_trips() -> void:
	var game: Game = _start()
	_open_line(game)
	var transport: TransportSystem = game.transport
	check(transport.buy_truck(), "camion acheté")
	check(not transport.buy_truck(), "un seul camion")
	var stops: Array[StringName] = []
	transport.truck_changed.connect(func() -> void: stops.append(transport.truck.state))
	for i: int in 2000:
		transport.source.stock_in[&"metal"] = 64
		transport.target.stock_out.clear()
		var before: int = transport.truck.cargo.size()
		var was_moving: bool = transport.truck.is_moving()
		game.simulation.advance(TICK)
		check(not was_moving or transport.truck.cargo.size() == before, "rien ne bouge à bord en roulant")
	check_equal(stops.slice(0, 5), [Truck.LOADING, Truck.HAULING, Truck.UNLOADING, Truck.RETURNING, Truck.LOADING] as Array[StringName], "ordre des étapes")
	check(transport.trips >= 3, "voyages : %d" % transport.trips)
	check(transport.items_per_minute > 20.0 and transport.items_per_minute < 60.0, "débit : %.1f" % transport.items_per_minute)
	print("    débit mesuré : %.1f items/min, %d voyages en 200 s" % [transport.items_per_minute, transport.trips])


func test_truck_moves_smoothly_and_never_hits_a_dock() -> void:
	var game: Game = _start()
	_open_line(game)
	var transport: TransportSystem = game.transport
	transport.buy_truck()
	var last_speed: float = 0.0
	var worst_jolt: float = 0.0
	var is_clear: bool = true
	for i: int in 1500:
		transport.source.stock_in[&"metal"] = 64
		transport.target.stock_out.clear()
		game.simulation.advance(TICK)
		var truck: Truck = transport.truck
		worst_jolt = maxf(worst_jolt, absf(truck.speed - last_speed))
		last_speed = truck.speed
		if truck.path == null:
			continue
		var front: Vector2 = truck.path.get_point(truck.distance + WHEELBASE / 2.0)
		var back: Vector2 = truck.path.get_point(truck.distance - WHEELBASE / 2.0)
		for bay: RoadMap.Bay in transport.roads.bays:
			var near: Vector2 = Geometry2D.get_closest_point_to_segment(Vector2(bay.dock), front, back)
			if near.distance_to(Vector2(bay.dock)) < 1.0:
				is_clear = false
	check(worst_jolt <= MAX_JOLT, "aucun à-coup : %.2f" % worst_jolt)
	check(is_clear, "le camion reste sur sa voie")


func test_truck_leaves_with_a_partial_load() -> void:
	var game: Game = _start()
	_open_line(game)
	game.transport.source.stock_in[&"plate"] = 5
	game.transport.buy_truck()
	_run(game, 90.0)
	check_equal(game.transport.delivered, 5, "départ après l'attente, chargé en partie")


func test_removing_a_dock_parks_the_truck_with_its_load() -> void:
	var game: Game = _start()
	_open_line(game)
	var transport: TransportSystem = game.transport
	transport.source.stock_in[&"metal"] = 64
	transport.buy_truck()
	while transport.truck.state != Truck.HAULING:
		game.simulation.advance(TICK)
	game.factory.remove(transport.target.id)
	check(not transport.has_line(), "ligne fermée")
	_run(game, 40.0)
	check_equal(transport.truck.state, Truck.PARKED, "il attend")
	check_equal(transport.truck.cargo.size(), transport.settings.capacity, "cargaison gardée")
	var other: Building = game.factory.place(&"dock", FACTORY_BAY + Vector2i(0, 4), 0)
	transport.open_line(game.factory.get_building_at(QUARRY_BAY), other)
	_run(game, 60.0)
	check(transport.delivered >= transport.settings.capacity, "cargaison livrée au nouveau quai")


func test_sold_truck_is_paid_back() -> void:
	var game: Game = _start()
	_open_line(game)
	var transport: TransportSystem = game.transport
	var credits: int = game.factory.credits
	transport.buy_truck()
	check_equal(game.factory.credits, credits - transport.settings.truck_cost, "prix payé")
	_run(game, 5.0)
	transport.sell_truck()
	_run(game, 90.0)
	check(transport.truck == null, "il a quitté la carte")
	check_equal(game.factory.credits, credits, "prix rendu")
