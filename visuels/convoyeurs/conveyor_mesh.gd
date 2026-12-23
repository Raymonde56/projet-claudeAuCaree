class_name ConveyorMesh
extends RefCounted
## Fabrique le modèle gris d'un convoyeur, droit ou en virage, le long de ConveyorPath.
## Surface 0 : le tapis. Surface 1 : le châssis.

const WIDTH: float = 0.7
const HEIGHT: float = 0.2
const CURVE_STEPS: int = 8


static func build(turn: int, belt_material: Material, frame_material: Material) -> ArrayMesh:
	var belt: SurfaceTool = SurfaceTool.new()
	var frame: SurfaceTool = SurfaceTool.new()
	belt.begin(Mesh.PRIMITIVE_TRIANGLES)
	frame.begin(Mesh.PRIMITIVE_TRIANGLES)
	belt.set_material(belt_material)
	frame.set_material(frame_material)
	var steps: int = 1 if turn == 0 else CURVE_STEPS
	for i: int in steps:
		_add_slice(belt, frame, turn, float(i) / steps, float(i + 1) / steps)
	_add_cap(frame, turn, 0.0, -1.0)
	_add_cap(frame, turn, 1.0, 1.0)
	var mesh: ArrayMesh = belt.commit()
	return frame.commit(mesh)


static func _add_slice(belt: SurfaceTool, frame: SurfaceTool, turn: int, from: float, to: float) -> void:
	var left_from: Vector3 = _get_edge(turn, from, -1.0)
	var right_from: Vector3 = _get_edge(turn, from, 1.0)
	var left_to: Vector3 = _get_edge(turn, to, -1.0)
	var right_to: Vector3 = _get_edge(turn, to, 1.0)
	_add_quad(belt, [left_from, left_to, right_to, right_from], Vector3.UP,
			[Vector2(0, from), Vector2(0, to), Vector2(1, to), Vector2(1, from)])
	_add_wall(frame, left_from, left_to, left_from - right_from)
	_add_wall(frame, right_from, right_to, right_from - left_from)


static func _add_cap(frame: SurfaceTool, turn: int, progress: float, side: float) -> void:
	var heading: float = ConveyorPath.sample(progress, turn).z
	_add_wall(frame, _get_edge(turn, progress, -1.0), _get_edge(turn, progress, 1.0),
			Vector3(cos(heading), 0.0, sin(heading)) * side)


# Bord du tapis : `side` vaut -1 à gauche et 1 à droite du sens de marche.
static func _get_edge(turn: int, progress: float, side: float) -> Vector3:
	var point: Vector3 = ConveyorPath.sample(progress, turn)
	var offset: float = side * WIDTH / 2.0
	return Vector3(point.x - sin(point.z) * offset, HEIGHT, point.y + cos(point.z) * offset)


static func _add_wall(builder: SurfaceTool, from: Vector3, to: Vector3, outward: Vector3) -> void:
	var down: Vector3 = Vector3.DOWN * HEIGHT
	_add_quad(builder, [from, to, to + down, from + down], outward, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])


# Godot montre la face dont les sommets tournent dans le sens horaire : on les inverse au besoin.
static func _add_quad(builder: SurfaceTool, corners: Array[Vector3], outward: Vector3, uvs: Array[Vector2]) -> void:
	var normal: Vector3 = (corners[2] - corners[0]).cross(corners[1] - corners[0]).normalized()
	var order: Array[int] = [0, 1, 2, 0, 2, 3]
	if normal.dot(outward) < 0.0:
		normal = -normal
		order.reverse()
	for index: int in order:
		builder.set_normal(normal)
		builder.set_uv(uvs[index])
		builder.add_vertex(corners[index])
