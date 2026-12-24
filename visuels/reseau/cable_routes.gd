class_name CableRoutes
extends RefCounted
## Choisit les bornes et le tracé de chaque câble : il part du coin du bâtiment tourné vers son but, évite les
## machines voisines, et enjambe celles qu'il ne peut pas éviter. Lit la simulation, sans la modifier.

## Hauteur de toutes les bornes, celle des bras du relais.
const HEIGHT: float = 0.75
## Place d'une borne sur le socle, au coin (x, z) du bâtiment, avant rotation. Relevé sur les modèles.
const CORNERS: Dictionary[StringName, Vector2] = {
	&"core": Vector2(0.34, 0.34),
	&"generator": Vector2(0.42, 0.35),
	&"pylon": Vector2(0.3, 0.3),
	&"counter": Vector2(0.285, 0.285),
	&"timer": Vector2(0.285, 0.285),
	&"extractor": Vector2(0.41, 0.4),
	&"smelter": Vector2(0.41, 0.4),
	&"drill": Vector2(0.43, 0.41),
	&"assembler": Vector2(0.43, 0.43),
	&"workshop": Vector2(0.45, 0.44),
	&"wire_mill": Vector2(0.43, 0.43),
	&"winder": Vector2(0.43, 0.43),
	&"arm_line": Vector2(0.43, 0.43),
	&"sand_pit": Vector2(0.43, 0.43),
	&"glass_furnace": Vector2(0.43, 0.43),
	&"dock": Vector2(0.42, 0.42),
	&"station": Vector2(0.42, 0.42),
	&"hall": Vector2(0.48, 0.45),
	&"house": Vector2(0.39, 0.45),
	&"mast": Vector2(0.3, 0.3),
	&"dam": Vector2(0.48, 0.48),
}
const DEFAULT_CORNER: Vector2 = Vector2(0.42, 0.42)
## Bâtiments dont le modèle porte déjà quatre bras, un par côté : distance du centre au bout du bras.
const ARMS: Dictionary[StringName, float] = {&"relay": 0.2, &"floodlight": 0.2}
## Emprise (x, z) des modèles qui débordent de leurs bornes, ou qui n'en ont pas, vue par les câbles des autres.
const BODIES: Dictionary[StringName, Vector2] = {
	&"house": Vector2(0.43, 0.48),
	&"hall": Vector2(0.51, 0.49),
	&"workshop": Vector2(0.51, 0.48),
	&"market": Vector2(0.51, 0.51),
	&"delivery": Vector2(0.51, 0.51),
	&"barracks": Vector2(0.51, 0.51),
	&"dam": Vector2(0.52, 0.52),
	&"mast": Vector2(0.3, 0.48),
	&"smelter": Vector2(0.4, 0.39),
	&"office": Vector2(0.5, 0.48),
	&"water_tower": Vector2(0.48, 0.48),
	&"school": Vector2(0.51, 0.5),
	&"turbine_hall": Vector2(0.52, 0.5),
	&"hospital": Vector2(0.52, 0.5),
	&"refuge": Vector2(0.52, 0.5),
	&"glasshouse": Vector2(0.52, 0.5),
}
## Hauteur des modèles, pour passer au-dessus.
const TOPS: Dictionary[StringName, float] = {
	&"core": 1.42, &"generator": 0.72, &"pylon": 1.47, &"counter": 0.54, &"timer": 0.52, &"extractor": 1.19,
	&"smelter": 1.35, &"drill": 1.16, &"assembler": 0.88, &"workshop": 0.94, &"hall": 1.45, &"barracks": 1.25,
	&"wire_mill": 0.8, &"winder": 0.87, &"arm_line": 1.12, &"sand_pit": 1.05, &"glass_furnace": 1.3, &"dock": 0.73, &"station": 0.95,
	&"house": 0.95, &"relay": 1.0, &"floodlight": 1.47, &"market": 0.78, &"delivery": 0.91,
	&"mast": 1.84, &"dam": 0.7, &"office": 1.12, &"water_tower": 2.02, &"school": 1.72, &"turbine_hall": 1.05, &"hospital": 1.25, &"refuge": 0.95, &"glasshouse": 1.05,
}
const DEFAULT_TOP: float = 1.2
## Entre le bord d'un volume et ses bornes.
const BODY_INSET: float = 0.04
## Passage laissé aux camions au-dessus d'une route, et pas de la mesure le long du câble.
const TRUCK_TOP: float = 0.55
const ROAD_STEP: float = 0.2
## Recul des appuis depuis le bord de la route, derrière le muret, et place gardée avec les bornes.
const ROADSIDE: float = 0.35
const END_SHARE: float = 0.005
## Vide gardé entre un câble et le toit qu'il enjambe.
const CLEARANCE: float = 0.08
const SIDES: int = 4
## Demi-largeur gardée libre autour d'un poteau de la halle. Son dé de béton, plus large, reste plus bas que les câbles.
const POST_HALF: float = 0.095
## Détour préféré à une traversée, en mètres.
const CROSSING_COST: float = 100.0

