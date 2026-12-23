extends TestCase

const TICK: float = 0.1
const FRAME: float = 0.016
const ZONE: Vector2i = Vector2i(60, 20)
const ACTIVE: float = 0.0
const SLOWED: float = 1.0
const ISOLATED: float = 2.0
const CUT: float = 3.0

var _factory: FactorySystem
var _network: NetworkSystem
var _view: NetworkView


func _init() -> void:
	var zone: Zone = Zone.new()
	zone.size = ZONE
	zone.start_credits = 100000
	for y: int in ZONE.y:
		for x: int in ZONE.x:
			zone.deposits[Vector2i(x, y)] = true
	zone.buildings.append({"type": &"core", "cell": Vector2i(10, 5), "rotation": 0})
	_factory = FactorySystem.new(FactoryCatalog.load_from_file(), zone)
	_network = NetworkSystem.new(_factory)
	_view = NetworkView.new()
	_view.setup(_network, ZONE)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_view):
		_view.free()


func _place(type_id: StringName, x: int, y: int = 5) -> Building:
	return _factory.place(type_id, Vector2i(x, y), 0)


func _link(from: Building, to: Building) -> NetworkLink:
	return _network.find_link(from, to)


# Valeurs envoyées au shader pour ce câble : état, densité, ouverture, rang.
func _drawn(link: NetworkLink) -> Vector4:
	return _view._flow.get_custom(_network.links.keys().find(link.id))


func test_density_grows_with_the_load() -> void:
	var densities: Array[int] = []
	for served: int in [0, 1, 2, 3, 4, 6, 7, 50]:
		densities.append(NetworkView.get_density(served))
	check_equal(densities, [1, 1, 2, 2, 3, 3, 4, 4] as Array[int], "repères allumés")


func test_load_adds_up_towards_the_core() -> void:
	var near: Building = _place(&"relay", 15)
	var far: Building = _place(&"relay", 21)
	var smelter: Building = _place(&"smelter", 24)
	_network.update_network()
	var load: NetworkLoad = NetworkLoad.new(_network)
	check_equal(load.depth, 3, "profondeur")
	check_equal(load.served[_link(far, smelter).id], 1, "dernier câble")
	check_equal(load.served[_link(near, far).id], 2, "câble du milieu")
	var core: Building = _factory.get_building_at(Vector2i(10, 5))
	check_equal(load.served[_link(core, near).id], 3, "câble du noyau")


## Le flux part toujours du noyau, quel que soit le sens dans lequel le câble a été tiré.
func test_flow_starts_on_the_core_side() -> void:
	var near: Building = _place(&"relay", 15)
	var far: Building = _place(&"relay", 21)
	_view.refresh(FRAME, 1.0)
	for link: NetworkLink in _network.links.values():
		var source: Building = NetworkLoad.get_source(_network, link)
		check(_network.get_distance_to_core(source) < _network.get_distance_to_core(link.get_other(source)), "sens du câble %d" % link.id)
	var index: int = _network.links.keys().find(_link(near, far).id)
	check_equal(_view._flow.get_start(index), Vector3(15.0, NetworkView.CABLE_HEIGHT, 5.0), "départ du câble")


func test_cut_cable_opens_then_closes_once_repaired() -> void:
	var near: Building = _place(&"relay", 15)
	var far: Building = _place(&"relay", 21)
	var core: Building = _factory.get_building_at(Vector2i(10, 5))
	_view.refresh(FRAME, 1.0)
	check_equal(_drawn(_link(core, near)).x, ACTIVE, "état avant la coupure")
	check_equal(_view._marks.count, 0, "aucune croix")
	_network.cut_link(_link(core, near).id)
	_view.refresh(FRAME, 0.0)
	var opening: float = _drawn(_link(core, near)).z
	check(opening > 0.0 and opening < 1.0, "la rupture est animée, même en pause : %s" % opening)
	_view.refresh(NetworkView.CUT_SECONDS, 0.0)
	check_equal(_drawn(_link(core, near)), Vector4(CUT, 1.0, 1.0, 0.0), "câble coupé")
	check_equal(_drawn(_link(near, far)).x, ISOLATED, "câble en aval")
	check_equal(_view._marks.count, 1, "une croix")
	_network.repair_link(_link(core, near).id)
	_view.refresh(FRAME, 1.0)
	check_equal(_drawn(_link(core, near)).x, ACTIVE, "état après réparation")
	check_equal(_drawn(_link(core, near)).z, 0.0, "câble refermé")
	check_equal(_view._marks.count, 0, "croix retirée")


func test_overload_slows_the_flow() -> void:
	_view.refresh(FRAME, 1.0)
	for y: int in [3, 4, 6, 7]:
		_place(&"smelter", 12, y)
	var relay: Building = _place(&"relay", 14)
	for y: int in [3, 4, 6]:
		_place(&"smelter", 16, y)
	_view.refresh(FRAME, 1.0)
	check(_network.get_energy_ratio() < 1.0, "le réseau doit être surchargé")
	check_equal(_drawn(_network.get_links(relay)[0]).x, SLOWED, "état du câble")


func test_removed_cable_disappears() -> void:
	var relay: Building = _place(&"relay", 15)
	_view.refresh(FRAME, 1.0)
	check_equal(_view._copper.count, 1, "un câble")
	_factory.remove(relay.id)
	_view.refresh(FRAME, 1.0)
	check_equal(_view._copper.count, 0, "plus de câble")


func test_view_opens_and_closes_while_paused() -> void:
	_view.refresh(FRAME, 0.0)
	check(not _view._flow.visible, "vue fermée au départ")
	_view.toggle()
	_view.refresh(NetworkView.REVEAL_SECONDS, 0.0)
	check(_view._flow.visible and _view._backdrop.visible, "vue ouverte")
	check_equal(_view._active_phase, 0.0, "flux figé en pause")
	_view.toggle()
	_view.refresh(NetworkView.HIDE_SECONDS, 0.0)
	check(not _view._flow.visible and not _view._backdrop.visible, "vue refermée")


func test_finds_the_cable_under_the_cursor() -> void:
	var relay: Building = _place(&"relay", 15)
	var core: Building = _factory.get_building_at(Vector2i(10, 5))
	check_equal(_view.find_link_near(Vector3(12.5, NetworkView.CABLE_HEIGHT, 5.2)), _link(core, relay), "câble visé")
	check_equal(_view.find_link_near(Vector3(12.5, NetworkView.CABLE_HEIGHT, 7.0)), null, "rien à cet endroit")
