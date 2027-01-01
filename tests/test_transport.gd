extends TestCase
## Lignes de camions : pose des quais, trajet, chargement, file d'attente, salaires et sauvegarde.

const TICK: float = 0.1
const PATH: String = "user://test_transport.json"
const QUARRY_CELL: Vector2i = Vector2i(44, 9)
const FACTORY_CELL: Vector2i = Vector2i(17, 8)

var _config: SimulationConfig = SimulationConfig.load_from_file()
var _game: Game
var _factory: FactorySystem
var _transport: TransportSystem
var _from: Building
var _to: Building


func _start() -> void:
	var errors: Array[String] = []
	_use(Game.new(_config, 3, false, {}, FreeMap.find(&"transport", errors)))
	_factory.credits = 20000
	_from = _factory.place(TransportSystem.DOCK, QUARRY_CELL, 0)
	_to = _factory.place(TransportSystem.DOCK, FACTORY_CELL, 1)


func _use(game: Game) -> void:
	_game = game
	check_equal(_game.errors, [] as Array[String], "ouverture")
	_factory = game.factory
	_transport = game.transport


func _run(seconds: float) -> void:
	for i: int in roundi(seconds / TICK):
		_game.simulation.advance(TICK)


# Un relais tous les six pas, du noyau à la carrière.
func _cable() -> void:
	for cell: Vector2i in [Vector2i(15, 3), Vector2i(21, 5), Vector2i(26, 7), Vector2i(32, 8), Vector2i(38, 8), Vector2i(44, 7)]:
		check(_factory.place(&"relay", cell, 0) != null, "relais en %s" % cell)
	for dock: Building in [_from, _to]:
		var relay: Building = _factory.get_building_at(Vector2i(44, 7) if dock == _from else Vector2i(15, 3))
		if _game.network.find_link(relay, dock) == null:
			check(_game.network.add_link(relay, dock) != null, "quai câblé")
	_run(0.2)


func test_docks_face_the_road_and_machines_stay_on_sites() -> void:
	_start()
	check_equal([_from.get_direction(), _to.get_direction()], [Vector2i.LEFT, Vector2i.RIGHT], "l'avant vers la route")
	var expected: Dictionary[Vector2i, StringName] = {
		Vector2i(18, 5): FactorySystem.ON_ROAD, Vector2i(25, 3): FactorySystem.OUTSIDE_SITE, Vector2i(5, 5): FactorySystem.VALID,
	}
	for cell: Vector2i in expected:
		check_equal(_factory.check_placement(&"conveyor", cell), expected[cell], "tapis en %s" % cell)
	check_equal(_factory.check_placement(&"relay", Vector2i(25, 3)), FactorySystem.VALID, "le réseau va partout")
	check_equal(_factory.check_placement(TransportSystem.DOCK, Vector2i(5, 5)), FactorySystem.NO_ROAD, "un quai veut une route")


func test_docks_only_exist_where_there_are_roads() -> void:
	var game: Game = Game.new(_config, 3, false, {}, FreeMap.find(&"factory", [] as Array[String]))
	check(not game.factory.catalog.types.has(TransportSystem.DOCK), "la petite carte du mode libre n'en a pas")
	check(Game.new(_config, 3).factory.catalog.types.has(TransportSystem.DOCK), "l'histoire en a, dès le premier chapitre")


func test_a_line_needs_two_free_docks_and_a_road() -> void:
	_start()
	check_equal(_transport.check_line(_from, _from), TransportSystem.NOT_A_DOCK, "deux quais différents")
	var near: Building = _factory.place(TransportSystem.DOCK, Vector2i(17, 9), 0)
	check_equal(_transport.check_line(_to, near), TransportSystem.TOO_CLOSE, "trop près")
	var before: int = _factory.credits
	var line: TransportLine = _transport.add_line(_from, _to)
	check_equal(before - _factory.credits, _transport.truck_cost, "un camion payé")
	check_equal(line.road.front(), QUARRY_CELL + Vector2i.LEFT, "départ")
	check_equal(line.road.back(), FACTORY_CELL + Vector2i.RIGHT, "arrivée")
	for i: int in line.road.size() - 1:
		check_equal((line.road[i + 1] - line.road[i]).length_squared(), 1, "route continue")
	check_equal(_transport.check_line(near, _to), TransportSystem.DOCK_BUSY, "quai déjà pris")
	_factory.remove(_to.id)
	check(_transport.lines.is_empty() and _factory.drivers == 0, "retirer un quai ferme la ligne")
	check_equal(_factory.credits, before + _to.type.cost, "camion et quai remboursés")