## Un tracé déjà calculé, et ce dont il dépend.
class Route:
	var path: CablePath
	var area: Rect2i
	## Numéros des bâtiments tenus ou longés par le câble.
	var buildings: Array[int] = []


var _factory: FactorySystem
var _routes: Dictionary[int, Route] = {}
## Contours des poteaux de la halle.
var _posts: Array[PackedVector2Array] = []


func _init(factory: FactorySystem) -> void:
	_factory = factory
	for index: int in factory.zone.sites.size():
		if factory.zone.site_kinds[index] == Zone.FACTORY_KIND:
			for post: Vector2 in HallFrame.find_posts(factory.zone.sites[index]):
				_posts.append(Transform2D(0.0, post) * _make_outline(Vector2.ONE * POST_HALF, Vector2i.ZERO, 0))
	Events.network_link_added.connect(func(id: int, _from: int, _to: int) -> void: _routes.erase(id))
	Events.network_link_removed.connect(func(id: int) -> void: _routes.erase(id))
	Events.building_placed.connect(func(_id: int, _type: StringName, cell: Vector2i, _steps: int) -> void: _forget_around(cell))
	Events.building_removed.connect(func(id: int, _cause: StringName) -> void: _forget_with(id))
	Events.building_rotated.connect(func(id: int, _steps: int) -> void: _forget_with(id))


## Tracé d'un câble, de `link.from` à `link.to`.
func get_path(link: NetworkLink) -> CablePath:
	if not _routes.has(link.id):
		var route: Route = Route.new()
		route.path = find_path_between(link.from.type.id, link.from.cell, link.from.rotation_steps, link.to)
		route.area = _get_area(link.from.cell, link.to.cell)
		route.buildings = [link.from.id, link.to.id]
		for obstacle: Building in _find_obstacles(link.from.cell, link.to):
			route.buildings.append(obstacle.id)
		_routes[link.id] = route
	return _routes[link.id].path


## Tracé d'un câble dont le départ n'est pas encore construit.
func find_path_between(type_id: StringName, cell: Vector2i, rotation_steps: int, to: Building) -> CablePath:
	var starts: Array[Vector2] = get_terminals(type_id, cell, rotation_steps)
	var ends: Array[Vector2] = get_terminals(to.type.id, to.cell, to.rotation_steps)
	var obstacles: Array[Building] = _find_obstacles(cell, to)
	var own: Array[PackedVector2Array] = [
		_make_outline(_get_inner_corner(type_id), cell, rotation_steps),
		_make_outline(_get_inner_corner(to.type.id), to.cell, to.rotation_steps),
	]
	var best: CablePath = null
	var best_cost: float = INF
	for start: Vector2 in starts:
		for end: Vector2 in ends:
			var cost: float = start.distance_to(end)
			for body: PackedVector2Array in own:
				if _crosses(start, end, body):
					cost += CROSSING_COST * SIDES
			for obstacle: Building in obstacles:
				if _crosses(start, end, _get_body(obstacle)):
					cost += CROSSING_COST
			for post: PackedVector2Array in _posts:
				if _crosses(start, end, post):
					cost += CROSSING_COST * SIDES
			if cost < best_cost:
				best_cost = cost
				best = CablePath.new(Vector3(start.x, HEIGHT, start.y), Vector3(end.x, HEIGHT, end.y))
	_raise(best, obstacles, _factory.zone.roads)
	return best


## Les quatre bornes possibles d'un bâtiment, au sol du plan.
static func get_terminals(type_id: StringName, cell: Vector2i, rotation_steps: int) -> Array[Vector2]:
	var frame: Transform2D = Transform2D(rotation_steps * PI / 2.0, Vector2(cell))
	var result: Array[Vector2] = []
	if ARMS.has(type_id):
		for side: int in SIDES:
			result.append(frame * (Vector2.RIGHT.rotated(side * PI / 2.0) * ARMS[type_id]))
		return result
	var corner: Vector2 = CORNERS.get(type_id, DEFAULT_CORNER)
	for x: float in [corner.x, -corner.x]:
		for z: float in [corner.y, -corner.y]:
			result.append(frame * Vector2(x, z))
	return result


