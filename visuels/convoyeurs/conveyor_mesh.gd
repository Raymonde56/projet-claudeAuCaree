class_name ConveyorMesh
extends RefCounted
## Fabrique le modèle d'un convoyeur, droit ou en virage, le long de ConveyorPath.
## Surface 0 : le tapis. Surface 1 : le châssis (longerons, pieds, rouleaux d'extrémité).

const WIDTH: float = 0.7
## Dessus du tapis : les items y sont posés.
const HEIGHT: float = 0.2
const CURVE_STEPS: int = 8
const BELT_THICKNESS: float = 0.05
const RAIL_WIDTH: float = 0.05
const RAIL_TOP: float = 0.235
const RAIL_BOTTOM: float = 0.09
const CHAMFER: float = 0.012
const LEG_SIZE: float = 0.06
## Avancée des pieds dans la cellule.
const LEG_PLACES: Array[float] = [0.18, 0.82]
const ROLLER_RADIUS: float = 0.055
const ROLLER_SIDES: int = 8


static func build(turn: int, belt_material: Material, frame_material: Material) -> ArrayMesh:
	var belt: SurfaceTool = _begin(belt_material, FactoryMaterials.Id.RUBBER)
	var frame: SurfaceTool = _begin(frame_material, FactoryMaterials.Id.STEEL)
	var steps: int = 1 if turn == 0 else CURVE_STEPS
	for i: int in steps:
		_add_slice(belt, frame, turn, float(i) / steps, float(i + 1) / steps)
	for end: float in [0.0, 1.0]:
		_add_belt_end(belt, turn, end)
		for side: float in [-1.0, 1.0]:
			_add_rail_end(frame, turn, end, side)
	for place: float in LEG_PLACES:
		_add_roller(frame, turn, place)
		for side: float in [-1.0, 1.0]:
			_add_leg(frame, turn, place, side)
	var mesh: ArrayMesh = belt.commit()
	return frame.commit(mesh)


static func _begin(material: Material, id: FactoryMaterials.Id) -> SurfaceTool:
	var builder: SurfaceTool = SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	builder.set_material(material)
	# Valable pour tous les sommets ajoutés ensuite.
	builder.set_uv(FactoryMaterials.get_uv(id))
	return builder


static func _add_slice(belt: SurfaceTool, frame: SurfaceTool, turn: int, from: float, to: float) -> void:
	var half: float = WIDTH / 2.0
	_add_quad(belt, [_get_point(turn, from, -half, HEIGHT), _get_point(turn, to, -half, HEIGHT),
			_get_point(turn, to, half, HEIGHT), _get_point(turn, from, half, HEIGHT)], Vector3.UP)
	for side: float in [-1.0, 1.0]:
		var profile: PackedVector2Array = _get_rail_profile(side)
		var center: Vector2 = Vector2(side * (half + RAIL_WIDTH / 2.0), (RAIL_TOP + RAIL_BOTTOM) / 2.0)
		for i: int in profile.size():
			var a: Vector2 = profile[i]
			var b: Vector2 = profile[(i + 1) % profile.size()]
			var middle: Vector2 = (a + b) / 2.0
			var outward: Vector3 = _get_point(turn, from, middle.x, middle.y) - _get_point(turn, from, center.x, center.y)
			_add_quad(frame, [_get_point(turn, from, a.x, a.y), _get_point(turn, to, a.x, a.y),
					_get_point(turn, to, b.x, b.y), _get_point(turn, from, b.x, b.y)], outward)


# Coupe d'un longeron : (écart au centre du tapis, hauteur), chanfreinée en haut.
static func _get_rail_profile(side: float) -> PackedVector2Array:
	var inner: float = side * WIDTH / 2.0
	var outer: float = side * (WIDTH / 2.0 + RAIL_WIDTH)
	var bevel: float = side * CHAMFER
	return [Vector2(inner, RAIL_BOTTOM), Vector2(inner, RAIL_TOP - CHAMFER), Vector2(inner + bevel, RAIL_TOP),
			Vector2(outer - bevel, RAIL_TOP), Vector2(outer, RAIL_TOP - CHAMFER), Vector2(outer, RAIL_BOTTOM)]


