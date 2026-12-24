extends TestCase

const TICK: float = 0.1
const CORE_CELL: Vector2i = Vector2i(10, 5)

var _factory: FactorySystem
var _network: NetworkSystem


func _init() -> void:
	var zone: Zone = Zone.new()
	zone.size = Vector2i(60, 20)
	zone.start_credits = 100000
	for y: int in 20:
		for x: int in 60:
			zone.deposits[Vector2i(x, y)] = true
	zone.buildings.append({"type": &"core", "cell": CORE_CELL, "rotation": 0})
	_factory = FactorySystem.new(FactoryCatalog.load_from_file(), zone)
	_network = NetworkSystem.new(_factory)


func _place(type_id: StringName, x: int, y: int = 5) -> Building:
	return _factory.place(type_id, Vector2i(x, y), 0)


func _run(ticks: int = 1) -> void:
	for i: int in ticks:
		_network.step(i + 1, TICK)
		_factory.step(i + 1, TICK)


func test_project_data_is_valid() -> void:
	check_equal(_network.errors, [] as Array[String], "network.json")
	for type: BuildingType in _factory.catalog.types.values():
		if type.kind == BuildingType.Kind.MACHINE or type.kind == BuildingType.Kind.NETWORK:
			check(_network.is_node(type.id), "%s absent de network.json" % type.id)


func test_machine_near_core_is_linked() -> void:
	var machine: Building = _place(&"extractor", 13)
	_run()
	check_equal(_network.links.size(), 1, "câble automatique")
	check_equal(machine.state, Building.RUNNING, "machine reliée")
	check_equal(_network.links.values()[0].state, NetworkLink.ACTIVE, "câble actif")


func test_machine_out_of_range_does_not_work() -> void:
	var machine: Building = _place(&"extractor", 20)
	_run(100)
	check_equal(machine.state, Building.UNLINKED, "machine non reliée")
	check(machine.stock_out.is_empty(), "elle ne produit rien")


func test_relay_extends_the_network_and_adopts_machines() -> void:
	var machine: Building = _place(&"extractor", 20)
	_place(&"relay", 15)
	_run()
	check(_network.is_online(machine), "le relais relie la machine déjà posée")
	check_equal(machine.state, Building.RUNNING, "elle démarre")


# Deux relais posés dans la même image : le second ne doit pas se brancher sur la maison voisine.
func test_relay_prefers_a_relay_to_a_nearer_house() -> void:
	_place(&"house", 17, 4)
	_place(&"relay", 14)
	var far: Building = _place(&"relay", 18)
	_run()
	check(_network.is_online(far), "relais branché sur le réseau")


func test_machines_cannot_link_together() -> void:
	var first: Building = _place(&"extractor", 30)
	var second: Building = _place(&"extractor", 31)
	check_equal(_network.links.size(), 0, "aucun câble automatique")
	check_equal(_network.check_link(first, second), NetworkSystem.NO_RELAY, "refus")


func test_a_cut_stops_until_the_repair() -> void:
	_place(&"relay", 15)
	var machine: Building = _place(&"extractor", 20)
	_run()
	var trunk: NetworkLink = _network.find_link(_factory.get_building_at(CORE_CELL), _factory.get_building_at(Vector2i(15, 5)))
	_network.cut_link(trunk.id)
	_run()
	check_equal(trunk.state, NetworkLink.CUT, "câble coupé")
	check_equal(_network.get_links(machine)[0].state, NetworkLink.ISOLATED, "câble en aval isolé")
	check_equal(machine.network_speed, 0.0, "machine à l'arrêt")
	_network.set_core_enabled(false)
	_run()
	check_equal(machine.network_speed, 0.0, "un noyau arrêté ne la relance pas")
	_network.set_core_enabled(true)
	var credits: int = _factory.credits
	check(_network.repair_link(trunk.id), "réparation")
	check_equal(_factory.credits, credits - _network.repair_cost, "réparation payée")
	check(not _network.repair_link(trunk.id), "déjà réparé")
	_run()
	check_equal(machine.state, Building.RUNNING, "retour à la pleine vitesse")


