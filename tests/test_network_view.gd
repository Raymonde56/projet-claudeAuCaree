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
	_view.setup(_factory, _network)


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


func _get_drawn_start(link: NetworkLink) -> Vector3:
	return _view._flow.get_start(_network.links.keys().find(link.id))


func test_density_grows_with_the_energy() -> void:
	var densities: Array[int] = []
	for energy: int in [0, 1, 2, 3, 4, 6, 7, 50]:
		densities.append(NetworkView.get_density(energy))
	check_equal(densities, [0, 1, 2, 2, 3, 3, 4, 4] as Array[int], "repères allumés")


func test_energy_adds_up_towards_the_core() -> void:
	var near: Building = _place(&"relay", 15)
	var far: Building = _place(&"relay", 21)
	var smelter: Building = _place(&"smelter", 24)
	_network.update_network()
	var load: NetworkLoad = NetworkLoad.new(_network)
	var core: Building = _factory.get_building_at(Vector2i(10, 5))
	var needs: Array[int] = []
	for building: Building in [near, far, smelter]:
		needs.append(-_network.get_energy(building))
	check_equal(load.depth, 3, "profondeur")
	check_equal(load.get_amount(_link(far, smelter)), needs[2], "dernier câble")
	check_equal(load.get_amount(_link(near, far)), needs[1] + needs[2], "câble du milieu")
	check_equal(load.get_amount(_link(core, near)), needs[0] + needs[1] + needs[2], "câble du noyau")


## Le flux part du noyau, quel que soit le sens dans lequel le câble a été tiré.
func test_flow_starts_on_the_core_side() -> void:
	var near: Building = _place(&"relay", 15)
	var far: Building = _place(&"relay", 21)
	_view.refresh(FRAME, 1.0)
	check_equal(_get_drawn_start(_link(near, far)), Vector3(15.2, CableRoutes.HEIGHT, 5.0), "départ du câble")
	check_equal(_drawn(_link(near, far)).w, 1.0, "rang du câble")


## Un générateur fournit du courant : le flux de son câble remonte vers le noyau.
func test_flow_leaves_a_generator() -> void:
	var generator: Building = _place(&"generator", 13)
	var core: Building = _factory.get_building_at(Vector2i(10, 5))
	_view.refresh(FRAME, 1.0)
	check(_get_drawn_start(_link(core, generator)).x > 12.0, "départ du câble : côté générateur")
	check_equal(_drawn(_link(core, generator)).w, -1.0, "la vue s'ouvre quand même depuis le noyau")


## Un robot consomme plus qu'un ouvrier : la densité suit sans que le réseau change.
func test_robot_updates_the_density() -> void:
	var extractor: Building = _place(&"extractor", 13)
	var link: NetworkLink = _network.get_links(extractor)[0]
	_view.refresh(FRAME, 1.0)
	var before: float = _drawn(link).y
	_factory.set_operator(extractor.id, Building.ROBOT)
	_view.refresh(FRAME, 1.0)
	check(_drawn(link).y > before, "densité avec un robot : %s puis %s" % [before, _drawn(link).y])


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
	check_equal(_drawn(_link(core, near)), Vector4(CUT, 0.0, 1.0, 0.0), "câble coupé")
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
	check_equal(_aim(Vector2(12.5, 5.2)), _link(core, relay), "câble visé")
	check_equal(_aim(Vector2(12.5, 7.0)), null, "rien à cet endroit")


# Câble visé quand la souris montre ce point du sol, caméra à la verticale.
func _aim(place: Vector2) -> NetworkLink:
	return _view.find_link_on_ray(Vector3(place.x, 20.0, place.y), Vector3.DOWN)
