class_name RegionModel
extends Node3D
## Maquette de la région, dans son propre monde 3D : relief, autoroute, voie ferrée, lieux et camions. Lit la simulation,
## sans la modifier. Un mètre par unité de la feuille (RegionPlan) : un lieu garde sa vraie taille, ses bâtiments sont grossis.

const GROUND: Shader = preload("res://visuels/region/region_ground.gdshader")
const ROAD_LIFT: float = 0.12
const PAINT_LIFT: float = 0.17
const ROAD_HALF: float = 1.35
const LINE_HALF: float = 0.07
const EDGE_INSET: float = 0.2
const DASH: Vector2 = Vector2(1.5, 1.7)
const BANK_DEPTH: float = 0.5

const TRAIN_SIZE: float = 2.0
const TRAIN_HALF: float = 6.8
const TIE_STEP: float = 0.75
const TIE_SIZE: Vector3 = Vector3(0.28, 0.12, 1.5)
const TIE_TOP: float = 0.12
const RAIL_SIZE: Vector2 = Vector2(0.11, 0.15)
## Voie d'évitement d'une gare : écart avec la voie principale, moitié droite, aiguillage.
const SIDING_GAP: float = 1.9
const SIDING_STRAIGHT: float = 6.7
const SIDING_SWITCH: float = 4.5
const TRAIN_LOAD_SIZE: Vector3 = Vector3(0.5, 0.26, 0.23)
const TRAIN_LOAD_PLACE: Vector3 = Vector3(0.0, 0.3, 0.0)
## La voie à l'abandon est coupée sur cette part de sa longueur.
const RAIL_BREAK: Vector2 = Vector2(0.56, 0.59)
const WAGON_SHARES: PackedFloat32Array = [0.455, 0.5]

const HOUSE_SIZE: float = 2.7
## Un bâtiment de la ville laisse cette place à la rue, mesurée de son centre.
const STREET_ROOM: float = 3.3
const STREET_SHIFTS: PackedFloat32Array = [0.0, 1.5, -1.5, 3.0, -3.0, 4.5, -4.5, 6.0, -6.0, 7.5, -7.5]
const TOWN_EDGE: float = 2.2
const HOUSE_ROOM: float = 3.7
const STREET_END: float = 2.0
const WINDOW_POWER: float = 0.26
const PIT_MACHINES: PackedVector2Array = [Vector2(0.42, 0.56), Vector2(0.62, 0.45), Vector2(0.5, 0.34)]
const PIT_MACHINE_SIZE: float = 2.6
const TREE_SIZES: Vector2 = Vector2(1.5, 2.6)
const TREE_COUNT: int = 420
const RUIN_COUNT: int = 9
const SCATTER_SEED: int = 12
const TRUCK_SIZE: float = 2.3
const LOAD_SIZE: Vector3 = Vector3(0.36, 0.24, 0.19)
const LOAD_PLACE: Vector3 = Vector3(-0.27, 0.27, 0.0)

const MAST_SIZE: float = 2.6
const MAST_STEP: float = 13.0
const MAST_SIDE: float = 3.6
const WIRE_HEIGHT: float = 0.93
const WIRE_SAG: float = 0.9
const WIRE_STEPS: int = 10
const WIRE_HALF: float = 0.045

const FRAME_GROW: float = 1.4
const FRAME_LIFT: float = 0.3
const FRAME_HALF: float = 0.13
const CORNER_LENGTH: float = 3.2
const CORNER_HALF: float = 0.3
const FRAME_IDLE: Color = Color(0.725, 0.741, 0.722, 0.28)

const SMOKE_PLACES: PackedVector3Array = [Vector3(-8.9, 10.6, -7.0), Vector3(-6.9, 8.9, -7.0)]
const SMOKE_COUNT: int = 22
const SMOKE_SECONDS: float = 7.0

var plan: RegionPlan
var terrain: RegionTerrain

