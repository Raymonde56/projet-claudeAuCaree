extends TestCase

const TICK: float = 0.1

var _factory: FactorySystem
var _network: NetworkSystem
var _mistrust: MistrustSystem
var _blackout: BlackoutSystem
var _tick: int = 0


# Noyau à l'ouest, un relais et une fonderie dans le quartier est, une fonderie plus loin encore.
func _init() -> void:
	var zone: Zone = Zone.new()
	zone.size = Vector2i(30, 10)
	zone.start_credits = 100000
	zone.buildings.append({"type": &"core", "cell": Vector2i(5, 5), "rotation": 0})
	zone.districts.append(District.new(&"west", "Ouest", Rect2i(0, 0, 8, 10)))
	zone.districts.append(District.new(&"east", "Est", Rect2i(8, 0, 8, 10)))
	_factory = FactorySystem.new(FactoryCatalog.load_from_file(), zone)
	_network = NetworkSystem.new(_factory)
	_mistrust = MistrustSystem.new()
	_blackout = BlackoutSystem.new(_factory, _network, _mistrust, 3)


func _place(type_id: StringName, x: int) -> Building:
	return _factory.place(type_id, Vector2i(x, 5), 0)


func _run(seconds: float) -> void:
	for i: int in roundi(seconds / TICK):
		_tick += 1
		_network.step(_tick, TICK)
		_factory.step(_tick, TICK)
		_blackout.step(_tick, TICK)


func test_nothing_below_sixty_percent() -> void:
	_place(&"relay", 10)
	_mistrust.value = 59.9
	_run(600.0)
	check_equal(_blackout.phase, BlackoutSystem.Phase.CALM, "calme sous 60 %")
	_mistrust.value = 60.0
	_run(119.0)
	check_equal(_blackout.phase, BlackoutSystem.Phase.CALM, "calme avant 120 s")
	_run(2.0)
	check_equal(_blackout.phase, BlackoutSystem.Phase.WARNING, "alerte")


func test_only_connected_districts() -> void:
	_run(0.1)
	check(not _blackout.start_blackout(), "le noyau seul ne se coupe pas")
	_place(&"relay", 10)
	_run(0.1)
	for i: int in 10:
		check(_blackout.start_blackout(), "coupure lancée")
		check(not _blackout.start_blackout(), "une seule à la fois")
		check_equal(_blackout.district.id, &"east", "le quartier occupé")
		_run(40.0)


func test_blackout_slows_then_ends() -> void:
	var relay: Building = _place(&"relay", 10)
	var inside: Building = _place(&"smelter", 12)
	var beyond: Building = _place(&"smelter", 16)
	var near_core: Building = _factory.place(&"smelter", Vector2i(5, 3), 0)
	_run(0.1)
	var events: Array = []
	var listener: Callable = func(zone: StringName, powered: bool) -> void: events.append([zone, powered])
	Events.zone_power_changed.connect(listener)
	_blackout.start_blackout()
	while _blackout.district.id != &"east":
		_run(40.0)
		_blackout.start_blackout()
	events.clear()
	_run(9.0)
	check_equal(inside.network_speed, 1.0, "rien ne change pendant l'alerte")
	_run(2.0)
	check(_blackout.is_dark and not _network.is_online(relay), "quartier éteint")
	check_equal([inside.network_speed, beyond.network_speed], [0.4, 0.4], "ralenti, et ce qui en dépend aussi")
	check_equal(near_core.network_speed, 1.0, "le reste tourne")
	for link: NetworkLink in _network.get_links(relay):
		check_equal(link.state, NetworkLink.ISOLATED, "câble sans courant")
	_run(25.0)
	check_equal([inside.network_speed, beyond.network_speed], [1.0, 1.0], "tout repart")
	check_equal(events, [[&"east", false], [&"east", true]], "un signal à chaque changement")
	Events.zone_power_changed.disconnect(listener)


func test_generator_keeps_the_district_alive() -> void:
	_place(&"relay", 10)
	var smelter: Building = _place(&"smelter", 12)
	_run(0.1)
	_blackout.start_blackout()
	_run(11.0)
	check_equal(smelter.network_speed, 0.4, "éteint")
	var generator: Building = _factory.place(&"generator", Vector2i(10, 7), 0)
	_run(0.3)
	check_equal(smelter.network_speed, 1.0, "le générateur rétablit le quartier")
	_factory.break_building(generator.id)
	_run(0.3)
	check_equal(smelter.network_speed, 0.4, "éteint à nouveau si on le détruit")
	_factory.repair_building(generator.id)
	_network.cut_link(_network.get_links(generator)[0].id)
	_run(0.3)
	check_equal(smelter.network_speed, 0.4, "un générateur débranché n'aide pas")


func test_isolated_generator_does_not_help() -> void:
	_place(&"relay", 10)
	var smelter: Building = _place(&"smelter", 12)
	var island: Building = _factory.place(&"relay", Vector2i(10, 0), 0)
	_factory.place(&"generator", Vector2i(12, 0), 0)
	_run(0.1)
	for link: NetworkLink in _network.get_links(island):
		if link.get_other(island).type.id != &"generator":
			_network.remove_link(link.id)
	check(not _network.get_links(island).is_empty(), "le générateur reste câblé au relais isolé")
	_run(0.1)
	_blackout.start_blackout()
	_run(11.0)
	check_equal(smelter.network_speed, 0.4, "un générateur sans lien avec le noyau n'aide pas")