# Tout est coupé et la caisse est vide : la ferraille du noyau finit par payer la réparation.
func test_a_ruined_player_can_still_repair() -> void:
	_place(&"extractor", 14)
	_run()
	var link: NetworkLink = _network.links.values()[0]
	_network.cut_link(link.id)
	_factory.credits = 0
	check(not _network.repair_link(link.id), "pas encore les moyens")
	_run(roundi(60.0 / TICK))
	check(_network.repair_link(link.id), "réparé en moins d'une minute")


func test_second_path_survives_a_cut() -> void:
	var north: Building = _place(&"relay", 14, 3)
	var south: Building = _place(&"relay", 14, 7)
	var machine: Building = _place(&"extractor", 19)
	for relay: Building in [north, south]:
		if _network.find_link(relay, machine) == null:
			check(_network.add_link(relay, machine) != null, "deuxième câble")
	_run()
	_network.cut_link(_network.get_links(machine)[0].id)
	_run()
	check_equal(machine.state, Building.RUNNING, "l'autre chemin suffit")


func test_overload_slows_everything() -> void:
	var machines: Array[Building] = []
	# Le noyau produit 10 : quatre fonderies à 2, puis un relais à 1 et deux fonderies de plus.
	for y: int in [2, 4, 6, 8]:
		machines.append(_place(&"smelter", 12, y))
	_run()
	check_equal(_network.get_energy_ratio(), 1.0, "assez d'énergie")
	_place(&"relay", 8)
	for y: int in [3, 7]:
		machines.append(_place(&"smelter", 7, y))
	_run()
	check_equal([_network.energy_produced, _network.energy_used], [10, 13], "énergie")
	check(is_equal_approx(machines[0].network_speed, 10.0 / 13.0), "tout le réseau ralentit")
	check_equal(_network.links.values()[0].state, NetworkLink.SLOWED, "câbles ralentis")
	_place(&"generator", 9, 8)
	_run()
	check_equal(machines[0].network_speed, 1.0, "le générateur rétablit la vitesse")


func test_robots_use_more_energy() -> void:
	var machine: Building = _place(&"extractor", 12)
	_run()
	var before: int = _network.energy_used
	_factory.set_operator(machine.id, Building.ROBOT)
	_run()
	check_equal(_network.energy_used, before + 1, "énergie du robot")


func test_link_limits() -> void:
	var far: Building = _place(&"relay", 40)
	var core: Building = _factory.get_building_at(CORE_CELL)
	check_equal(_network.check_link(core, far), NetworkSystem.TOO_FAR, "trop loin")
	check_equal(_network.check_link(core, core), NetworkSystem.NOT_A_NODE, "soi-même")
	for i: int in 8:
		_place(&"extractor", 8 + i % 4, 3 if i < 4 else 7)
	check_equal(_network.get_links(core).size(), 8, "noyau plein")
	var extra: Building = _place(&"extractor", 12, 5)
	check_equal(_network.check_link(core, extra), NetworkSystem.FULL, "plus de place")


func test_removed_buildings_leave_no_cable() -> void:
	var relay: Building = _place(&"relay", 15)
	var machine: Building = _place(&"extractor", 20)
	_run()
	_factory.remove(relay.id)
	_run()
	check_equal(_network.links.size(), 0, "câbles retirés")
	check_equal(machine.state, Building.UNLINKED, "sans câble, la machine s'arrête")


## Compare l'état du réseau à un parcours recalculé de zéro, après des modifications au hasard.
func test_random_changes_stay_consistent() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 11
	for i: int in 400:
		var cell: Vector2i = Vector2i(random.randi_range(0, 30), random.randi_range(0, 12))
		var existing: Building = _factory.get_building_at(cell)
		if existing != null:
			_factory.remove(existing.id)
		else:
			_factory.place([&"relay", &"extractor", &"generator"][random.randi_range(0, 2)], cell, 0)
		if not _network.links.is_empty():
			var link: NetworkLink = _network.links.values()[random.randi_range(0, _network.links.size() - 1)]
			if random.randf() < 0.5:
				_network.cut_link(link.id)
			else:
				_network.repair_link(link.id)
		_run()
		var expected: Dictionary[int, bool] = _reach_core()
		for building: Building in _factory.buildings.values():
			check(_network.is_online(building) == expected.has(building.id), "étape %d, bâtiment %d" % [i, building.id])
			check(_network.get_links(building).size() <= 8, "trop de câbles")


