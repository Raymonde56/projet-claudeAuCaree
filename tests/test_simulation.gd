extends TestCase


class RecordingSystem extends SimulationSystem:
	var label: String
	var journal: Array[String]

	func _init(system_label: String, shared_journal: Array[String]) -> void:
		label = system_label
		journal = shared_journal

	func step(tick: int, _tick_duration: float) -> void:
		journal.append("%s%d" % [label, tick])


func _make() -> Simulation:
	return Simulation.new(SimulationConfig.new())


func _run(simulation: Simulation, seconds: int, frames_per_second: int) -> void:
	for i: int in seconds * frames_per_second:
		simulation.advance(1.0 / frames_per_second)


func test_tick_count_does_not_depend_on_framerate() -> void:
	for fps: int in [24, 30, 60, 75, 144, 240]:
		var simulation: Simulation = _make()
		_run(simulation, 60, fps)
		check_equal(simulation.tick, 600, "ticks en 60 s à %d images/s" % fps)


func test_pause_stops_ticks() -> void:
	var simulation: Simulation = _make()
	simulation.speed = 0.0
	_run(simulation, 5, 60)
	check_equal(simulation.tick, 0, "ticks en pause")


func test_speed_multiplies_ticks() -> void:
	var simulation: Simulation = _make()
	simulation.speed = 3.0
	_run(simulation, 10, 60)
	check_equal(simulation.tick, 300, "ticks en vitesse x3")


func test_negative_speed_is_a_pause() -> void:
	var simulation: Simulation = _make()
	simulation.speed = -2.0
	check_equal(simulation.speed, 0.0, "vitesse négative")


func test_long_freeze_does_not_snowball() -> void:
	var simulation: Simulation = _make()
	check_equal(simulation.advance(30.0), 5, "ticks après un gel de 30 s")
	check_equal(simulation.advance(0.0), 0, "retard abandonné")


func test_interpolation_stays_between_ticks() -> void:
	var simulation: Simulation = _make()
	simulation.advance(0.05)
	check(is_equal_approx(simulation.get_interpolation(), 0.5), "la moitié d'un tick doit donner 0,5")
	for i: int in 1000:
		simulation.advance(0.0137)
		var value: float = simulation.get_interpolation()
		check(value >= 0.0 and value <= 1.0, "interpolation hors limites : %f" % value)


func test_systems_run_in_order() -> void:
	var journal: Array[String] = []
	var simulation: Simulation = _make()
	simulation.add_system(RecordingSystem.new("a", journal))
	simulation.add_system(RecordingSystem.new("b", journal))
	simulation.advance(0.2)
	check_equal(journal, ["a1", "b1", "a2", "b2"] as Array[String], "ordre des systèmes")


func test_held_systems_wait_while_others_run() -> void:
	var journal: Array[String] = []
	var simulation: Simulation = _make()
	var factory: RecordingSystem = RecordingSystem.new("usine", journal)
	var residents: RecordingSystem = RecordingSystem.new("habitants", journal)
	simulation.add_system(factory)
	simulation.add_system(residents)
	simulation.hold([residents])
	simulation.advance(0.1)
	simulation.hold([])
	simulation.advance(0.1)
	check_equal(journal, ["usine1", "usine2", "habitants2"] as Array[String], "systèmes exécutés")
