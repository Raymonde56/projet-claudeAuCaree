extends TestCase

const TICK: float = 0.1
const CORE_CELL: Vector2i = Vector2i(15, 10)

var _factory: FactorySystem
var _network: NetworkSystem
var _mistrust: MistrustSystem
var _sabotage: SabotageSystem
var _spotted: Array[bool] = []
var _tick: int = 0


func _init() -> void:
	var zone: Zone = Zone.new()
	zone.size = Vector2i(30, 20)
	zone.start_credits = 100000
	zone.buildings.append({"type": &"core", "cell": CORE_CELL, "rotation": 0})
	_factory = FactorySystem.new(FactoryCatalog.load_from_file(), zone)
	_network = NetworkSystem.new(_factory)
	_mistrust = MistrustSystem.new()
	_sabotage = SabotageSystem.new(_factory, _network, _mistrust, 7)
	_sabotage.saboteur_spotted.connect(func() -> void: _spotted.append(true))


func _place(type_id: StringName, cell: Vector2i) -> Building:
	return _factory.place(type_id, cell, 0)


func _run(seconds: float) -> void:
	for i: int in roundi(seconds / TICK):
		_step()


func _step() -> void:
	_tick += 1
	_network.step(_tick, TICK)
	_factory.step(_tick, TICK)
	_sabotage.step(_tick, TICK)


func _count_cut() -> int:
	return _network.links.values().filter(func(link: NetworkLink) -> bool: return link.state == NetworkLink.CUT).size()


func test_project_data_is_valid() -> void:
	check_equal(_sabotage.errors, [] as Array[String], "sabotage.json")
	check(_factory.catalog.types.has(SabotageSystem.FLOODLIGHT), "projecteur dans le catalogue")


func test_nobody_comes_while_trusted() -> void:
	_place(&"relay", Vector2i(18, 10))
	_mistrust.value = 19.9
	_run(600.0)
	check(_sabotage.saboteurs.is_empty() and _count_cut() == 0, "personne sous 20 %")


func test_wave_size_follows_mistrust() -> void:
	for expected: Array in [[10.0, 0], [20.0, 1], [59.0, 1], [60.0, 2], [85.0, 3], [100.0, 3]]:
		_mistrust.value = expected[0]
		check_equal(_sabotage.get_wave_size(), expected[1], "méfiance %d" % expected[0])


func test_saboteur_cuts_and_leaves() -> void:
	_place(&"relay", Vector2i(18, 10))
	_mistrust.value = 20.0
	_run(74.0)
	check(_sabotage.saboteurs.is_empty(), "personne avant 75 s")
	_run(2.0)
	check_equal(_sabotage.saboteurs.size(), 1, "un saboteur arrive")
	_run(35.0)
	check_equal(_count_cut(), 1, "câble coupé")
	check(_sabotage.saboteurs.is_empty(), "il est reparti")
	check(_spotted.is_empty(), "personne ne l'a vu")


func test_cutting_leaves_time_to_react() -> void:
	_place(&"relay", Vector2i(18, 10))
	var saboteur: Saboteur = _sabotage.send_saboteur()
	while saboteur.state == Saboteur.APPROACHING:
		_step()
	check_equal(saboteur.state, Saboteur.CUTTING, "il coupe")
	_run(2.8)
	check_equal(_count_cut(), 0, "pas encore coupé")
	_run(0.4)
	check_equal(_count_cut(), 1, "coupé après 3 s")


func test_no_cable_no_saboteur() -> void:
	check(_sabotage.send_saboteur() == null, "rien à couper")
	_mistrust.value = 100.0
	_run(100.0)
	check(_sabotage.saboteurs.is_empty(), "personne sans câble")


func test_floodlight_scares_saboteurs() -> void:
	_place(&"relay", Vector2i(18, 10))
	_place(&"floodlight", Vector2i(17, 11))
	_run(0.1)
	for i: int in 10:
		_sabotage.send_saboteur()
		_run(30.0)
	check_equal(_count_cut(), 0, "aucun câble coupé")
	check_equal(_spotted.size(), 10, "tous repérés, une seule fois chacun")