func test_a_truck_carries_everything_once() -> void:
	_start()
	_cable()
	_transport.add_line(_from, _to)
	_from.stock_in[&"metal"] = 40
	_run(3.0)
	var truck: Truck = _transport.lines[0].trucks[0]
	check_equal([truck.state, truck.count_cargo()], [Truck.LOADING, 20], "chargement")
	var seconds: float = 3.0
	while _to.stock_out.get(&"metal", 0) == 0 and seconds < 60.0:
		_run(0.5)
		seconds += 0.5
	var expected: float = 2.0 * 4.0 + _transport.lines[0].get_length() / 2.5
	check(absf(seconds - expected) < 1.5, "déchargé après %.1f s, attendu %.1f" % [seconds, expected])
	check_equal(_to.stock_out[&"metal"] + _from.stock_in[&"metal"] + truck.count_cargo(), 40, "rien de perdu")
	_run(60.0)
	check_equal(_to.stock_out[&"metal"], 40, "deuxième voyage")
	check_equal(truck.count_cargo(), 0, "camion vide")


func test_a_half_empty_truck_leaves_after_a_while() -> void:
	_start()
	_cable()
	_transport.add_line(_from, _to)
	_from.stock_in[&"metal"] = 3
	_run(25.0)
	var truck: Truck = _transport.lines[0].trucks[0]
	check_equal(truck.state, Truck.LOADING, "il attend")
	_run(8.0)
	check_equal([truck.state, truck.count_cargo()], [Truck.LOADED, 3], "il part quand même")


func test_docks_need_the_network() -> void:
	_start()
	_transport.add_line(_from, _to)
	_from.stock_in[&"metal"] = 40
	_run(60.0)
	check_equal(_transport.lines[0].trucks[0].count_cargo(), 0, "sans câble, rien n'est chargé")


func test_trucks_queue_and_never_overlap() -> void:
	_start()
	_cable()
	var line: TransportLine = _transport.add_line(_from, _to)
	for i: int in _transport.max_trucks:
		_transport.add_truck(line)
	check_equal(line.trucks.size(), _transport.max_trucks, "pas un de plus")
	var lap: float = 2.0 * line.get_length()
	var closest: float = lap
	for i: int in 3000:
		_from.stock_in[&"metal"] = 20
		_to.stock_out.clear()
		_run(TICK)
		var places: Array = line.trucks.filter(func(truck: Truck) -> bool: return truck.state != Truck.WAITING) \
				.map(func(truck: Truck) -> float: return fposmod(truck.position, lap))
		places.sort()
		for j: int in places.size():
			if places.size() > 1:
				closest = minf(closest, fposmod(places[(j + 1) % places.size()] - places[j], lap))
	check(closest > 1.79, "écart le plus court : %.2f" % closest)
	check(line.trucks.all(func(truck: Truck) -> bool: return truck.state != Truck.WAITING), "tous sur la route")


# De bout en bout : extracteur, tapis, quai, camion, quai, tapis, fonderie, livraison.
func test_the_whole_chain_delivers() -> void:
	_start()
	_cable()
	_factory.place(&"relay", Vector2i(50, 9), 0)
	_factory.place(&"generator", Vector2i(12, 0), 0)
	_factory.place(&"relay", Vector2i(11, 6), 0)
	_factory.place(&"extractor", Vector2i(52, 12), 2)
	for x: int in range(45, 52):
		_factory.place(&"conveyor", Vector2i(x, 12), 2)
	_factory.remove(_from.id)
	_from = _factory.place(TransportSystem.DOCK, Vector2i(44, 12), 0)
	_factory.place(&"smelter", Vector2i(10, 8), 2)
	for x: int in range(3, 17):
		_factory.place(&"conveyor", Vector2i(x, 8), 2)
	for link: Array in [[Vector2i(44, 7), _from.cell], [Vector2i(50, 9), Vector2i(52, 12)], [Vector2i(11, 6), Vector2i(10, 8)], [Vector2i(44, 7), Vector2i(50, 9)]]:
		var ends: Array[Building] = [_factory.get_building_at(link[0]), _factory.get_building_at(link[1])]
		if _game.network.find_link(ends[0], ends[1]) == null:
			check(_game.network.add_link(ends[0], ends[1]) != null, "câble %s" % [link])
	check(_transport.add_line(_from, _to) != null, "ligne")
	_run(420.0)
	check(_factory.delivered.get(&"plate", 0) >= 60, "plaques livrées : %s" % _factory.delivered)