var _factory: FactorySystem
var _network: NetworkSystem
var _transport: TransportSystem
## Ce que tient l'IA, propre et éclairé de blanc, et le reste, rouillé sous ses lampes au sodium.
var _held_material: ShaderMaterial = FactoryMaterials.make_fixed_material(1.0)
var _old_material: ShaderMaterial = FactoryMaterials.make_fixed_material(0.0)
var _houses: Dictionary[int, MeshInstance3D] = {}
var _trucks: Dictionary[int, Node3D] = {}
## Voie posée, trains par numéro, et trajet de chaque ligne de train.
var _track: Node3D = Node3D.new()
var _trains: Dictionary[int, TrainModel] = {}
var _routes: Dictionary[int, PackedVector2Array] = {}
var _frames: Array[StandardMaterial3D] = []
var _corners: MeshInstance3D
var _smoke: Array[CPUParticles3D] = []


func setup(region_plan: RegionPlan, factory: FactorySystem, network: NetworkSystem, transport: TransportSystem) -> void:
	plan = region_plan
	_factory = factory
	_network = network
	_transport = transport
	terrain = RegionTerrain.new(plan)
	var ground: ShaderMaterial = ShaderMaterial.new()
	ground.shader = GROUND
	ground.set_shader_parameter("wear_noise", FactoryMaterials.NOISE)
	_add(terrain.build(ground), null)
	var tiled: ShaderMaterial = FactoryMaterials.make_fixed_material(0.35)
	tiled.set_shader_parameter("whole_object", false)
	for road: PackedVector2Array in _join_roads():
		_add(_build_road(_reach_town(road)), tiled)
		_raise_masts(road)
	add_child(_track)
	if not plan.rails.is_empty():
		_lay_rails()
		Events.rail_restored.connect(_lay_rails)
		Events.building_placed.connect(func(_id: int, type: StringName, _cell: Vector2i, _steps: int) -> void:
			if type == TransportSystem.STATION:
				_lay_rails())
		Events.building_removed.connect(func(_id: int, _cause: StringName) -> void: _lay_rails())
	for place: int in plan.places.size():
		_build_place(place)
	_scatter()
	_corners = _add(_build_corners(), _make_glow(FactoryMaterials.AI_SIGNAL))


## À appeler à chaque image où la maquette se voit. `interpolation` : entre deux pas de la simulation.
func refresh(interpolation: float, current: int, hovered: int) -> void:
	_show_trucks(interpolation)
	_show_trains(interpolation)
	for id: int in _houses:
		var is_lit: bool = is_house_lit(_factory.buildings.get(id))
		_houses[id].material_override = _held_material if is_lit else _old_material
	var is_working: bool = _factory.buildings.values().any(func(building: Building) -> bool: return building.is_machine() and _network.is_online(building))
	for smoke: CPUParticles3D in _smoke:
		smoke.emitting = is_working
	for place: int in _frames.size():
		_frames[place].albedo_color = FactoryMaterials.AI_SIGNAL if place == hovered else FRAME_IDLE
	var frame: Rect2 = get_outline(current)
	_corners.position = Vector3(frame.get_center().x, 0.0, frame.get_center().y)
	_corners.mesh = _build_corners(frame.size / 2.0)


## Ce que le lieu occupe sur la maquette : son cadre, et le puits d'une carrière.
func get_outline(place: int) -> Rect2:
	var frame: Rect2 = plan.get_frame(place)
	return frame.merge(terrain.get_pit(place)) if plan.is_quarry(place) else frame


## Lieu à ce point de la maquette, ou -1.
func find_place(point: Vector2, margin: float) -> int:
	for place: int in plan.places.size():
		if get_outline(place).grow(margin).has_point(point):
			return place
	return -1


func get_house_spots() -> PackedVector2Array:
	var spots: PackedVector2Array = []
	for house: MeshInstance3D in _houses.values():
		spots.append(Vector2(house.position.x, house.position.z))
	return spots


## Même règle que VillageSystem : un réseau en surcharge n'éclaire personne.
func is_house_lit(house: Building) -> bool:
	return house != null and _network.is_online(house) and _network.get_energy_ratio() >= 1.0


# --- Lieux ---