func test_floodlight_needs_the_core() -> void:
	_place(&"relay", Vector2i(18, 10))
	var floodlight: Building = _place(&"floodlight", Vector2i(17, 11))
	_run(0.1)
	check(_sabotage.is_lit(floodlight.cell), "allumé")
	_network.cut_link(_network.get_links(floodlight)[0].id)
	_run(0.1)
	check(not _sabotage.is_lit(floodlight.cell), "éteint une fois coupé du noyau")


func test_removed_target() -> void:
	var relay: Building = _place(&"relay", Vector2i(18, 10))
	var saboteur: Saboteur = _sabotage.send_saboteur()
	_run(1.0)
	_factory.remove(relay.id)
	_run(0.1)
	check_equal(saboteur.state, Saboteur.FLEEING, "plus rien à couper, il repart")
	_run(30.0)
	check(_sabotage.saboteurs.is_empty(), "il est sorti")


func test_path_avoids_buildings_and_never_jumps() -> void:
	for y: int in range(3, 18):
		_place(&"smelter", Vector2i(10, y))
		_place(&"smelter", Vector2i(20, y))
	_place(&"relay", Vector2i(18, 10))
	_place(&"relay", Vector2i(13, 10))
	var largest_move: float = 0.0
	var crossed: int = 0
	for i: int in 20:
		var saboteur: Saboteur = _sabotage.send_saboteur()
		for step: int in 400:
			if saboteur.state == Saboteur.GONE:
				break
			if step == 30:
				_place(&"conveyor", Vector2i(5 + i % 3, 1 + i))
			var before: Vector2 = saboteur.position
			_step()
			check(saboteur.get_position(0.0).is_equal_approx(before), "le rendu part de la position du tick précédent")
			largest_move = maxf(largest_move, before.distance_to(saboteur.position))
			var building: Building = _factory.get_building_at(Vector2i(saboteur.position.round()))
			if building != null and building.is_machine():
				crossed += 1
		for link: NetworkLink in _network.links.values():
			_network.repair_link(link.id)
	check_equal(crossed, 0, "machines traversées")
	check(largest_move < 0.33, "déplacement maximal par tick : %f" % largest_move)


func test_same_seed_same_story() -> void:
	var entries: Array[Vector2] = []
	for i: int in 2:
		_init()
		_place(&"relay", Vector2i(18, 10))
		_place(&"relay", Vector2i(12, 10))
		entries.append(_sabotage.send_saboteur().position)
	check_equal(entries[0], entries[1], "même graine, même entrée")


func test_machines_are_targets_from_sixty_percent() -> void:
	_place(&"relay", Vector2i(18, 10))
	_place(&"smelter", Vector2i(20, 10))
	var actions: Array[StringName] = []
	var listener: Callable = func(type: StringName, _cell: Vector2i) -> void: actions.append(type)
	Events.human_action_started.connect(listener)
	for value: float in [59.0, 60.0]:
		actions.clear()
		for i: int in 12000:
			_mistrust.value = value
			_step()
			for building: Building in _factory.buildings.values():
				_factory.repair_building(building.id)
			for link: NetworkLink in _network.links.values():
				_network.repair_link(link.id)
		check(actions.has(&"sabotage"), "câbles visés à %d %%" % value)
		check_equal(actions.has(&"destruction"), value >= 60.0, "machines visées à %d %%" % value)
	Events.human_action_started.disconnect(listener)


func test_saboteur_breaks_a_machine() -> void:
	var smelter: Building = _place(&"smelter", Vector2i(18, 10))
	var saboteur: Saboteur = _sabotage.send_saboteur(true)
	while saboteur.state == Saboteur.APPROACHING:
		_step()
	check_equal(saboteur.state, Saboteur.BREAKING, "il frappe")
	_run(4.8)
	check(not smelter.is_broken(), "la machine tient encore")
	_run(0.4)
	check(smelter.is_broken(), "détruite après 5 s")
	check_equal(saboteur.state, Saboteur.FLEEING, "il repart")
	check_equal(_count_cut(), 0, "aucun câble coupé")
	check(_sabotage.send_saboteur(true).building == null, "plus de machine debout : il vise un câble")


func test_machine_repaired_or_removed_while_targeted() -> void:
	var smelter: Building = _place(&"smelter", Vector2i(18, 10))
	var saboteur: Saboteur = _sabotage.send_saboteur(true)
	_run(1.0)
	_factory.remove(smelter.id)
	_run(0.1)
	check_equal(saboteur.state, Saboteur.FLEEING, "plus rien à détruire, il repart")
