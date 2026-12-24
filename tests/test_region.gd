extends TestCase
## Carte à plusieurs lieux : feuille de la région, changement de lieu, ligne de camions d'un lieu à l'autre.

const MINE_DOCK: Vector2i = Vector2i(63, 6)
const CITY_DOCK: Vector2i = Vector2i(115, 8)
const FACTORY_DOCK: Vector2i = Vector2i(23, 8)

var _factory: FactorySystem
var _game: Game


func _start() -> void:
	var errors: Array[String] = []
	_game = Game.new(SimulationConfig.load_from_file(), 3, false, {}, FreeMap.find(&"region", errors))
	check_equal(errors + _game.errors, [] as Array[String], "ouverture")
	_factory = _game.factory
	_factory.credits = 20000


# Une autoroute relie chaque lieu aux deux autres, et le courant du noyau arrive déjà jusqu'à chacun.
func test_every_place_is_reachable() -> void:
	_start()
	var docks: Array[Building] = [
		_factory.place(TransportSystem.DOCK, FACTORY_DOCK, 0), _factory.place(TransportSystem.DOCK, MINE_DOCK, 2), _factory.place(TransportSystem.DOCK, CITY_DOCK, 2),
	]
	for from: Building in docks:
		for to: Building in docks:
			if from != to:
				check_equal(_game.transport.check_line(from, to), TransportSystem.VALID, "%s vers %s" % [from.cell, to.cell])
	_game.network.update_network()
	for building: Building in _factory.buildings.values():
		if building.type.id in [&"mast", &"generator", &"relay"]:
			check(_game.network.is_online(building), "%s en %s relié au noyau" % [building.type.id, building.cell])
	var balance: Vector2i = _game.network.get_energy_balance()
	check(balance.y - balance.x >= 10, "de l'énergie d'avance : %s" % balance)


func test_places_do_not_overlap_on_the_sheet() -> void:
	_start()
	var plan: RegionPlan = RegionPlan.new(_factory.zone)
	check_equal(plan.places.size(), _factory.zone.sites.size(), "un lieu par site")
	var sheet: Rect2 = Rect2(Vector2.ZERO, RegionPlan.SHEET)
	for place: int in plan.places.size():
		check(sheet.encloses(plan.get_frame(place)), "%s sort de la feuille" % plan.get_title(place))
		check_equal(plan.find_place(plan.places[place]), place, "clic au milieu")
		for other: int in place:
			check(not plan.get_frame(place).grow(3.0).intersects(plan.get_frame(other)), "%s contre %s" % [plan.get_title(place), plan.get_title(other)])


# Le camion avance sur la feuille sans saut, d'un cadre à l'autre.
func test_a_truck_follows_the_drawn_road() -> void:
	_start()
	var plan: RegionPlan = RegionPlan.new(_factory.zone)
	var last: Vector2 = plan.find_road_place(Vector2(24, 18)).origin
	for x: int in range(25, 63):
		var place: Vector2 = plan.find_road_place(Vector2(x, 18)).origin
		check(place.distance_to(last) < 4.0, "saut en %d : %.1f" % [x, place.distance_to(last)])
		last = place
	check(last.distance_to(plan.places[1]) < 12.0, "arrive aux mines : %s" % last)
	check_equal(plan.find_road_place(Vector2(70, 5)), Transform2D.IDENTITY, "pas de route dans un lieu")


# La vue reste dans son lieu : aucun autre site n'entre dans ses limites.
func test_the_camera_stays_in_its_place() -> void:
	_start()
	var plan: RegionPlan = RegionPlan.new(_factory.zone)
	var motion: OrbitMotion = OrbitMotion.new(CameraFeel.new(), Vector2.ZERO, plan.get_view_bounds(0))
	motion.jump_to(plan.get_site(2).get_center(), 24.0, plan.get_view_bounds(2))
	check(is_equal_approx(motion.get_distance(), 24.0), "distance")
	for i: int in 200:
		motion.advance(0.05, Vector2.LEFT, Vector2.ZERO)
	check(plan.get_view_bounds(2).grow(1.0).has_point(motion.get_pivot()), "sorti de la ville : %s" % motion.get_pivot())
	check_equal(plan.find_nearest(motion.get_pivot()), 2, "toujours en ville")


# Une porte à chaque cellule de la cour, sauf là où le joueur pose son quai.
func test_a_dock_replaces_its_door() -> void:
	_start()
	var hall: HallFrame = HallFrame.new()
	hall.setup(_factory, _factory.zone.sites[0], null)
	check(hall.has_bay(0, FACTORY_DOCK.y), "porte avant la pose")
	_factory.place(TransportSystem.DOCK, FACTORY_DOCK, 0)
	check(not hall.has_bay(0, FACTORY_DOCK.y), "le quai a pris sa place")
	check(not hall.has_bay(2, 3), "pas de porte côté campagne")
	hall.free()


# Sur la maquette, rien ne flotte ni ne s'enfonce : sol plat sous les routes et les lieux, puits à l'écart de la route.
func test_the_ground_is_flat_under_roads_and_places() -> void:
	_start()
	var plan: RegionPlan = RegionPlan.new(_factory.zone)
	var terrain: RegionTerrain = RegionTerrain.new(plan)
	for path: PackedVector2Array in plan.roads + plan.rails:
		for point: Vector2 in path:
			if RegionTerrain.AREA.grow(-RegionTerrain.STEP).has_point(point):
				check(absf(terrain.get_height(point)) < 0.05, "tracé en pente en %s : %.2f" % [point, terrain.get_height(point)])
	check(absf(terrain.get_height(plan.places[0])) < 0.05, "usine à plat")
	check(terrain.get_height(terrain.get_pit(1).get_center()) <= -RegionTerrain.BENCHES * RegionTerrain.BENCH_DEPTH + 0.05, "fond du puits")


func test_town_buildings_leave_the_street_free() -> void:
	_start()
	var model: RegionModel = RegionModel.new()
	model.setup(RegionPlan.new(_factory.zone), _factory, _game.network, _game.transport)
	var spots: PackedVector2Array = model.get_house_spots()
	check_equal(spots.size(), 14, "toutes les maisons")
	for i: int in spots.size():
		check(absf(spots[i].y - model.plan.places[2].y) >= RegionModel.STREET_ROOM - 0.01, "maison dans la rue : %s" % spots[i])
		check(model.plan.get_frame(2).has_point(spots[i]), "maison hors de la ville : %s" % spots[i])
		for k: int in i:
			check(spots[i].distance_to(spots[k]) > 2.4, "maisons l'une dans l'autre : %s et %s" % [spots[i], spots[k]])
	check_equal(model.find_place(model.terrain.get_pit(1).get_center(), 0.0), 1, "un clic dans le puits mène aux mines")
	model.free()
