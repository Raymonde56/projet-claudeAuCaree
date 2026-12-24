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

const TIE_STEP: float = 0.85
const TIE_SIZE: Vector3 = Vector3(0.3, 0.12, 1.9)
const RAIL_GAUGE: float = 1.1
const RAIL_SIZE: Vector2 = Vector2(0.12, 0.16)
## Une traverse sur tant manque, et la voie est coupée sur cette part de sa longueur.
const TIE_HOLE: int = 6
const RAIL_BREAK: Vector2 = Vector2(0.55, 0.6)
const WAGON_SHARES: PackedFloat32Array = [0.36, 0.415]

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
var _held_material: ShaderMaterial = _make_material(1.0)
var _old_material: ShaderMaterial = _make_material(0.0)
var _houses: Dictionary[int, MeshInstance3D] = {}
var _trucks: Dictionary[int, Node3D] = {}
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
	var tiled: ShaderMaterial = _make_material(0.35)
	tiled.set_shader_parameter("whole_object", false)
	for road: PackedVector2Array in _join_roads():
		_add(_build_road(_reach_town(road)), tiled)
		_raise_masts(road)
	for rail: PackedVector2Array in plan.rails:
		_lay_rail(rail)
	for place: int in plan.places.size():
		_build_place(place)
	_scatter()
	_corners = _add(_build_corners(), _make_glow(FactoryMaterials.AI_SIGNAL))


## À appeler à chaque image où la maquette se voit. `interpolation` : entre deux pas de la simulation.
func refresh(interpolation: float, current: int, hovered: int) -> void:
	_show_trucks(interpolation)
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


func _lay_rail(path: PackedVector2Array) -> void:
	var length: float = RegionPlan.get_length(path)
	var ties: Array[Transform3D] = []
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = SCATTER_SEED
	for i: int in int(length / TIE_STEP):
		if i % TIE_HOLE == TIE_HOLE - 1:
			continue
		var place: Transform2D = RegionPlan.walk(path, i * TIE_STEP / length)
		ties.append(Transform3D(Basis(Vector3.UP, -place.get_rotation() + random.randf_range(-0.06, 0.06)), _lift(place.origin, 0.06)))
	var box: BoxMesh = BoxMesh.new()
	box.size = TIE_SIZE
	var tie_material: StandardMaterial3D = StandardMaterial3D.new()
	tie_material.albedo_color = FactoryMaterials.TABLE[FactoryMaterials.Id.WOOD][0].darkened(0.35)
	tie_material.roughness = 0.95
	var copies: MultiMesh = MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.mesh = box
	SiteBorders.set_places(copies, ties)
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	instance.multimesh = copies
	instance.material_override = tie_material
	add_child(instance)
	var steel: SurfaceTool = ConveyorMesh.begin(null, FactoryMaterials.Id.STEEL)
	for side: float in [-1.0, 1.0]:
		var line: PackedVector2Array = _shift(path, side * RAIL_GAUGE / 2.0)
		for i: int in line.size() - 1:
			var share: float = float(i) / line.size()
			if share < RAIL_BREAK.x or share > RAIL_BREAK.y:
				_add_strip(steel, line[i], line[i + 1], RAIL_SIZE.x / 2.0, 0.12 + RAIL_SIZE.y, 0.12 + RAIL_SIZE.y)
	_add(steel.commit(), _old_material)
	for share: float in WAGON_SHARES:
		var place: Transform2D = RegionPlan.walk(path, share)
		_add_model(&"region_wagon", _lift(place.origin, 0.1), -place.get_rotation(), 0.95, _old_material)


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


# `control` : 0, échappe à l'IA ; 1, tenu par elle.
static func _make_material(control: float) -> ShaderMaterial:
	var material: ShaderMaterial = FactoryMaterials.make_object_material()
	var pixel: Image = Image.create_empty(1, 1, false, Image.FORMAT_R8)
	pixel.set_pixel(0, 0, Color(control, 0.0, 0.0))
	material.set_shader_parameter("control_map", ImageTexture.create_from_image(pixel))
	return material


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