func _build_place(place: int) -> void:
	var frame: Rect2 = plan.get_frame(place)
	var center: Vector3 = _to_ground(frame.get_center())
	if plan.is_quarry(place):
		_build_mine(place)
	elif plan.is_village(place):
		_build_town(place)
	else:
		var factory: MeshInstance3D = _add_model(&"region_factory", center, 0.0, 1.0, _held_material)
		factory.set_instance_shader_parameter("power", WINDOW_POWER)
		for chimney: Vector3 in SMOKE_PLACES:
			_smoke.append(_make_smoke(center + chimney))
	var material: StandardMaterial3D = _make_glow(FRAME_IDLE)
	_frames.append(material)
	var outline: Rect2 = get_outline(place).grow(FRAME_GROW)
	var points: PackedVector2Array = [outline.position, Vector2(outline.end.x, outline.position.y), outline.end, Vector2(outline.position.x, outline.end.y), outline.position]
	var builder: SurfaceTool = _begin()
	for i: int in points.size() - 1:
		_add_strip(builder, points[i], points[i + 1], FRAME_HALF, FRAME_LIFT, FRAME_LIFT)
	_add(builder.commit(), material)


func _build_mine(place: int) -> void:
	var frame: Rect2 = plan.get_frame(place)
	var pit: Rect2 = terrain.get_pit(place)
	var yard: Vector2 = frame.position
	var headframe: MeshInstance3D = _add_model(&"region_headframe", _to_ground(yard + Vector2(2.4, 0.4)), -PI / 2.0, 0.86, _old_material)
	headframe.set_instance_shader_parameter("old_lamp", 1.0)
	_add_model(&"quarry_crane", _to_ground(Vector2(pit.end.x + 0.8, pit.position.y + 5.0)), -PI * 0.75, 2.3, _old_material).set_instance_shader_parameter("old_lamp", 1.0)
	# Un tas près du chevalement par gisement encore là, au plus trois.
	for i: int in mini(plan.count_deposits(place), 3):
		_add_model(&"region_heap", _to_ground(yard + Vector2(3.0 + i * 3.6, 13.2 - (i % 2) * 0.8)), i * 2.1, 1.35 - i * 0.2, _old_material)
	var site: Rect2i = plan.get_site(place)
	var machines: int = 0
	for building: Building in _factory.buildings.values():
		if building.is_machine() and site.has_point(building.cell) and machines < PIT_MACHINES.size():
			var spot: Vector2 = pit.position + pit.size * PIT_MACHINES[machines]
			_add_model(&"extractor", _to_ground(spot), machines * 1.3, PIT_MACHINE_SIZE, _held_material).set_instance_shader_parameter("power", 1.0)
			machines += 1


func _build_town(place: int) -> void:
	var site: Rect2i = plan.get_site(place)
	var street: float = plan.places[place].y
	var buildings: Array[Building] = []
	for building: Building in _factory.buildings.values():
		if site.has_point(building.cell) and building.type.id in [VillageSystem.HOUSE, VillageSystem.MARKET]:
			buildings.append(building)
	# D'abord ceux qui ne bougent pas : les autres se placent autour.
	buildings.sort_custom(func(a: Building, b: Building) -> bool:
		return absf(plan.get_spot(place, a.cell).y - street) > absf(plan.get_spot(place, b.cell).y - street))
	var taken: PackedVector2Array = []
	for building: Building in buildings:
		var point: Vector2 = _leave_street(place, plan.get_spot(place, building.cell), taken)
		taken.append(point)
		var spot: Vector3 = _to_ground(point)
		var angle: float = -building.rotation_steps * PI / 2.0
		if building.type.id == VillageSystem.MARKET:
			_add_model(&"market", spot, angle, HOUSE_SIZE * 1.15, _old_material)
			continue
		var house: MeshInstance3D = _add_model(&"house", spot, angle, HOUSE_SIZE, _old_material)
		house.set_instance_shader_parameter("old_lamp", 1.0)
		house.set_instance_shader_parameter("power", 1.0)
		_houses[building.id] = house
	var frame: Rect2 = plan.get_frame(place)
	_add_model(&"water_tower", _to_ground(Vector2(frame.end.x - 2.6, frame.position.y + 2.6)), 0.4, 2.2, _old_material)