func test_drivers_are_paid() -> void:
	_start()
	var line: TransportLine = _transport.add_line(_from, _to)
	for i: int in 3:
		_transport.add_truck(line)
	var before: int = _factory.credits
	_run(60.0)
	check(absi(before - _factory.credits - 40) <= 1, "quatre conducteurs : %d" % (before - _factory.credits))


func test_a_saved_line_goes_on_identically() -> void:
	_start()
	_cable()
	_transport.add_truck(_transport.add_line(_from, _to))
	_from.stock_in[&"metal"] = 40
	_run(17.3)
	SaveFile.write(_game.save_state(), PATH)
	var original: Game = _game
	var errors: Array[String] = []
	var saved: Dictionary = SaveFile.read(PATH, Game.FREE_SAVE_SCHEMA, errors)
	SaveFile.remove(PATH)
	check_equal(errors, [] as Array[String], "lecture")
	_use(Game.new(_config, 3, false, saved, FreeMap.find(&"transport", errors)))
	_run(40.0)
	var copy: Game = _game
	_game = original
	_run(40.0)
	check_equal(JSON.stringify(copy.save_state(), "", true, true), JSON.stringify(original.save_state(), "", true, true), "suite identique")


func test_an_older_free_save_opens_without_trucks() -> void:
	var errors: Array[String] = []
	var values: Dictionary = Game.new(_config, 3, false, {}, FreeMap.find(&"factory", errors)).save_state()
	values.erase("transport")
	values["version"] = 14
	var file: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(values, "", false, true))
	file.close()
	var saved: Dictionary = SaveFile.read(PATH, Game.FREE_SAVE_SCHEMA, errors)
	SaveFile.remove(PATH)
	check_equal(errors, [] as Array[String], "lecture")
	check_equal(saved["transport"]["lines"], [], "aucune ligne")


# À l'écran, pour toutes les places de quai : jamais de saut, pas de virage trop sec, et le camion entier sur la chaussée.
func test_trucks_stay_on_the_road_on_screen() -> void:
	_start()
	const STEP: float = 0.04
	for row: int in _factory.zone.size.y:
		for route: LineRoute in _make_routes(row):
			var last: Transform2D = route.get_pose(-STEP)
			for i: int in ceili(route.lap / STEP):
				var pose: Transform2D = route.get_pose(i * STEP)
				var label: String = "rangée %d, %.2f s" % [row, i * STEP]
				check(pose.origin.distance_to(last.origin) < 0.2, "saut : %s" % label)
				check(absf(angle_difference(pose.get_rotation(), last.get_rotation())) < 0.25, "virage trop sec : %s" % label)
				last = pose
				for corner: Vector2 in _get_outline(pose):
					check(_get_gap_to_road(corner) < 0.2, "hors de la route, %.2f m : %s" % [_get_gap_to_road(corner), label])


# La benne touche le quai, l'avant vers la cour, après une vraie marche arrière.
func test_trucks_back_up_to_the_dock() -> void:
	_start()
	for row: int in _factory.zone.size.y:
		for pair: Array[Vector2i] in _get_pairs(row):
			var line: TransportLine = _make_line(pair[0], pair[1])
			var route: LineRoute = LineRoute.new(line, _factory.zone)
			for state: StringName in [Truck.LOADING, Truck.UNLOADING]:
				var dock: Building = line.from if state == Truck.LOADING else line.to
				var place: float = route.get_place(state, 0.0 if state == Truck.LOADING else line.get_length(), 60.0)
				var pose: Transform2D = route.get_pose(place)
				check(pose.x.dot(Vector2(dock.get_direction())) > 0.999, "de travers à quai : %s" % str(pair))
				var rear: Vector2 = pose * Vector2(-LineRoute.TRUCK_HALF.x, 0.0)
				check(rear.distance_to(Vector2(dock.cell) + Vector2(dock.get_direction()) * 0.52) < 0.02, "benne loin du quai : %s" % str(pair))
				check(route.get_rolled(place - 0.1) > route.get_rolled(place), "marche arrière : %s" % str(pair))