func _reach_core() -> Dictionary[int, bool]:
	var reached: Dictionary[int, bool] = {_factory.get_building_at(CORE_CELL).id: true}
	var grew: bool = true
	while grew:
		grew = false
		for link: NetworkLink in _network.links.values():
			if link.state != NetworkLink.CUT and reached.has(link.from.id) != reached.has(link.to.id):
				reached[link.from.id] = true
				reached[link.to.id] = true
				grew = true
	return reached


func test_isolated_link_is_told_apart_from_overload() -> void:
	var states: Dictionary[int, StringName] = {}
	Events.network_link_changed.connect(func(id: int, state: StringName) -> void: states[id] = state)
	_place(&"relay", 15)
	var machine: Building = _place(&"extractor", 20)
	for y: int in [2, 4, 6, 8]:
		_place(&"smelter", 12, y)
	_place(&"smelter", 8, 4)
	_run()
	var link: NetworkLink = _network.get_links(machine)[0]
	check_equal(states[link.id], NetworkLink.SLOWED, "surcharge annoncée dès le premier tick")
	_network.cut_link(_network.find_link(_factory.get_building_at(CORE_CELL), _factory.get_building_at(Vector2i(15, 5))).id)
	_run()
	check_equal(states[link.id], NetworkLink.ISOLATED, "isolement annoncé pendant une surcharge")


func test_player_cannot_keep_a_free_zone() -> void:
	var relay: Building = _place(&"relay", 15)
	var machine: Building = _place(&"extractor", 20)
	_run()
	var trunk: NetworkLink = _network.find_link(_factory.get_building_at(CORE_CELL), relay)
	check(_network.discard_link(trunk.id), "câble retiré")
	_run()
	check_equal(machine.state, Building.UNLINKED, "zone débranchée par le joueur : à l'arrêt")


func test_cut_cable_cannot_be_replaced_for_free() -> void:
	var relay: Building = _place(&"relay", 15)
	_run()
	var link: NetworkLink = _network.get_links(relay)[0]
	var credits: int = _factory.credits
	_network.cut_link(link.id)
	_factory.credits = 0
	check(not _network.discard_link(link.id), "refusé sans crédits")
	_factory.credits = credits
	check(_network.discard_link(link.id), "retiré")
	check_equal(_factory.credits, credits - _network.repair_cost, "retrait payé")
	_network.add_link(_factory.get_building_at(CORE_CELL), relay)
	_network.cut_link(_network.get_links(relay)[0].id)
	credits = _factory.credits
	_factory.remove(relay.id)
	check_equal(_factory.credits, credits + relay.type.cost - _network.repair_cost, "démontage payé aussi")


func test_distance_to_core() -> void:
	var relay: Building = _place(&"relay", 15)
	var machine: Building = _place(&"extractor", 20)
	var alone: Building = _place(&"extractor", 40)
	_run()
	var distances: Array[int] = []
	for building: Building in [_factory.get_building_at(CORE_CELL), relay, machine, alone]:
		distances.append(_network.get_distance_to_core(building))
	check_equal(distances, [0, 1, 2, -1] as Array[int], "distances")


func test_broken_buildings_use_and_give_no_energy() -> void:
	var generator: Building = _place(&"generator", 12)
	var smelter: Building = _place(&"smelter", 13)
	_run()
	check_equal([_network.energy_produced, _network.energy_used], [18, 2], "avant")
	_factory.break_building(generator.id)
	_factory.break_building(smelter.id)
	_run()
	check_equal([_network.energy_produced, _network.energy_used], [10, 0], "après")
	check_equal(smelter.state, Building.BROKEN, "le réseau ne relance pas une épave")


func test_energy_of_each_building() -> void:
	var smelter: Building = _place(&"smelter", 13)
	var generator: Building = _place(&"generator", 12)
	check_equal([_network.get_energy(smelter), _network.get_energy(generator)], [-2, 8], "consommée et produite")
	_factory.set_operator(smelter.id, Building.ROBOT)
	check_equal(_network.get_energy(smelter), -3, "le robot compte")
	_factory.break_building(smelter.id)
	check_equal(_network.get_energy(smelter), 0, "une épave ne consomme rien")
	check_equal(_network.get_energy(_place(&"conveyor", 20)), 0, "un convoyeur non plus")


