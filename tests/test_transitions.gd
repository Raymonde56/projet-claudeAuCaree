extends TestCase
## Passages animés entre les scènes (rôle B).

const TRANSITION: GDScript = preload("res://visuels/transitions/scene_transition.gd")


func test_action_waits_for_the_dark() -> void:
	var transition: CanvasLayer = TRANSITION.new()
	var calls: Array[float] = []
	transition.leave(func() -> void: calls.append(transition.level), 1.0, true)
	transition.advance(0.5)
	check(is_equal_approx(transition.level, 0.5), "le voile avance avec le temps")
	check(calls.is_empty(), "rien ne change tant que la scène est visible")
	transition.leave(func() -> void: calls.append(-1.0), 1.0)
	transition.advance(0.6)
	for i: int in TRANSITION.DARK_FRAMES:
		transition.advance(0.1)
	check_equal(calls, [1.0] as Array[float], "une seule action, dans le noir complet : un second clic est ignoré")
	check(transition.is_busy(), "le voile attend la scène suivante")
	transition.free()


func test_scene_is_uncovered_at_the_end() -> void:
	var transition: CanvasLayer = TRANSITION.new()
	transition.open()
	check_equal(transition.level, 1.0, "départ dans le noir")
	transition.phase = TRANSITION.Phase.OPENING
	transition.advance(TRANSITION.OPEN_SECONDS / 2.0)
	check(is_equal_approx(transition.level, 0.5), "à moitié découvert")
	transition.advance(TRANSITION.OPEN_SECONDS)
	check(not transition.is_busy() and not transition.visible, "plus aucun voile")
	transition.free()


## La caméra du jeu reprend sans saut : le vol garde le même point visé, plus loin.
func test_flight_keeps_its_target() -> void:
	var basis: Basis = Basis.from_euler(Vector3(-deg_to_rad(54.0), 0.6, 0.0))
	var target: Vector3 = Vector3(7.0, 0.0, 5.0)
	var near: Transform3D = Transform3D(basis, target + basis.z * 24.0)
	var far: Transform3D = FactoryFlight.get_far_place(near, 30.0, 2.0)
	check(is_equal_approx(far.origin.distance_to(target), 48.0), "deux fois plus loin")
	check((far.origin - far.basis.z * 48.0).distance_to(target) < 0.001, "même point visé")
	check(FactoryFlight.get_far_place(near, 54.0, 1.0).is_equal_approx(near), "sans écart, même place")