# File serrée devant un quai : quand le premier s'en va, le suivant manœuvre sans toucher personne, ni les voisins garés.
func test_trucks_of_a_queue_never_touch() -> void:
	_start()
	const STEP: float = 0.1
	var gap: float = _transport.truck_spec.gap / _transport.truck_spec.speed
	for row: int in range(0, _factory.zone.size.y):
		for pair: Array[Vector2i] in _get_pairs(row):
			var line: TransportLine = _make_line(pair[0], pair[1])
			var route: LineRoute = LineRoute.new(line, _factory.zone)
			var arrival: float = line.get_length() / line.spec.speed
			var backing: float = route.get_backing(Truck.UNLOADING)
			var parked: Array[Transform2D] = []
			for side: Vector2i in [Vector2i.UP, Vector2i.DOWN]:
				parked.append(route.get_pose(arrival + backing).translated(side))
			for i: int in roundi(4.0 / STEP):
				var time: float = i * STEP
				var trucks: Array[Transform2D] = parked.duplicate()
				trucks.append(route.get_pose(arrival + backing + _ease(time, INF)))
				trucks.append(route.get_pose(arrival - gap + _ease(time, gap + backing)))
				trucks.append(route.get_pose(arrival - 2.0 * gap + _ease(time, gap)))
				trucks.append(route.get_pose(arrival - 3.0 * gap + _ease(time, gap)))
				for one: int in range(parked.size(), trucks.size()):
					for other: int in one:
						var overlap: Array[PackedVector2Array] = Geometry2D.intersect_polygons(_get_outline(trucks[one], -0.015), _get_outline(trucks[other], -0.015))
						check(overlap.is_empty(), "contact entre %d et %d, %.1f s, %s" % [other, one, time, pair])


# Les chevrons se suivent aussi au raccord de la boucle, devant le quai de départ.
func test_the_trail_closes_without_a_jump() -> void:
	_start()
	const PERIOD: float = 1.5
	var route: LineRoute = LineRoute.new(_make_line(QUARRY_CELL, FACTORY_CELL), _factory.zone)
	var uvs: PackedVector2Array = RoadMesh.build_trail(route, 0.1, 0.04, PERIOD).surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var last: float = 0.0
	for uv: Vector2 in uvs:
		last = maxf(last, uv.y)
	check(absf(last / PERIOD - roundf(last / PERIOD)) < 0.001, "%.3f périodes" % (last / PERIOD))


# Le relief d'une carrière ne monte ni sur la carte, où l'on peut construire, ni sur une route.
func test_the_pit_leaves_the_map_flat() -> void:
	_start()
	var zone: Zone = _factory.zone
	var index: int = zone.site_kinds.find(Zone.QUARRY_KIND)
	var pit: PitMesh = PitMesh.new(zone.sites[index], zone.size, zone.roads)
	var mesh: ArrayMesh = pit.build(null, null)
	check(mesh != null, "du relief autour de la carrière")
	var map: Rect2 = Rect2(-Vector2.ONE * 0.5, zone.size)
	for surface: int in mesh.get_surface_count():
		for point: Vector3 in mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			if map.has_point(Vector2(point.x, point.z)) and point.y > 0.0:
				check(false, "relief sur la carte en %s" % point)
				return


# Une route au coin de la carte se prolonge sans encoche.
func test_a_wide_road_fills_the_corner_of_the_map() -> void:
	var zone: Zone = Zone.load_from_file("res://data/zone_village.json")
	check_equal(zone.errors, [] as Array[String], "carte du village")
	var cells: Dictionary[Vector2i, bool] = TransportView.get_drawn_cells(zone)
	for step: int in range(1, LineRoute.YARD_OVERHANG + 1):
		check(cells.has(zone.size - Vector2i.ONE + Vector2i.ONE * step), "coin prolongé de %d" % step)


