extends Node3D
## Caméra orbitale du jeu : relie les actions InputMap à OrbitMotion et place la caméra.
## Attend un enfant Camera3D nommé « Camera ».

## Au-delà, une image très longue (chargement) ne fait pas bondir la caméra.
const MAX_DELTA: float = 0.1

@export var feel: CameraFeel

var _motion: OrbitMotion

@onready var _camera: Camera3D = $Camera


## `bounds` : rectangle du sol (x, z) que le centre de la vue ne quitte pas.
func setup(center: Vector3, bounds: Rect2) -> void:
	_motion = OrbitMotion.new(feel, _to_ground(center), bounds)
	_place_camera()


## Approche la caméra d'une machine.
func focus_on(point: Vector3) -> void:
	_motion.focus_on(_to_ground(point))


## Montre un site entier, vu à `distance` mètres.
func look_at_place(point: Vector3, distance: float) -> void:
	_motion.look_at_place(_to_ground(point), distance)


## Change de lieu d'un coup. `bounds` : là où le centre de la vue reste désormais.
func jump_to(point: Vector3, distance: float, bounds: Rect2) -> void:
	_motion.jump_to(_to_ground(point), distance, bounds)
	_place_camera()


## Point du sol sous le curseur, ou Vector3.INF si le curseur est au-dessus de l'horizon.
func get_ground_point() -> Vector3:
	var mouse: Vector2 = get_viewport().get_mouse_position()
	var hit: Variant = Plane.PLANE_XZ.intersects_ray(_camera.project_ray_origin(mouse), _camera.project_ray_normal(mouse))
	return hit if hit is Vector3 else Vector3.INF


func _process(delta: float) -> void:
	if _motion == null:
		return
	# Relu à chaque image : un bouton relâché hors de la fenêtre ne laisse pas la caméra accrochée.
	_motion.dragging_pan = _motion.dragging_pan and Input.is_action_pressed("camera_drag_pan")
	_motion.dragging_orbit = _motion.dragging_orbit and Input.is_action_pressed("camera_drag_orbit")
	var move: Vector2 = Input.get_vector("camera_left", "camera_right", "camera_forward", "camera_back")
	var turn: Vector2 = Vector2(
			Input.get_axis("camera_rotate_left", "camera_rotate_right"),
			Input.get_axis("camera_tilt_down", "camera_tilt_up"))
	_motion.advance(minf(delta, MAX_DELTA), move, turn)
	_place_camera()


func _unhandled_input(event: InputEvent) -> void:
	if _motion == null:
		return
	if event is InputEventMouseMotion:
		_drag((event as InputEventMouseMotion).relative)
	# Correspondance exacte : par défaut, l'orbite et le déplacement partagent le bouton du milieu.
	elif event.is_action_pressed("camera_drag_pan", false, true):
		_motion.dragging_pan = true
	elif event.is_action_pressed("camera_drag_orbit", false, true):
		_motion.dragging_orbit = true
	elif event.is_action_pressed("camera_zoom_in"):
		_zoom(1.0)
	elif event.is_action_pressed("camera_zoom_out"):
		_zoom(-1.0)


func _drag(pixels: Vector2) -> void:
	var height: float = get_viewport().get_visible_rect().size.y
	if _motion.dragging_orbit:
		_motion.drag_orbit(Vector2(-pixels.x, pixels.y) / height * feel.drag_turn)
	if _motion.dragging_pan:
		# Taille au sol d'un pixel au centre de l'écran : le sol reste collé au curseur.
		var meters: Vector2 = pixels * 2.0 * _motion.get_distance() * tan(deg_to_rad(_camera.fov) / 2.0) / height
		_motion.drag_pan(Vector2(-meters.x, -meters.y / sin(_motion.get_pitch())))


func _zoom(steps: float) -> void:
	var point: Vector3 = get_ground_point()
	_motion.zoom(steps, _to_ground(point) if point.is_finite() else _motion.get_pivot())


func _place_camera() -> void:
	var pivot: Vector2 = _motion.get_pivot()
	position = Vector3(pivot.x, 0.0, pivot.y)
	rotation.y = _motion.get_yaw()
	var pitch: float = -_motion.get_pitch()
	_camera.rotation.x = pitch
	_camera.position = Basis(Vector3.RIGHT, pitch) * Vector3(0.0, 0.0, _motion.get_distance())


func _to_ground(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)