# Réseau en surcharge : les machines perdues ne laissent pas leur énergie aux autres.
func test_a_cut_never_speeds_up_the_rest() -> void:
	var near: Building = _place(&"smelter", 12, 4)
	var relay: Building = _place(&"relay", 15)
	var far: Array[Building] = []
	for y: int in [3, 4, 6, 7]:
		far.append(_place(&"smelter", 19, y))
	_run()
	var before: float = near.network_speed
	check(before < 1.0, "surcharge de départ")
	_network.cut_link(_network.find_link(_factory.get_building_at(CORE_CELL), relay).id)
	_run()
	check_equal(near.network_speed, before, "le reste ne va pas plus vite")
	check_equal(_network.severed_machines, 4, "machines coupées")
	check_equal([_network.get_energy_balance(), _network.energy_used], [Vector2i(11, 10), 2], "besoin et consommation")
	check_equal(far[0].network_speed, 0.0, "à l'arrêt")
	_network.discard_link(_network.find_link(_factory.get_building_at(CORE_CELL), relay).id)
	_run()
	check_equal(near.network_speed, 1.0, "renoncer à la zone libère son énergie")
	check_equal(_network.severed_machines, 0, "plus rien à réparer")


func test_a_stopped_core_reports_no_overload() -> void:
	for y: int in [2, 3, 4, 6, 7, 8]:
		_place(&"smelter", 12, y)
	_run()
	check(_network.get_energy_ratio() < 1.0, "surcharge")
	_network.set_core_enabled(false)
	_run()
	check_equal(_network.get_energy_ratio(), 1.0, "rien n'est alimenté")
	check_equal(_network.severed_machines, 0, "les câbles sont intacts")


# Un relais au bout d'un seul câble n'abrite rien ; une boucle abrite tout ce qu'elle porte, mais pas ce qui pend au bout.
func test_a_loop_shelters_what_it_carries() -> void:
	var first: Building = _place(&"relay", 15, 5)
	var second: Building = _place(&"relay", 14, 9)
	_place(&"extractor", 19, 5)
	_place(&"extractor", 19, 11)
	_run()
	check_equal(_network.count_sheltered(&"extractor"), 0, "sans boucle")
	check(_network.find_link(first, second) != null or _network.add_link(first, second) != null, "entre les relais")
	check(_network.find_link(_network.get_core(), second) != null or _network.add_link(_network.get_core(), second) != null, "retour au noyau")
	_run()
	check_equal(_network.count_sheltered(&"extractor"), 2, "boucle fermée")
	_place(&"relay", 21, 5)
	_place(&"extractor", 26, 5)
	_run()
	check_equal(_network.count_sheltered(&"extractor"), 2, "la machine au bout de l'impasse n'est pas abritée")
	_network.cut_link(_network.find_link(first, second).id)
	_run()
	check_equal(_network.count_sheltered(&"extractor"), 0, "la boucle est rompue")
	for machine: Building in _factory.buildings.values().filter(func(building: Building) -> bool: return building.type.id == &"extractor"):
		check(_network.is_online(machine), "mais aucune machine ne s'éteint")


# Vérifie le calcul rapide contre la définition : couper chaque câble, un par un.
func test_sheltered_buildings_survive_any_cut() -> void:
	for cell: Vector2i in [Vector2i(15, 5), Vector2i(14, 9), Vector2i(20, 7), Vector2i(18, 11), Vector2i(25, 9), Vector2i(30, 7), Vector2i(29, 12)]:
		_factory.place(&"relay", cell, 0)
	var hubs: Array = _factory.buildings.values()
	for i: int in hubs.size():
		for j: int in i:
			if (i * 7 + j * 3) % 4 != 0:
				_network.add_link(hubs[i], hubs[j])
	_run()
	var found: Dictionary[int, bool] = SecondPaths.find(_network)
	var expected: Dictionary[int, bool] = {}
	for building: Building in hubs:
		if _network.is_online(building):
			expected[building.id] = true
	for link: NetworkLink in _network.links.values():
		_network.cut_link(link.id)
		_run()
		for id: int in expected.keys():
			if not _network.is_online(_factory.buildings[id]):
				expected.erase(id)
		_network.repair_link(link.id)
		_run()
	found.sort()
	expected.sort()
	check_equal(found, expected, "mêmes bâtiments")
	check(expected.size() > 1 and expected.size() < hubs.size() + 1, "%d sur %d" % [expected.size(), hubs.size()])