# Les abords d'un village restent hors de la carte et des routes. Ses potagers laissent la place à ce que l'on pose.
func test_the_village_surroundings_leave_the_map_free() -> void:
	var zone: Zone = Zone.load_from_file("res://data/zone_village.json")
	_factory = FactorySystem.new(FactoryCatalog.load_from_file(), zone)
	var index: int = zone.site_kinds.find(Zone.VILLAGE_KIND)
	check(index >= 0, "un village sur la carte du chapitre 2")
	var roads: Dictionary[Vector2i, bool] = TransportView.get_drawn_cells(zone)
	var village: VillageSurroundings = VillageSurroundings.new()
	village.setup(_factory, index, roads, null)
	for place: Vector2 in village.get_outer_places():
		check(not Rect2(-Vector2.ONE * 0.5, zone.size).has_point(place), "sur la carte en %s" % place)
		check(not roads.has(Vector2i(place.round())), "sur la route en %s" % place)
	var gardens: Array[Vector2i] = village.get_gardens()
	check(not gardens.is_empty(), "des potagers")
	for cell: Vector2i in gardens:
		check(_factory.get_building_at(cell) == null and zone.get_deposit(cell) == &"", "potager sur une cellule prise en %s" % cell)
	village.clear_garden(gardens[0])
	check(not village.get_gardens().has(gardens[0]), "potager retiré")
	village.free()


# Aucun poteau de la halle ne gêne un quai, et chaque pan de mur borde la carte.
func test_the_hall_leaves_docks_clear() -> void:
	_start()
	var area: Rect2i = _factory.zone.sites[0]
	var hall: HallFrame = HallFrame.new()
	hall.setup(_factory, area, null)
	var dock: Vector3 = Vector3(_to.cell.x, 0.0, _to.cell.y)
	for side: int in 4:
		check(not hall.get_columns(side).is_empty(), "des poteaux du côté %d" % side)
		for place: Transform3D in hall.get_columns(side):
			check(place.origin.distance_to(dock) > 1.0, "poteau contre le quai en %s" % place.origin)
	for side: int in 4:
		for step: int in (area.size.y if side % 2 == 0 else area.size.x):
			check(area.has_point(HallFrame.get_cell(area, side, step)), "cellule %d du côté %d" % [step, side])
			check(not area.has_point(HallFrame.get_cell(area, side, step) + Building.DIRECTIONS[side]), "bord %d du côté %d" % [step, side])
	hall.free()


# Seul le côté tourné vers une caméra basse s'efface ; vue de haut, la halle reste entière.
func test_only_the_side_in_front_of_the_camera_hides_cells() -> void:
	const DOWN_SIDE: int = 1
	var low: Vector3 = Vector3(0.0, sin(deg_to_rad(35.0)), cos(deg_to_rad(35.0)))
	var high: Vector3 = Vector3(0.0, sin(deg_to_rad(75.0)), cos(deg_to_rad(75.0)))
	for side: int in 4:
		check_equal(HallFrame.get_cover(side, low) > HallFrame.COVER_LIMITS.x, side == DOWN_SIDE, "caméra basse, côté %d" % side)
		check(HallFrame.get_cover(side, high) < HallFrame.COVER_LIMITS.y, "caméra haute, côté %d" % side)


# Un relais dans l'usine, un autre dehors : le câble passe entre les poteaux, à toutes les hauteurs du mur.
func test_cables_pass_between_the_posts_of_the_hall() -> void:
	_start()
	var routes: CableRoutes = CableRoutes.new(_factory)
	var posts: PackedVector2Array = HallFrame.find_posts(_factory.zone.sites[0])
	var hits: PackedStringArray = []
	var count: int = 0
	for y: int in _factory.zone.size.y:
		var outside: Vector2i = Vector2i(21, y)
		if _factory.zone.roads.has(outside):
			continue
		var relay: Building = _factory.place(&"relay", outside, 0)
		for x: int in range(14, 18):
			for inside: int in range(maxi(y - 3, 0), mini(y + 4, _factory.zone.size.y)):
				var path: CablePath = routes.find_path_between(&"relay", Vector2i(x, inside), 0, relay)
				var start: Vector2 = Vector2(path.start.x, path.start.z)
				var end: Vector2 = start + Vector2(path.span.x, path.span.z)
				count += 1
				for post: Vector2 in posts:
					# Le poteau fait 0,11 m de large, le câble 0,06.
					var body: PackedVector2Array = Transform2D(0.0, post) * PackedVector2Array([Vector2(-0.087, -0.087), Vector2(0.087, -0.087), Vector2(0.087, 0.087), Vector2(-0.087, 0.087)])
					if not Geometry2D.intersect_polyline_with_polygon([start, end], body).is_empty():
						hits.append("%s > %s" % [Vector2i(x, inside), outside])
		_factory.remove(relay.id)
	check(count > 200, "assez de câbles essayés : %d" % count)
	check_equal(hits.size(), 0, "poteaux traversés : %s" % ", ".join(hits.slice(0, 8)))


