class_name FamiliesView
extends Node3D
## Familles de verriers sur la route : elles s'en vont avec leur charrette, et reviennent par le même chemin.
## Lit la simulation, sans la modifier : la maison est déjà vide, ou déjà reprise, quand elles se mettent en marche.

const VILLAGER: StringName = &"villager"
const CART: StringName = &"family_cart"
const WHEEL: StringName = &"cart_wheel"
const SIZE: float = 1.12
const CHILD_SIZE: float = 0.78
## Mesures de la charrette, à l'échelle 1, comme dans assets/modeles/source/verriers.py : de l'essieu aux poings, puis la roue.
const SHAFT: float = 0.5
const WHEEL_RADIUS: float = 0.13
const WHEEL_SIDE: float = 0.2
const LEAVE_SPEED: float = 0.5
## Le retour est plus gai, et la maison ne se rallume qu'à l'arrivée.
const RETURN_SPEED: float = 0.8
## Ils disparaissent dans la brume, au-delà du bord de la carte.
const BEYOND: float = 9.0
const MAX_TROOPS: int = 6
## Marcheurs derrière celui qui tire : retard sur le chemin, écart sur le côté, taille.
const FOLLOWERS: Array[Vector3] = [Vector3(1.25, -0.16, SIZE), Vector3(1.32, 0.17, CHILD_SIZE)]
## Écart gardé avec les opérateurs au poste.
const ROOM: float = 0.24
## Coins du chemin arrondis : chaque passage coupe un quart de chaque tronçon.
const ROUNDINGS: int = 3
const CORNER_CUT: float = 0.25
## Ils grandissent sur ce trajet en passant la porte, et y rapetissent en rentrant.
const DOOR: float = 0.45
## Écart entre le corps et les brancards dans un virage, en radians : au-delà, les mains lâcheraient.
const MAX_TWIST: float = 0.12


## Une famille en route.
class Troop:
	var house_id: int
	var is_leaving: bool
	var route: Curve2D
	var length: float
	## Chemin fait par celui qui tire.
	var distance: float = 0.0
	var puller: FigureWalker
	var followers: Array[FigureWalker] = []
	var cart: Node3D
	var wheels: Array[Node3D] = []
	## Essieu de la charrette, au sol.
	var axle: Vector2


var people: FigureCrowd

var _factory: FactorySystem
var _paths: VisitorPaths
var _operators: OperatorsView
var _material: ShaderMaterial = FactoryMaterials.make_object_material()
var _troops: Array[Troop] = []
var _time: float = 0.0


func setup(factory: FactorySystem, paths: VisitorPaths, operators: OperatorsView, area: AABB) -> void:
	_factory = factory
	_paths = paths
	_operators = operators
	people = FigureCrowd.new(VILLAGER, FigureRig.get_rest_joints(), area)
	add_child(people)
	Events.family_moved.connect(_on_family_moved)


## `game_time` : secondes de jeu.
func refresh(game_time: float) -> void:
	var delta: float = maxf(game_time - _time, 0.0)
	_time = game_time
	people.clock = game_time
	if delta > 0.0:
		for troop: Troop in _troops.duplicate():
			_advance(troop, delta)
	people.commit(game_time)


## Vrai tant que la famille de cette maison est encore sur le chemin du retour.
func is_awaited(house_id: int) -> bool:
	return _troops.any(func(troop: Troop) -> bool: return troop.house_id == house_id and not troop.is_leaving)


func count_troops() -> int:
	return _troops.size()


## Chemin d'une maison à la sortie de la carte, coins arrondis.
func find_route(house: Building) -> PackedVector2Array:
	var door: Vector2i = house.cell + house.get_direction()
	var exit: Vector2i = _find_exit(door)
	var points: PackedVector2Array = [Vector2(house.cell) + Vector2(house.get_direction()) * 0.5, Vector2(door)]
	for cell: Vector2i in _paths.find_path(Vector2(door), exit):
		if Vector2(cell) != points[-1]:
			points.append(Vector2(cell))
	points.append(points[-1] + _operators.get_way_out(points[-1]) * BEYOND)
	for i: int in ROUNDINGS:
		points = _round_corners(points)
	return points


# Le bas-côté de la route la plus proche : on y marche à l'abri des camions. Sans route, le bord le plus proche.
func _find_exit(from: Vector2i) -> Vector2i:
	var zone: Zone = _factory.zone
	var best: Vector2i = from
	var shortest: float = INF
	for y: int in zone.size.y:
		for x: int in [0, zone.size.x - 1]:
			var cell: Vector2i = Vector2i(x, y)
			if zone.roads.has(cell) or not (zone.roads.has(cell + Vector2i.UP) or zone.roads.has(cell + Vector2i.DOWN)):
				continue
			var distance: float = Vector2(from).distance_to(cell)
			if distance < shortest:
				shortest = distance
				best = cell
	if shortest < INF:
		return best
	return _paths.find_path_out(Vector2(from)).back()


static func _round_corners(points: PackedVector2Array) -> PackedVector2Array:
	var rounded: PackedVector2Array = [points[0]]
	for i: int in points.size() - 1:
		rounded.append(points[i].lerp(points[i + 1], CORNER_CUT))
		rounded.append(points[i + 1].lerp(points[i], CORNER_CUT))
	rounded.append(points[-1])
	return rounded