# La grand-rue prolonge la route : un bâtiment qui serait dessus va au bord, là où ses voisins laissent de la place.
func _leave_street(place: int, spot: Vector2, taken: PackedVector2Array) -> Vector2:
	var street: float = plan.places[place].y
	if absf(spot.y - street) >= STREET_ROOM:
		return spot
	var best: Vector2 = spot
	var best_room: float = -1.0
	for shift: float in STREET_SHIFTS:
		for side: float in [-1.0, 1.0]:
			var free: Vector2 = Vector2(spot.x + shift, street + side * STREET_ROOM)
			if not plan.get_frame(place).grow(-TOWN_EDGE).has_point(free):
				continue
			var room: float = HOUSE_ROOM
			for other: Vector2 in taken:
				room = minf(room, other.distance_to(free))
			if room > best_room:
				best_room = room
				best = free
	return best


# --- Route, voie ferrée, câbles ---

func _build_road(path: PackedVector2Array) -> ArrayMesh:
	var asphalt: SurfaceTool = ConveyorMesh.begin(null, FactoryMaterials.Id.RUBBER)
	var paint: SurfaceTool = ConveyorMesh.begin(null, FactoryMaterials.Id.ENAMEL)
	var left: PackedVector2Array = _shift(path, -1.0)
	for i: int in path.size() - 1:
		var from: Vector2 = left[i] - path[i]
		var to: Vector2 = left[i + 1] - path[i + 1]
		_add_quad(asphalt, _lift(path[i] + from * ROAD_HALF, ROAD_LIFT), _lift(path[i + 1] + to * ROAD_HALF, ROAD_LIFT),
				_lift(path[i + 1] - to * ROAD_HALF, ROAD_LIFT), _lift(path[i] - from * ROAD_HALF, ROAD_LIFT))
		for side: float in [-1.0, 1.0]:
			# Le talus cache le vide là où le terrain descend.
			_add_quad(asphalt, _lift(path[i] + from * ROAD_HALF * side, ROAD_LIFT), _lift(path[i] + from * (ROAD_HALF + 0.3) * side, -BANK_DEPTH),
					_lift(path[i + 1] + to * (ROAD_HALF + 0.3) * side, -BANK_DEPTH), _lift(path[i + 1] + to * ROAD_HALF * side, ROAD_LIFT))
			var edge: float = side * (ROAD_HALF - EDGE_INSET)
			_add_strip(paint, path[i] + from * edge, path[i + 1] + to * edge, LINE_HALF, PAINT_LIFT, PAINT_LIFT)
	var length: float = RegionPlan.get_length(path)
	var at: float = 0.0
	while at + DASH.x < length:
		_add_strip(paint, RegionPlan.walk(path, at / length).origin, RegionPlan.walk(path, (at + DASH.x) / length).origin, LINE_HALF, PAINT_LIFT, PAINT_LIFT)
		at += DASH.x + DASH.y
	return paint.commit(asphalt.commit())


# Deux routes qui se rejoignent dans un lieu n'en font qu'une : pas de couture au milieu.
func _join_roads() -> Array[PackedVector2Array]:
	var joined: Array[PackedVector2Array] = []
	for road: PackedVector2Array in plan.roads:
		if not joined.is_empty() and joined[-1][-1].is_equal_approx(road[0]):
			joined[-1] = joined[-1] + road.slice(1)
		else:
			joined.append(road.duplicate())
	return joined


# La route traverse la ville au lieu de s'arrêter en son milieu.
func _reach_town(road: PackedVector2Array) -> PackedVector2Array:
	var place: int = plan.find_place(road[-1], 0.0)
	if place < 0 or not plan.is_village(place):
		return road
	var path: PackedVector2Array = road.duplicate()
	while path[-1].x + 1.0 < plan.get_frame(place).end.x - STREET_END:
		path.append(Vector2(path[-1].x + 1.0, plan.places[place].y))
	return path