static func _add_rail_end(frame: SurfaceTool, turn: int, end: float, side: float) -> void:
	var inner: float = side * WIDTH / 2.0
	var outer: float = side * (WIDTH / 2.0 + RAIL_WIDTH)
	_add_quad(frame, [_get_point(turn, end, inner, RAIL_TOP), _get_point(turn, end, outer, RAIL_TOP),
			_get_point(turn, end, outer, RAIL_BOTTOM), _get_point(turn, end, inner, RAIL_BOTTOM)], _get_end_normal(turn, end))


static func _add_belt_end(belt: SurfaceTool, turn: int, end: float) -> void:
	var half: float = WIDTH / 2.0
	_add_quad(belt, [_get_point(turn, end, -half, HEIGHT), _get_point(turn, end, half, HEIGHT),
			_get_point(turn, end, half, HEIGHT - BELT_THICKNESS), _get_point(turn, end, -half, HEIGHT - BELT_THICKNESS)],
			_get_end_normal(turn, end))


static func _get_end_normal(turn: int, end: float) -> Vector3:
	var heading: float = ConveyorPath.sample(end, turn).z
	return Vector3(cos(heading), 0.0, sin(heading)) * (1.0 if end > 0.5 else -1.0)


static func _add_leg(frame: SurfaceTool, turn: int, place: float, side: float) -> void:
	var heading: float = ConveyorPath.sample(place, turn).z
	var center: Vector3 = _get_point(turn, place, side * (WIDTH / 2.0 + RAIL_WIDTH / 2.0), 0.0)
	var along: Vector3 = Vector3(cos(heading), 0.0, sin(heading)) * LEG_SIZE / 2.0
	var across: Vector3 = Vector3(-sin(heading), 0.0, cos(heading)) * LEG_SIZE / 2.0
	var corners: Array[Vector3] = [center - along - across, center + along - across, center + along + across, center - along + across]
	for i: int in corners.size():
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i + 1) % corners.size()]
		var top: Vector3 = Vector3.UP * RAIL_BOTTOM
		_add_quad(frame, [a, b, b + top, a + top], (a + b) / 2.0 - center)


# Rouleau sous le tapis : se voit de côté, entre les pieds.
static func _add_roller(frame: SurfaceTool, turn: int, place: float) -> void:
	var half: float = WIDTH / 2.0
	var height: float = HEIGHT - BELT_THICKNESS - ROLLER_RADIUS
	var heading: float = ConveyorPath.sample(place, turn).z
	var along: Vector3 = Vector3(cos(heading), 0.0, sin(heading))
	var left: Vector3 = _get_point(turn, place, -half, height)
	var right: Vector3 = _get_point(turn, place, half, height)
	for i: int in ROLLER_SIDES:
		var a: Vector3 = _get_roller_offset(along, i)
		var b: Vector3 = _get_roller_offset(along, i + 1)
		_add_quad(frame, [left + a, right + a, right + b, left + b], a + b)


static func _get_roller_offset(along: Vector3, index: int) -> Vector3:
	var angle: float = TAU * index / ROLLER_SIDES
	return (along * cos(angle) + Vector3.UP * sin(angle)) * ROLLER_RADIUS


# Point à `offset` mètres du centre du tapis : négatif à gauche du sens de marche, positif à droite.
static func _get_point(turn: int, progress: float, offset: float, height: float) -> Vector3:
	var point: Vector3 = ConveyorPath.sample(progress, turn)
	return Vector3(point.x - sin(point.z) * offset, height, point.y + cos(point.z) * offset)


# Godot montre la face dont les sommets tournent dans le sens horaire : on les inverse au besoin.
static func _add_quad(builder: SurfaceTool, corners: Array[Vector3], outward: Vector3) -> void:
	var normal: Vector3 = (corners[2] - corners[0]).cross(corners[1] - corners[0]).normalized()
	var order: Array[int] = [0, 1, 2, 0, 2, 3]
	if normal.dot(outward) < 0.0:
		normal = -normal
		order.reverse()
	for index: int in order:
		builder.set_normal(normal)
		builder.add_vertex(corners[index])