func _on_family_moved(house_id: int, is_leaving: bool) -> void:
	if _troops.size() >= MAX_TROOPS or not _factory.buildings.has(house_id):
		return
	var points: PackedVector2Array = find_route(_factory.buildings[house_id])
	if not is_leaving:
		points.reverse()
	var troop: Troop = Troop.new()
	troop.house_id = house_id
	troop.is_leaving = is_leaving
	troop.route = Curve2D.new()
	for point: Vector2 in points:
		troop.route.add_point(point)
	troop.length = troop.route.get_baked_length()
	var way: Vector2 = (points[1] - points[0]).normalized()
	troop.axle = points[0] - way * _get_tow()
	var tint: float = fposmod(house_id * 0.381966, 1.0)
	var heading: float = FigureWalker.get_heading(way)
	troop.puller = FigureWalker.new(people, people.add(FigureClips.Clip.PULL, 0.0, 0.0, tint), 0.0, points[0], heading)
	# Tête basse en partant ; d'un bon pas au retour.
	var gait: FigureClips.Clip = FigureClips.Clip.TRUDGE if is_leaving else FigureClips.Clip.WALK
	for i: int in FOLLOWERS.size():
		var slot: int = people.add(gait, 0.0, 0.0, fposmod(tint + 0.4 * (i + 1), 1.0))
		troop.followers.append(FigureWalker.new(people, slot, 0.0, points[0], heading))
	_add_cart(troop)
	_troops.append(troop)
	_place(troop, 0.0)


func _add_cart(troop: Troop) -> void:
	troop.cart = _make_mesh(CART)
	add_child(troop.cart)
	for side: float in [-1.0, 1.0]:
		var wheel: Node3D = _make_mesh(WHEEL)
		wheel.position = Vector3(0.0, WHEEL_RADIUS, side * WHEEL_SIDE)
		troop.cart.add_child(wheel)
		troop.wheels.append(wheel)


func _make_mesh(model_id: StringName) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = ModelLibrary.get_mesh(model_id)
	instance.material_override = _material
	return instance


func _advance(troop: Troop, delta: float) -> void:
	troop.distance += (LEAVE_SPEED if troop.is_leaving else RETURN_SPEED) * delta
	if troop.distance >= troop.length + _get_last_delay():
		people.remove(troop.puller.slot)
		for follower: FigureWalker in troop.followers:
			people.remove(follower.slot)
		troop.cart.queue_free()
		_troops.erase(troop)
		return
	_place(troop, delta)


func _place(troop: Troop, delta: float) -> void:
	var footing: Footing = _operators.footing
	# Avant la charrette, qui suit comme une remorque.
	var point: Vector2 = footing.push_away(_get_point(troop, troop.distance), ROOM)
	var before: Vector2 = troop.axle
	var way: Vector2 = (point - troop.axle).normalized()
	if way == Vector2.ZERO:
		way = Vector2.RIGHT.rotated(-troop.puller.heading)
	troop.axle = point - way * _get_tow()
	var behind: float = troop.distance - _get_tow()
	troop.puller.size = maxf(SIZE * _get_share(troop, troop.distance), 0.001)
	var turned: Vector2 = point - troop.puller.point
	var cart_heading: float = FigureWalker.get_heading(way)
	var wanted: float = FigureWalker.get_heading(turned) if turned != Vector2.ZERO else cart_heading
	troop.puller.move_to(point, footing.get_ground(point), delta)
	troop.puller.turn_to(cart_heading + clampf(angle_difference(cart_heading, wanted), -MAX_TWIST, MAX_TWIST))
	_place_cart(troop, cart_heading, footing.get_ground(troop.axle), SIZE * _get_share(troop, behind), before.distance_to(troop.axle))
	for i: int in troop.followers.size():
		var place: float = troop.distance - FOLLOWERS[i].x
		var follower: FigureWalker = troop.followers[i]
		var ahead: Vector2 = _get_point(troop, place + 0.05) - _get_point(troop, place - 0.05)
		var spot: Vector2 = footing.push_away(_get_point(troop, place) + ahead.normalized().orthogonal() * FOLLOWERS[i].y, ROOM)
		follower.size = maxf(FOLLOWERS[i].z * _get_share(troop, place), 0.001)
		follower.move_to(spot, footing.get_ground(spot), delta)


# Les brancards restent dans les poings quand celui qui tire monte sur un tapis.
func _place_cart(troop: Troop, heading: float, ground: float, size: float, step: float) -> void:
	var climb: float = asin(clampf((troop.puller.height - ground) / (SHAFT * SIZE), -0.6, 0.6))
	var turn: Basis = Basis(Vector3.UP, heading) * Basis(Vector3.BACK, climb)
	troop.cart.visible = size > 0.001
	troop.cart.transform = Transform3D(turn.scaled(Vector3.ONE * maxf(size, 0.001)), Vector3(troop.axle.x, ground, troop.axle.y))
	for wheel: Node3D in troop.wheels:
		wheel.rotation.z = fposmod(wheel.rotation.z - step / (WHEEL_RADIUS * SIZE), TAU)


func _get_point(troop: Troop, distance: float) -> Vector2:
	return troop.route.sample_baked(clampf(distance, 0.0, troop.length))


# Taille au passage de la porte : 0 dedans, 1 dehors. L'autre bout du chemin est dans la brume.
func _get_share(troop: Troop, distance: float) -> float:
	var outside: float = distance if troop.is_leaving else troop.length - distance
	return smoothstep(0.0, DOOR, outside)


# De celui qui tire à l'essieu.
static func _get_tow() -> float:
	return (SHAFT - FigureClips.CART_GRIP.x) * SIZE


static func _get_last_delay() -> float:
	return FOLLOWERS.reduce(func(longest: float, follower: Vector3) -> float: return maxf(longest, follower.x), 0.0)