# À refaire quand la voie est remise en état ou qu'une gare change.
func _lay_rails() -> void:
	for piece: Node in _track.get_children():
		piece.queue_free()
	_routes.clear()
	var is_restored: bool = _transport.is_rail_restored
	var material: Material = _held_material if is_restored else _old_material
	for path: PackedVector2Array in plan.rails:
		_add_track(path, material, path == plan.rails[0] and not is_restored)
	for building: Building in _factory.buildings.values():
		var place: int = plan.find_site_place(building.cell)
		if building.type.id == TransportSystem.STATION and place >= 0 and not plan.has_branch(place):
			_add_track(_find_siding(plan.get_station_spot(place, building.cell)), material, false)
	if is_restored:
		return
	for share: float in WAGON_SHARES:
		var spot: Transform2D = RegionPlan.walk(plan.rails[0], share)
		var wagon: MeshInstance3D = _make_mesh(&"region_wagon", _old_material)
		wagon.transform = Transform3D(Basis(Vector3.UP, -spot.get_rotation()).scaled(Vector3.ONE * 0.95), _lift(spot.origin, TIE_TOP))
		_track.add_child(wagon)


func _add_track(path: PackedVector2Array, material: Material, is_broken: bool) -> void:
	var points: PackedVector3Array = []
	for point: Vector2 in path:
		points.append(_lift(point, TIE_TOP))
	var ties: MultiMeshInstance3D = MultiMeshInstance3D.new()
	ties.multimesh = RailMesh.build_ties(points, TIE_STEP, TIE_SIZE, _transport.is_rail_restored)
	_track.add_child(ties)
	var parts: Array[PackedVector3Array] = [points]
	if is_broken:
		parts = [points.slice(0, int(points.size() * RAIL_BREAK.x)), points.slice(int(points.size() * RAIL_BREAK.y))]
	for part: PackedVector3Array in parts:
		var rails: MeshInstance3D = MeshInstance3D.new()
		rails.mesh = RailMesh.build_rails(part, TrainModel.GAUGE * TRAIN_SIZE, RAIL_SIZE)
		rails.material_override = material
		_track.add_child(rails)


# Voie d'évitement d'une gare, du côté du lieu.
func _find_siding(spot: Vector2) -> PackedVector2Array:
	var main: PackedVector2Array = plan.rails[0]
	var center: int = RegionPlan._find_nearest_index(main, spot)
	var points: PackedVector2Array = []
	var half: int = ceili(SIDING_STRAIGHT + SIDING_SWITCH)
	for i: int in range(maxi(center - half, 0), mini(center + half, main.size() - 1) + 1):
		points.append(main[i] + Vector2.UP * _get_siding_shift(main[i].distance_to(main[center])))
	return points


static func _get_siding_shift(distance: float) -> float:
	return SIDING_GAP * (1.0 - TrainRoute.get_shift(distance, SIDING_STRAIGHT, SIDING_SWITCH))


# --- Trains ---

func _show_trains(interpolation: float) -> void:
	var seen: Dictionary[int, bool] = {}
	for line: TransportLine in _transport.lines:
		if not line.is_rail:
			continue
		if not _routes.has(line.id):
			_routes[line.id] = plan.find_rail_route(line)
		var route: PackedVector2Array = _routes[line.id]
		for train: Truck in line.trucks:
			if train.state == Truck.WAITING or route.size() < 2:
				continue
			seen[train.id] = true
			if not _trains.has(train.id):
				_trains[train.id] = TrainModel.new(_held_material)
				add_child(_trains[train.id])
				for pile: CargoPile in _trains[train.id].piles:
					pile.add_child(_make_load())
			var model: TrainModel = _trains[train.id]
			var length: float = RegionPlan.get_length(route)
			var place: float = fposmod(_get_position(line, train, interpolation), 2.0 * line.get_length()) / line.get_length()
			var reach: float = lerpf(_get_setback(line.from), length - _get_setback(line.to), smoothstep(0.0, 1.0, minf(place, 2.0 - place)))
			model.show_at(_find_rail_point.bind(route, length, line), reach, TRAIN_SIZE)
			for pile: CargoPile in model.piles:
				pile.visible = train.count_cargo() > 0
	for id: int in _trains.keys():
		if not seen.has(id):
			_trains[id].queue_free()
			_trains.erase(id)


# Au bout d'un embranchement, le train entier s'arrête avant le lieu.
func _get_setback(station: Building) -> float:
	return TRAIN_HALF if plan.has_branch(plan.find_site_place(station.cell)) else 0.0


