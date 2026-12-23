extends TestCase

const TICK: float = 0.1

var _factory: FactorySystem
var _network: NetworkSystem
var _mistrust: MistrustSystem
var _sabotage: SabotageSystem
var _infiltration: InfiltrationSystem
var _smelter: Building
var _tick: int = 0


func _init() -> void:
	var zone: Zone = Zone.new()
	zone.size = Vector2i(30, 20)
	zone.start_credits = 100000
	zone.buildings.append({"type": &"core", "cell": Vector2i(15, 10), "rotation": 0})
	_factory = FactorySystem.new(FactoryCatalog.load_from_file(), zone)
	_network = NetworkSystem.new(_factory)
	_mistrust = MistrustSystem.new()
	_sabotage = SabotageSystem.new(_factory, _network, _mistrust, 7)
	_infiltration = InfiltrationSystem.new(_network, _mistrust, _sabotage, 5)
	_infiltration.technician_dismissed.connect(_mistrust.on_technician_dismissed)
	_smelter = _factory.place(&"smelter", Vector2i(18, 10), 0)


func _run(seconds: float) -> void:
	for i: int in roundi(seconds / TICK):
		_step()


func _step() -> void:
	_tick += 1
	_network.step(_tick, TICK)
	_factory.step(_tick, TICK)
	_infiltration.step(_tick, TICK)


func _walk_to_core() -> void:
	_infiltration.send_technician()
	while _infiltration.technician.state == Technician.APPROACHING:
		_step()


func test_comes_from_sixty_percent() -> void:
	_mistrust.value = 59.9
	_run(400.0)
	check(_infiltration.technician == null, "personne sous 60 %")
	_mistrust.value = 60.0
	_run(149.0)
	check(_infiltration.technician == null, "personne avant 150 s")
	_run(2.0)
	check(_infiltration.technician != null, "un technicien arrive")
	check(not _infiltration.send_technician(), "un seul à la fois")


func test_core_stops_then_restarts() -> void:
	_walk_to_core()
	var gap: float = _infiltration.technician.position.distance_to(Vector2(15, 10))
	check(gap < 1.5, "il travaille à côté du noyau")
	_run(11.5)
	check_equal(_smelter.network_speed, 1.0, "le noyau tient encore")
	_run(1.0)
	check(_infiltration.is_core_down() and not _network.is_core_enabled(), "noyau arrêté après 12 s")
	check_equal(_smelter.network_speed, 0.4, "tout ralentit")
	check_equal(_network.links.values()[0].state, NetworkLink.ISOLATED, "câbles sans courant")
	check(not _infiltration.send_technician(), "personne ne vient pendant l'arrêt")
	_run(20.0)
	check(_network.is_core_enabled(), "redémarré après 20 s")
	check_equal(_smelter.network_speed, 1.0, "tout repart")


func test_light_slows_him_but_does_not_scare_him() -> void:
	_factory.place(&"floodlight", Vector2i(13, 9), 0)
	_factory.place(&"floodlight", Vector2i(17, 11), 0)
	_run(0.1)
	_walk_to_core()
	check(_sabotage.is_lit(_infiltration.technician.position), "il est éclairé")
	_run(23.0)
	check_equal(_infiltration.technician.state, Technician.DISABLING, "deux fois plus lent")
	_run(1.5)
	check(_infiltration.is_core_down(), "il finit quand même")


func test_dismissed() -> void:
	check(not _infiltration.dismiss_technician(), "personne à éconduire")
	_walk_to_core()
	_run(5.0)
	var before: float = _mistrust.value
	check(_infiltration.dismiss_technician(), "éconduit")
	check(not _infiltration.dismiss_technician(), "une seule fois")
	check_equal(_mistrust.value, before + 4.0, "la méfiance augmente")
	_run(30.0)
	check(_infiltration.technician == null, "il est sorti")
	check(not _infiltration.is_core_down(), "le noyau tourne toujours")


func test_ids_are_shared_with_saboteurs() -> void:
	_infiltration.send_technician()
	check(_sabotage.send_saboteur().id != _infiltration.technician.id, "deux visiteurs, deux identifiants")


func test_building_on_his_way() -> void:
	_infiltration.send_technician()
	for step: int in 400:
		if _infiltration.technician.state != Technician.APPROACHING:
			break
		if step % 10 == 0 and _infiltration.technician.path.size() > 3:
			_factory.place(&"conveyor", _infiltration.technician.path[2], 0)
		var before: Vector2 = _infiltration.technician.position
		_step()
		check(before.distance_to(_infiltration.technician.position) < 0.25, "il ne saute jamais")
	check_equal(_infiltration.technician.state, Technician.DISABLING, "il arrive quand même")