## Vrai si le modèle porte déjà ses isolateurs.
static func has_arms(type_id: StringName) -> bool:
	return ARMS.has(type_id)


static func get_top(type_id: StringName) -> float:
	return TOPS.get(type_id, DEFAULT_TOP)


func _forget_around(cell: Vector2i) -> void:
	for id: int in _routes.keys():
		if _routes[id].area.has_point(cell):
			_routes.erase(id)


func _forget_with(building_id: int) -> void:
	for id: int in _routes.keys():
		if building_id in _routes[id].buildings:
			_routes.erase(id)


# --- Obstacles ---

# Cellules que le câble peut survoler.
static func _get_area(from: Vector2i, to: Vector2i) -> Rect2i:
	return Rect2i(from.min(to), (to - from).abs() + Vector2i.ONE).grow(1)


# Bâtiments hauts dans le rectangle que couvre le câble.
func _find_obstacles(cell: Vector2i, to: Building) -> Array[Building]:
	var result: Array[Building] = []
	var area: Rect2i = _get_area(cell, to.cell)
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			var building: Building = _factory.get_building_at(Vector2i(x, y))
			if building != null and building != to and building.cell != cell and not building.is_conveyor():
				result.append(building)
	return result


# Contour d'un bâtiment, vu par le câble d'un autre.
static func _get_body(building: Building) -> PackedVector2Array:
	var type_id: StringName = building.type.id
	return _make_outline(BODIES.get(type_id, _get_inner_corner(type_id)), building.cell, building.rotation_steps)


# Coin du volume d'un bâtiment, un peu en retrait de ses bornes.
static func _get_inner_corner(type_id: StringName) -> Vector2:
	if ARMS.has(type_id):
		return Vector2.ONE * (ARMS[type_id] - BODY_INSET)
	return CORNERS.get(type_id, DEFAULT_CORNER) - Vector2.ONE * BODY_INSET


static func _make_outline(corner: Vector2, cell: Vector2i, rotation_steps: int) -> PackedVector2Array:
	var outline: PackedVector2Array = [-corner, Vector2(corner.x, -corner.y), corner, Vector2(-corner.x, corner.y)]
	return Transform2D(rotation_steps * PI / 2.0, Vector2(cell)) * outline


static func _crosses(start: Vector2, end: Vector2, body: PackedVector2Array) -> bool:
	return not Geometry2D.intersect_polyline_with_polygon([start, end], body).is_empty()


# Pose deux appuis de part et d'autre des bâtiments et des routes que le câble ne peut pas éviter.
static func _raise(path: CablePath, obstacles: Array[Building], roads: Dictionary[Vector2i, bool]) -> void:
	var start: Vector2 = Vector2(path.start.x, path.start.z)
	var end: Vector2 = start + Vector2(path.span.x, path.span.z)
	var length: float = start.distance_to(end)
	var first: float = 1.0
	var last: float = 0.0
	var top: float = 0.0
	for obstacle: Building in obstacles:
		for piece: PackedVector2Array in Geometry2D.intersect_polyline_with_polygon([start, end], _get_body(obstacle)):
			var height: float = get_top(obstacle.type.id)
			if height + CLEARANCE < HEIGHT - CablePath.SAG_MAX:
				continue
			for point: Vector2 in piece:
				first = minf(first, start.distance_to(point) / length)
				last = maxf(last, start.distance_to(point) / length)
			top = maxf(top, height)
	var steps: int = 0 if roads.is_empty() else ceili(length / ROAD_STEP)
	for step: int in steps + 1:
		var share: float = float(step) / maxi(steps, 1)
		if roads.has(Vector2i(start.lerp(end, share).round())):
			first = minf(first, maxf(share - ROADSIDE / length, END_SHARE))
			last = maxf(last, minf(share + ROADSIDE / length, 1.0 - END_SHARE))
			top = maxf(top, TRUCK_TOP)
	if top > 0.0:
		var sag: float = minf(CablePath.SAG_RATIO * length * (last - first), CablePath.SAG_MAX)
		path.shape = Vector3(first, last, top + CLEARANCE + sag)