# Au bout du trajet, la voie se prolonge tout droit sous l'autre moitié du train.
func _find_rail_point(reach: float, route: PackedVector2Array, length: float, line: TransportLine) -> Vector3:
	var is_start: bool = reach < length / 2.0
	var point: Vector2 = RegionPlan.walk(route, clampf(reach / length, 0.0, 1.0)).origin
	if not plan.has_branch(plan.find_site_place((line.from if is_start else line.to).cell)):
		# Le long de la voie principale : elle continue derrière la gare, et le train est garé à côté.
		if reach < 0.0 or reach > length:
			point = _follow_main(route[0] if is_start else route[-1], route[1] if is_start else route[-2], -reach if is_start else reach - length)
		point += Vector2.UP * _get_siding_shift(absf(reach) if is_start else absf(length - reach))
	elif reach < 0.0:
		point = route[0] + (route[0] - route[1]).normalized() * -reach
	elif reach > length:
		point = route[-1] + (route[-1] - route[-2]).normalized() * (reach - length)
	return _lift(point, TIE_TOP + RAIL_SIZE.y)


# Point de la voie principale à cette distance de `from`, en s'éloignant de `behind`.
func _follow_main(from: Vector2, behind: Vector2, distance: float) -> Vector2:
	var main: PackedVector2Array = plan.rails[0]
	var index: int = RegionPlan._find_nearest_index(main, from)
	var step: int = 1 if from.x > behind.x else -1
	while distance > 0.0 and index + step >= 0 and index + step < main.size():
		var length: float = main[index].distance_to(main[index + step])
		if distance <= length:
			return main[index].lerp(main[index + step], distance / length)
		distance -= length
		index += step
	return main[index]


func _make_load() -> MeshInstance3D:
	var cargo: MeshInstance3D = _make_mesh(&"region_heap", _old_material)
	cargo.scale = TRAIN_LOAD_SIZE
	cargo.position = TRAIN_LOAD_PLACE
	return cargo


# Les mâts qui portent le courant du noyau, le long de l'autoroute.
func _raise_masts(path: PackedVector2Array) -> void:
	var line: PackedVector2Array = _shift(path, -MAST_SIDE)
	var length: float = RegionPlan.get_length(line)
	var tops: PackedVector3Array = []
	var height: float = ModelLibrary.get_mesh(&"mast").get_aabb().end.y * MAST_SIZE * WIRE_HEIGHT
	var count: int = int(length / MAST_STEP)
	for i: int in range(1, count):
		var place: Transform2D = RegionPlan.walk(line, float(i) / count)
		if plan.find_place(place.origin, FRAME_GROW + 1.0) >= 0:
			continue
		var foot: Vector3 = _to_ground(place.origin)
		_add_model(&"mast", foot, -place.get_rotation(), MAST_SIZE, _held_material).set_instance_shader_parameter("power", 1.0)
		tops.append(foot + Vector3.UP * height)
	var wires: SurfaceTool = ConveyorMesh.begin(null, FactoryMaterials.Id.COPPER)
	for i: int in tops.size() - 1:
		for k: int in WIRE_STEPS:
			_add_wire(wires, _hang(tops[i], tops[i + 1], float(k) / WIRE_STEPS), _hang(tops[i], tops[i + 1], float(k + 1) / WIRE_STEPS))
	if tops.size() > 1:
		_add(wires.commit(), _held_material)


static func _hang(from: Vector3, to: Vector3, share: float) -> Vector3:
	return from.lerp(to, share) + Vector3.DOWN * WIRE_SAG * 4.0 * share * (1.0 - share)


# --- Camions ---

func _show_trucks(interpolation: float) -> void:
	var seen: Dictionary[int, bool] = {}
	for line: TransportLine in _transport.lines:
		if line.is_rail:
			continue
		for truck: Truck in line.trucks:
			var place: Transform2D = plan.find_truck_place(line, _get_position(line, truck, interpolation))
			if truck.state == Truck.WAITING or place == Transform2D.IDENTITY:
				continue
			seen[truck.id] = true
			if not _trucks.has(truck.id):
				_trucks[truck.id] = _make_truck()
			var model: Node3D = _trucks[truck.id]
			model.position = _lift(place * Vector2(0.0, ROAD_HALF / 2.0), ROAD_LIFT)
			model.rotation.y = -place.get_rotation()
			model.get_child(1).visible = truck.count_cargo() > 0
	for id: int in _trucks.keys():
		if not seen.has(id):
			_trucks[id].queue_free()
			_trucks.erase(id)