# Un camion fait un tour en gardant son allure : il ralentit avant le quai, et deux camions gardent leur écart.
func test_trucks_brake_before_a_stop() -> void:
	var motion: TruckMotion = TruckMotion.new(0.0, 40.0)
	const FRAME: float = 0.02
	var position: float = 0.0
	var fastest_change: float = 0.0
	var last_speed: float = 0.0
	for i: int in 500:
		position = minf(position + 2.5 * FRAME, 15.0)
		motion.advance(position, FRAME)
		fastest_change = maxf(fastest_change, absf(motion.speed - last_speed) / FRAME)
		last_speed = motion.speed
	check(is_equal_approx(motion.place, 15.0), "arrêt au quai")
	check(motion.is_still(), "à l'arrêt")
	check(fastest_change < 2.6, "à-coup : %.2f" % fastest_change)


func _make_line(from: Vector2i, to: Vector2i) -> TransportLine:
	var line: TransportLine = TransportLine.new()
	line.from = _make_dock(from, 2)
	line.to = _make_dock(to, 0)
	line.spec = _transport.truck_spec
	line.road = _transport.find_road(line.from, line.to)
	return line


# La même rangée pour le quai de la carrière, puis pour celui de l'usine.
func _get_pairs(row: int) -> Array[Array]:
	return [[Vector2i(44, row), Vector2i(17, 8)] as Array[Vector2i], [Vector2i(44, 8), Vector2i(17, row)] as Array[Vector2i]]


func _make_routes(row: int) -> Array[LineRoute]:
	var routes: Array[LineRoute] = []
	for pair: Array[Vector2i] in _get_pairs(row):
		routes.append(LineRoute.new(_make_line(pair[0], pair[1]), _factory.zone))
	return routes


# Contour d'un camion vu de dessus.
func _get_outline(pose: Transform2D, margin: float = 0.0) -> PackedVector2Array:
	var half: Vector2 = LineRoute.TRUCK_HALF + Vector2.ONE * margin
	return [pose * half, pose * Vector2(-half.x, half.y), pose * -half, pose * Vector2(half.x, -half.y)]


# Avance `time` secondes après un départ, adoucie comme à l'écran.
func _ease(time: float, limit: float) -> float:
	var motion: TruckMotion = TruckMotion.new(0.0, 1000.0)
	var step: float = 0.05
	for i: int in roundi(time / step):
		motion.advance(minf((i + 1) * step, limit), step)
	return motion.place


func _make_dock(cell: Vector2i, side: int) -> Building:
	var dock: Building = Building.new()
	dock.type = _factory.catalog.types[TransportSystem.DOCK]
	dock.cell = cell
	dock.rotation_steps = side
	return dock


func _get_gap_to_road(place: Vector2) -> float:
	var gap: float = INF
	var near: Vector2i = Vector2i(place.round())
	for x: int in range(-1, 2):
		for y: int in range(-1, 2):
			var cell: Vector2i = near + Vector2i(x, y)
			# Une cour se prolonge hors de la carte.
			var inside: Vector2i = Vector2i(cell.x, clampi(cell.y, 0, _factory.zone.size.y - 1))
			if _factory.zone.roads.has(inside) and absi(cell.y - inside.y) <= LineRoute.YARD_OVERHANG:
				var away: Vector2 = ((place - Vector2(cell)).abs() - Vector2.ONE / 2.0).max(Vector2.ZERO)
				gap = minf(gap, away.length())
	return gap
