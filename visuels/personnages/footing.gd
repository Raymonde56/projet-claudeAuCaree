class_name Footing
extends RefCounted
## Où l'on peut poser les pieds : emprise au sol des bâtiments, des gisements et des opérateurs, hauteur des tapis et
## des câbles. Lit la simulation, sans la modifier. Mesures en cellules, relevées sur assets/modeles/source/construire.py.

const PLINTH: float = 0.45
## Demi-largeur au sol des bâtiments plus petits qu'une machine.
const HALF_SIZES: Dictionary[StringName, float] = {&"relay": 0.23, &"floodlight": 0.21, &"counter": 0.31, &"timer": 0.31, &"core": 0.49, &"delivery": 0.49, &"market": 0.5, &"house": 0.5}
const BELT_HALF: float = ConveyorMesh.WIDTH / 2.0 + ConveyorMesh.RAIL_WIDTH
const DEPOSIT_HALF: float = 0.4
## Distance sur laquelle on monte sur un tapis, avant son bord.
const CLIMB: float = 0.2
## Repères le long d'un câble, pour savoir s'il passe au-dessus de quelqu'un.
const CABLE_STEPS: int = 20

## Emprise de chaque opérateur à son poste : machine -> rectangle.
var posts: Dictionary[int, Rect2] = {}
## Pupitre de chaque machine tenue. Il reste là quand l'opérateur fuit.
var desks: Dictionary[int, Vector2] = {}

## Vrai tracé des câbles.
var routes: CableRoutes

var _factory: FactorySystem
var _network: NetworkSystem


func _init(factory: FactorySystem, network: NetworkSystem) -> void:
	_factory = factory
	_network = network
	routes = CableRoutes.new(factory)


## Surface de `area` déjà prise, en cellules carrées. `ignored` : machine dont on ne compte pas le poste.
func get_overlap(area: Rect2, ignored: int = 0) -> float:
	var total: float = 0.0
	var first: Vector2i = Vector2i(area.position.round())
	var last: Vector2i = Vector2i(area.end.round())
	for y: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			total += area.intersection(get_footprint(Vector2i(x, y))).get_area()
	for id: int in posts:
		if id != ignored:
			total += area.intersection(posts[id]).get_area()
	return total


## Ce qui occupe cette cellule : un rectangle vide s'il n'y a rien.
func get_footprint(cell: Vector2i) -> Rect2:
	var center: Vector2 = Vector2(cell)
	var building: Building = _factory.get_building_at(cell)
	if building == null:
		var rocks: bool = _factory.zone.deposits.has(cell) or _factory.zone.silicon_deposits.has(cell)
		return _around(center, DEPOSIT_HALF) if rocks else Rect2(center, Vector2.ZERO)
	if not building.is_conveyor():
		return _around(center, HALF_SIZES.get(building.type.id, PLINTH))
	var belt: Rect2 = _around(center, BELT_HALF).expand(center + Vector2(building.get_exit_direction()) * 0.5)
	for feeder: Building in building.feeders:
		belt = belt.expand(center + Vector2(feeder.cell - cell) * 0.5)
	return belt


## Hauteur du sol pour quelqu'un qui marche : il monte sur un tapis en s'en approchant, puis en redescend.
func get_ground(point: Vector2) -> float:
	var height: float = 0.0
	var first: Vector2i = Vector2i((point - Vector2.ONE * CLIMB).round())
	var last: Vector2i = Vector2i((point + Vector2.ONE * CLIMB).round())
	for y: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			var building: Building = _factory.get_building_at(Vector2i(x, y))
			if building == null or not building.is_conveyor():
				continue
			var belt: Rect2 = get_footprint(building.cell)
			var gap: float = point.distance_to(point.clamp(belt.position, belt.end))
			height = maxf(height, ConveyorMesh.HEIGHT * (1.0 - smoothstep(0.0, CLIMB, gap)))
	return height


## Écarte un marcheur des opérateurs au poste. `room` : distance gardée avec leur emprise.
func push_away(point: Vector2, room: float, ignored: int = 0) -> Vector2:
	for id: int in posts:
		if id == ignored:
			continue
		var area: Rect2 = posts[id]
		var away: Vector2 = point - point.clamp(area.position, area.end)
		if away.length() >= room:
			continue
		if away == Vector2.ZERO:
			away = point - area.get_center()
			point = area.get_center() + away.normalized() * (area.size.length() / 2.0 + room)
		else:
			point += away.normalized() * (room - away.length())
	return point


## Point d'un câble intact, au-dessus du sol. `t` : 0 = `link.from`, 1 = `link.to`.
func get_cable_point(link: NetworkLink, t: float) -> Vector3:
	return routes.get_path(link).get_point(t)


## Vrai si un câble passe à moins de `room` de ce point, plus bas que `height`.
func is_under_cable(point: Vector2, room: float, height: float) -> bool:
	for link: NetworkLink in _network.links.values():
		var path: CablePath = routes.get_path(link)
		var from: Vector2 = Vector2(path.start.x, path.start.z)
		var to: Vector2 = from + Vector2(path.span.x, path.span.z)
		if point.distance_to(Geometry2D.get_closest_point_to_segment(point, from, to)) >= room:
			continue
		for i: int in CABLE_STEPS + 1:
			var place: Vector3 = path.get_point(float(i) / CABLE_STEPS)
			if place.y < height and point.distance_to(Vector2(place.x, place.z)) < room:
				return true
	return false


## Vrai si un pupitre se trouve à moins de `room` du trajet d'un coup.
func has_desk_between(from: Vector2, to: Vector2, room: float) -> bool:
	for desk: Vector2 in desks.values():
		if desk.distance_to(Geometry2D.get_closest_point_to_segment(desk, from, to)) < room:
			return true
	return false


## Vrai si le poteau d'un câble se trouve à moins de `room` du trajet d'un coup.
func has_pole_between(from: Vector2, to: Vector2, room: float) -> bool:
	for link: NetworkLink in _network.links.values():
		for pole: Vector3 in CableTerminals.get_places(link, routes.get_path(link)):
			var foot: Vector2 = Vector2(pole.x, pole.z)
			if foot.distance_to(Geometry2D.get_closest_point_to_segment(foot, from, to)) < room:
				return true
	return false


static func _around(center: Vector2, half: float) -> Rect2:
	return Rect2(center - Vector2.ONE * half, Vector2.ONE * half * 2.0)