# La position repart de zéro en fin de tour : pas d'interpolation à rebours.
static func _get_position(line: TransportLine, truck: Truck, interpolation: float) -> float:
	var step: float = truck.position - truck.last_position
	if step < 0.0:
		step += 2.0 * line.get_length()
	return fposmod(truck.last_position + step * interpolation, 2.0 * line.get_length())


func _make_truck() -> Node3D:
	var truck: Node3D = Node3D.new()
	truck.scale = Vector3.ONE * TRUCK_SIZE
	add_child(truck)
	truck.add_child(_make_mesh(TruckModel.TRUCK, _held_material))
	var cargo: MeshInstance3D = _make_mesh(&"region_heap", _old_material)
	cargo.scale = LOAD_SIZE
	cargo.position = LOAD_PLACE
	truck.add_child(cargo)
	for x: float in [TruckModel.FRONT_AXLE, TruckModel.REAR_AXLE]:
		for side: float in [-1.0, 1.0]:
			var wheel: MeshInstance3D = _make_mesh(TruckModel.WHEEL, _held_material)
			wheel.position = Vector3(x, TruckModel.WHEEL_RADIUS, side * TruckModel.WHEEL_SIDE)
			truck.add_child(wheel)
	return truck


# --- Décor ---

func _scatter() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = SCATTER_SEED
	var trees: Array[Transform3D] = []
	var ruins: Array[Transform3D] = []
	var area: Rect2 = Rect2(Vector2.ZERO, RegionPlan.SHEET).grow(26.0)
	while trees.size() < TREE_COUNT or ruins.size() < RUIN_COUNT:
		var point: Vector2 = area.position + Vector2(random.randf(), random.randf()) * area.size
		var is_ruin: bool = trees.size() >= TREE_COUNT
		if not _is_wild(point, 5.0 if is_ruin else 2.6):
			continue
		var size: float = HOUSE_SIZE * 0.75 if is_ruin else random.randf_range(TREE_SIZES.x, TREE_SIZES.y)
		var place: Transform3D = Transform3D(Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * size), _to_ground(point) + Vector3.DOWN * 0.08)
		(ruins if is_ruin else trees).append(place)
	SiteBorders.set_places(SiteBorders.add_copies(self, &"bare_tree", _old_material), trees)
	SiteBorders.set_places(SiteBorders.add_copies(self, &"ruined_house", _old_material), ruins)


func _is_wild(point: Vector2, room: float) -> bool:
	if plan.find_place(point, room) >= 0:
		return false
	for place: int in plan.places.size():
		if plan.is_quarry(place) and terrain.get_pit(place).grow(room).has_point(point):
			return false
	for path: PackedVector2Array in plan.roads + plan.rails:
		for i: int in path.size():
			if path[i].distance_to(point) < room + ROAD_HALF:
				return false
	return true


func _make_smoke(place: Vector3) -> CPUParticles3D:
	var smoke: CPUParticles3D = CPUParticles3D.new()
	smoke.amount = SMOKE_COUNT
	smoke.lifetime = SMOKE_SECONDS
	smoke.preprocess = SMOKE_SECONDS
	smoke.direction = Vector3(0.55, 1.0, -0.1)
	smoke.spread = 7.0
	smoke.gravity = Vector3(0.28, 0.0, 0.0)
	smoke.initial_velocity_min = 1.1
	smoke.initial_velocity_max = 1.5
	smoke.angle_max = 360.0
	smoke.scale_amount_min = 0.8
	smoke.scale_amount_max = 1.2
	var growth: Curve = Curve.new()
	growth.max_value = 4.0
	growth.add_point(Vector2(0.0, 0.7))
	growth.add_point(Vector2(1.0, 3.6))
	smoke.scale_amount_curve = growth
	var fade: Gradient = Gradient.new()
	fade.offsets = [0.0, 0.12, 1.0]
	fade.colors = [Color(0.62, 0.62, 0.59, 0.0), Color(0.62, 0.62, 0.59, 0.34), Color(0.5, 0.51, 0.49, 0.0)]
	smoke.color_ramp = fade
	var puff: QuadMesh = QuadMesh.new()
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	var disc: GradientTexture2D = GradientTexture2D.new()
	disc.fill = GradientTexture2D.FILL_RADIAL
	disc.fill_from = Vector2(0.5, 0.5)
	disc.fill_to = Vector2(1.0, 0.5)
	disc.gradient = Gradient.new()
	disc.gradient.offsets = [0.0, 1.0]
	disc.gradient.colors = [Color.WHITE, Color(1.0, 1.0, 1.0, 0.0)]
	material.albedo_texture = disc
	puff.material = material
	smoke.mesh = puff
	smoke.position = place
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(smoke)
	return smoke


