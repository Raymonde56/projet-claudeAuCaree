extends Node3D
## Caméra orbitale provisoire du prototype. La caméra définitive est au rôle B.

const MOVE_SPEED: float = 0.9
const ROTATE_SPEED: float = 1.8
const ZOOM_STEP: float = 1.15
const MIN_DISTANCE: float = 6.0
const MAX_DISTANCE: float = 45.0
const PITCH: float = -0.95
const SMOOTHING: float = 10.0

var _target: Vector3
var _target_yaw: float = 0.0
var _target_distance: float = 24.0
var _distance: float = 24.0

@onready var _camera: Camera3D = $Camera


func setup(center: Vector3) -> void:
	_target = center
	position = center
	_update_camera()


func _process(delta: float) -> void:
	var move: Vector2 = Input.get_vector("camera_left", "camera_right", "camera_forward", "camera_back")
	_target += Vector3(move.x, 0.0, move.y).rotated(Vector3.UP, _target_yaw) * MOVE_SPEED * _distance * delta
	_target_yaw += Input.get_axis("camera_rotate_left", "camera_rotate_right") * ROTATE_SPEED * delta
	var weight: float = 1.0 - exp(-SMOOTHING * delta)
	position = position.lerp(_target, weight)
	rotation.y = lerpf(rotation.y, _target_yaw, weight)
	_distance = lerpf(_distance, _target_distance, weight)
	_update_camera()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("camera_zoom_in"):
		_target_distance = maxf(_target_distance / ZOOM_STEP, MIN_DISTANCE)
	elif event.is_action_pressed("camera_zoom_out"):
		_target_distance = minf(_target_distance * ZOOM_STEP, MAX_DISTANCE)


func _update_camera() -> void:
	_camera.rotation.x = PITCH
	_camera.position = Basis(Vector3.RIGHT, PITCH) * Vector3(0.0, 0.0, _distance)


## Point du sol sous le curseur.
func get_ground_point() -> Vector3:
	var mouse: Vector2 = get_viewport().get_mouse_position()
	var hit: Variant = Plane.PLANE_XZ.intersects_ray(_camera.project_ray_origin(mouse), _camera.project_ray_normal(mouse))
	return hit if hit is Vector3 else Vector3.INF
