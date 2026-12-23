extends TestCase

const CENTER: Vector2 = Vector2(12, 7)
const BOUNDS: Rect2 = Rect2(0, 0, 24, 14)
const RIGHT: Vector2 = Vector2(1, 0)
const FRAME: float = 1.0 / 60.0


func _make() -> OrbitMotion:
	return OrbitMotion.new(CameraFeel.new(), CENTER, BOUNDS)


func _run(motion: OrbitMotion, seconds: float, move: Vector2 = Vector2.ZERO, turn: Vector2 = Vector2.ZERO, fps: int = 60) -> void:
	for i: int in roundi(seconds * fps):
		motion.advance(1.0 / fps, move, turn)


func test_camera_accelerates_then_glides_to_a_stop() -> void:
	var motion: OrbitMotion = _make()
	motion.advance(FRAME, RIGHT, Vector2.ZERO)
	var first_step: float = motion.get_pivot().x - CENTER.x
	_run(motion, 0.2, RIGHT)
	var before: float = motion.get_pivot().x
	motion.advance(FRAME, RIGHT, Vector2.ZERO)
	check(motion.get_pivot().x - before > first_step * 3.0, "la vitesse doit monter progressivement")
	var released: float = motion.get_pivot().x
	_run(motion, 0.1)
	check(motion.get_pivot().x > released + 0.1, "la caméra doit glisser après la commande")
	_run(motion, 3.0)
	var stopped: float = motion.get_pivot().x
	_run(motion, 0.5)
	check(absf(motion.get_pivot().x - stopped) < 0.001, "la caméra doit finir par s'arrêter")


func test_movement_does_not_depend_on_frame_rate() -> void:
	var slow: OrbitMotion = _make()
	var fast: OrbitMotion = _make()
	_run(slow, 0.2, RIGHT, Vector2.ZERO, 30)
	_run(fast, 0.2, RIGHT, Vector2.ZERO, 240)
	check(slow.get_pivot().distance_to(fast.get_pivot()) < 0.001, "écart de %s m" % slow.get_pivot().distance_to(fast.get_pivot()))


func test_movement_follows_the_view() -> void:
	var motion: OrbitMotion = _make()
	motion.dragging_orbit = true
	motion.drag_orbit(Vector2(PI / 2.0, 0.0))
	motion.advance(FRAME, Vector2.ZERO, Vector2.ZERO)
	var expected: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, motion.get_yaw())
	_run(motion, 0.2, RIGHT)
	var moved: Vector2 = (motion.get_pivot() - CENTER).normalized()
	check(moved.distance_to(Vector2(expected.x, expected.z)) < 0.001, "la droite de l'écran donne %s" % moved)


func test_pitch_stays_in_range() -> void:
	var feel: CameraFeel = CameraFeel.new()
	var motion: OrbitMotion = _make()
	_run(motion, 5.0, Vector2.ZERO, Vector2(0, 1))
	check(is_equal_approx(rad_to_deg(motion.get_pitch()), feel.max_pitch_degrees), "inclinaison maximale")
	_run(motion, 5.0, Vector2.ZERO, Vector2(0, -1))
	check(is_equal_approx(rad_to_deg(motion.get_pitch()), feel.min_pitch_degrees), "inclinaison minimale")


func test_zoom_stays_in_range() -> void:
	var feel: CameraFeel = CameraFeel.new()
	var motion: OrbitMotion = _make()
	motion.zoom(100.0, CENTER)
	_run(motion, 3.0)
	check(absf(motion.get_distance() - feel.min_distance) < 0.01, "distance minimale")
	motion.zoom(-100.0, CENTER)
	_run(motion, 3.0)
	check(absf(motion.get_distance() - feel.max_distance) < 0.01, "distance maximale")


func test_zoom_keeps_the_point_under_the_cursor() -> void:
	var motion: OrbitMotion = _make()
	var anchor: Vector2 = Vector2(15, 5)
	var on_screen: Vector2 = (anchor - motion.get_pivot()) / motion.get_distance()
	motion.zoom(3.0, anchor)
	_run(motion, 0.1)
	check((anchor - motion.get_pivot()).distance_to(on_screen * motion.get_distance()) < 0.001, "le point visé a bougé pendant le zoom")
	_run(motion, 2.0)
	check((anchor - motion.get_pivot()).distance_to(on_screen * motion.get_distance()) < 0.001, "le point visé a bougé après le zoom")


func test_view_returns_inside_the_zone() -> void:
	var motion: OrbitMotion = _make()
	_run(motion, 4.0, RIGHT)
	_run(motion, 2.0)
	check(motion.get_pivot().x <= BOUNDS.end.x + 0.01, "le centre de la vue est resté hors de la zone")


func test_focus_reaches_the_machine_and_can_be_interrupted() -> void:
	var feel: CameraFeel = CameraFeel.new()
	var machine: Vector2 = Vector2(3, 4)
	var motion: OrbitMotion = _make()
	motion.focus_on(machine)
	_run(motion, 3.0)
	check(motion.get_pivot().distance_to(machine) < 0.05, "la machine doit être au centre")
	check(absf(motion.get_distance() - feel.focus_distance) < 0.1, "la caméra doit s'être approchée")
	motion = _make()
	motion.focus_on(machine)
	_run(motion, 0.1)
	_run(motion, 0.1, RIGHT)
	_run(motion, 3.0)
	check(motion.get_pivot().distance_to(machine) > 1.0, "un déplacement doit interrompre l'approche")


func test_drag_keeps_momentum_only_if_the_hand_was_moving() -> void:
	var motion: OrbitMotion = _make()
	motion.dragging_pan = true
	for i: int in 12:
		motion.drag_pan(Vector2(0.1, 0.0))
		motion.advance(FRAME, Vector2.ZERO, Vector2.ZERO)
	check(absf(motion.get_pivot().x - CENTER.x - 1.2) < 0.001, "le sol doit suivre la souris exactement")
	motion.dragging_pan = false
	_run(motion, 1.0)
	check(motion.get_pivot().x > CENTER.x + 1.5, "un geste rapide doit garder son élan")
	motion = _make()
	motion.dragging_pan = true
	motion.drag_pan(Vector2(1.2, 0.0))
	_run(motion, 0.5)
	motion.dragging_pan = false
	_run(motion, 1.0)
	check(absf(motion.get_pivot().x - CENTER.x - 1.2) < 0.01, "une main immobile ne doit laisser aucun élan")