# --- Outils ---

func _to_ground(point: Vector2) -> Vector3:
	return Vector3(point.x, terrain.get_height(point), point.y)


func _lift(point: Vector2, height: float) -> Vector3:
	return Vector3(point.x, terrain.get_height(point) + height, point.y)


func _add(mesh: Mesh, material: Material) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	add_child(instance)
	return instance


func _add_model(model_id: StringName, place: Vector3, angle: float, size: float, material: Material) -> MeshInstance3D:
	var instance: MeshInstance3D = _add(ModelLibrary.get_mesh(model_id), material)
	instance.transform = Transform3D(Basis(Vector3.UP, angle).scaled(Vector3.ONE * size), place)
	return instance


static func _make_mesh(model_id: StringName, material: Material) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = ModelLibrary.get_mesh(model_id)
	instance.material_override = material
	return instance


static func _make_glow(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = color
	return material


static func _begin() -> SurfaceTool:
	var builder: SurfaceTool = SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	return builder


# Quatre équerres autour d'un cadre centré sur l'origine : le lieu où l'on est.
static func _build_corners(half: Vector2 = Vector2.ONE) -> ArrayMesh:
	var builder: SurfaceTool = _begin()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var point: Vector2 = corner * (half + Vector2.ONE * (FRAME_GROW + 0.7))
		for arm: Vector2 in [Vector2(-corner.x, 0.0), Vector2(0.0, -corner.y)]:
			var from: Vector2 = point - arm * CORNER_HALF
			var way: Vector2 = arm * (CORNER_LENGTH + CORNER_HALF)
			var side: Vector2 = arm.orthogonal() * CORNER_HALF
			_add_quad(builder, _flat(from + side), _flat(from + way + side), _flat(from + way - side), _flat(from - side))
	return builder.commit()


static func _flat(point: Vector2) -> Vector3:
	return Vector3(point.x, FRAME_LIFT + 0.05, point.y)


# Bande posée sur le terrain, de `half` de demi-largeur.
func _add_strip(builder: SurfaceTool, from: Vector2, to: Vector2, half: float, lift_from: float, lift_to: float) -> void:
	var side: Vector2 = (to - from).normalized().orthogonal() * half
	_add_quad(builder, _lift(from + side, lift_from), _lift(to + side, lift_to), _lift(to - side, lift_to), _lift(from - side, lift_from))


static func _add_wire(builder: SurfaceTool, from: Vector3, to: Vector3) -> void:
	var side: Vector3 = (to - from).cross(Vector3.UP).normalized() * WIRE_HALF
	for across: Vector3 in [side, Vector3.UP * WIRE_HALF]:
		_add_quad(builder, from + across, to + across, to - across, from - across)
		_add_quad(builder, from - across, to - across, to + across, from + across)


# Toujours la face vers le ciel pour une surface à plat.
static func _add_quad(builder: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var normal: Vector3 = (c - a).cross(b - a).normalized()
	var points: Array[Vector3] = [a, b, c, a, c, d]
	if normal.y < -0.001:
		normal = -normal
		points = [a, c, b, a, d, c]
	builder.set_normal(normal)
	for point: Vector3 in points:
		builder.add_vertex(point)


static func _shift(path: PackedVector2Array, offset: float) -> PackedVector2Array:
	var moved: PackedVector2Array = []
	for i: int in path.size():
		var way: Vector2 = path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]
		moved.append(path[i] - way.orthogonal().normalized() * offset)
	return moved
