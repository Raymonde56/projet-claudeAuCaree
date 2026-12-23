extends TestCase


func test_project_file_is_valid() -> void:
	var config: SimulationConfig = SimulationConfig.load_from_file()
	check_equal(config.errors.size(), 0, "erreurs dans data/simulation.json")
	check_equal(config.ticks_per_second, 10, "ticks par seconde")


func test_values_are_read() -> void:
	var config: SimulationConfig = SimulationConfig.from_text(
			'{"ticks_per_second": 20, "max_ticks_per_frame": 8, "speed_steps": [0, 4]}')
	check_equal(config.errors.size(), 0, "erreurs")
	check_equal(config.ticks_per_second, 20, "ticks par seconde")
	check_equal(config.max_ticks_per_frame, 8, "ticks par image")
	check_equal(config.speed_steps, [0.0, 4.0] as Array[float], "vitesses")


func test_missing_file_falls_back() -> void:
	var config: SimulationConfig = SimulationConfig.load_from_file("res://data/absent.json")
	check_equal(config.errors.size(), 1, "erreurs")
	check_equal(config.ticks_per_second, 10, "valeur de secours")


func test_damaged_files_fall_back() -> void:
	for text: String in ["", "{", "[]", "null", "42"]:
		var config: SimulationConfig = SimulationConfig.from_text(text)
		check_equal(config.errors.size(), 1, "erreurs pour « %s »" % text)
		check_equal(config.ticks_per_second, 10, "valeur de secours pour « %s »" % text)


func test_invalid_values_fall_back() -> void:
	for bad: String in ["0", "-5", "2.5", '"dix"', "null", "true"]:
		var config: SimulationConfig = SimulationConfig.from_text(
				'{"ticks_per_second": %s, "max_ticks_per_frame": 5, "speed_steps": [1]}' % bad)
		check_equal(config.errors.size(), 1, "erreurs pour %s" % bad)
		check_equal(config.ticks_per_second, 10, "valeur de secours pour %s" % bad)


func test_invalid_speeds_fall_back() -> void:
	for bad: String in ["[]", "[1, -1]", '["vite"]', "3"]:
		var config: SimulationConfig = SimulationConfig.from_text(
				'{"ticks_per_second": 10, "max_ticks_per_frame": 5, "speed_steps": %s}' % bad)
		check_equal(config.errors.size(), 1, "erreurs pour %s" % bad)
		check_equal(config.speed_steps.size(), 4, "vitesses de secours pour %s" % bad)
