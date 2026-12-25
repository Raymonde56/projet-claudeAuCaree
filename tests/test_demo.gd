extends TestCase
## Démo : le premier chapitre seul, une sauvegarde à part et un bilan de partie juste.

const StoryTest: GDScript = preload("res://tests/test_story.gd")
const PATH: String = "user://test_demo.json"
const REGION_SAVE: String = "user://test_demo_region.json"
const PRESETS_PATH: String = "res://export_presets.cfg"

var _config: SimulationConfig = SimulationConfig.load_from_file()


func _finish_chapter() -> Game:
	var play: TestCase = StoryTest.new()
	play.test_first_zone_can_be_finished()
	check(play.failures.is_empty() and play._game.story.is_finished(), "chapitre 1 terminé : %s" % play.failures)
	return play._game


func test_demo_stops_after_the_first_chapter() -> void:
	var runner: Node = load("res://gameplay/simulation/simulation_runner.gd").new()
	runner.config = _config
	runner.save_path = PATH
	runner._use(_finish_chapter())
	check(runner.has_next_chapter(), "le jeu complet continue")
	runner.is_demo = true
	check(not runner.has_next_chapter() and not runner.open_next_chapter(), "la démo s'arrête")
	check(runner.save_game() and runner.start_saved(), "la partie finie se recharge")
	check(runner.story.is_finished() and not runner.has_next_chapter(), "toujours finie")
	SaveFile.remove(PATH)
	runner.free()


func test_demo_has_its_own_save() -> void:
	check(SaveFile.DEMO_PATH not in [SaveFile.DEFAULT_PATH, SaveFile.FREE_PATH], "fichier à part")
	check(SaveFile.DEMO_FREE_PATH not in [SaveFile.DEFAULT_PATH, SaveFile.FREE_PATH, SaveFile.DEMO_PATH], "région à part")


# La partie préparée de la démo doit rester lisible quand les règles changent, et ses véhicules doivent livrer.
func test_the_region_of_the_demo_is_already_running() -> void:
	var runner: Node = load("res://gameplay/simulation/simulation_runner.gd").new()
	runner.config = _config
	runner.free_save_path = REGION_SAVE
	check(runner.start_demo_region(), "la région s'ouvre")
	check(runner.is_free() and runner.can_save(), "elle s'enregistre comme une partie libre")
	var transport: TransportSystem = runner.transport
	check_equal(transport.lines.filter(func(line: TransportLine) -> bool: return line.is_rail).size(), 1, "un train")
	check(transport.count_trucks() > 1, "des camions")
	var before: int = transport.hauled
	var credits: int = runner.factory.credits
	for i: int in 1200:
		runner.simulation.advance(runner.simulation.tick_duration)
	check(transport.hauled > before + transport.train_spec.capacity, "livré en deux minutes : %d" % (transport.hauled - before))
	check(runner.factory.credits > credits, "elle gagne de l'argent : %d" % (runner.factory.credits - credits))
	check(runner.save_game() and runner.start_free_saved(), "et se reprend")
	SaveFile.remove(REGION_SAVE)
	runner.free()


func test_report_tells_when_each_objective_was_reached() -> void:
	var game: Game = _finish_chapter()
	var last: int = 0
	for objective: Objective in game.story.objectives:
		var tick: int = game.story.completed_ticks.get(objective.id, -1)
		check(tick >= last, "%s atteint après le précédent" % objective.id)
		last = tick
	var report: String = PlayReport.write(game, "1.2.3")
	for objective: Objective in game.story.objectives:
		check(report.contains(objective.title), "bilan : %s" % objective.title)
	check(report.contains("1.2.3") and not report.contains("?  ") and not report.contains("en cours"), "bilan complet :\n%s" % report)


# Au chapitre 2, le bilan garde les temps du premier et n'annonce que l'objectif en cours.
func test_report_covers_every_chapter() -> void:
	var values: Dictionary = _finish_chapter().save_for_next_chapter()
	var game: Game = Game.new(_config, 3, true, values)
	check_equal(game.errors, [] as Array[String], "ouverture")
	var first: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://narration/acte_1.json"))["objectives"]
	var report: String = PlayReport.write(game, "1")
	for id: String in first:
		check(report.contains(first[id]["title"]), "chapitre 1 : %s" % id)
	var last: int = game.story.completed_ticks.values().max()
	check(report.contains("Chapitre 1, %s, %s" % [game.chapters[0].title, PlayReport.format_time(roundi(last * 0.1))]), "durée du chapitre 1 :\n%s" % report)
	check(report.contains("Chapitre 2, %s\n- en cours" % game.chapters[1].title), "chapitre en cours")


func test_report_of_an_unfinished_game_names_the_current_objective() -> void:
	var game: Game = Game.new(_config, 3)
	game.simulation.advance(0.1)
	var report: String = PlayReport.write(game, "1.2.3")
	check(report.contains("en cours : %s (0 / 1)" % game.story.objectives[0].title), report)
	check(not report.contains(game.story.objectives[1].title), "la suite n'est pas dévoilée")
	check_equal(PlayReport.format_time(125), "2 min 05 s", "durée")


func test_a_save_from_before_the_report_still_opens() -> void:
	var values: Dictionary = _finish_chapter().save_state()
	values["story"].erase("completed_ticks")
	SaveFile.write(values, PATH)
	var text: String = FileAccess.get_file_as_string(PATH).replace("\"version\":%d" % SaveFile.VERSION, "\"version\":10")
	var file: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	var errors: Array[String] = []
	var game: Game = Game.new(_config, 1, true, SaveFile.read(PATH, Game.SAVE_SCHEMA, errors))
	check_equal(errors + game.errors, [] as Array[String], "lecture")
	check(PlayReport.write(game, "1").contains("- ? : "), "temps inconnus")
	SaveFile.remove(PATH)


# Les deux exports doivent rester réglés pareil, hors démo.
func test_demo_export_keeps_the_first_chapter() -> void:
	var presets: ConfigFile = ConfigFile.new()
	check_equal(presets.load(PRESETS_PATH), OK, "préréglages")
	check_equal(presets.get_value("preset.1", "custom_features"), Demo.FEATURE, "drapeau de la démo")
	check_equal(presets.get_value("preset.1", "include_filter"), presets.get_value("preset.0", "include_filter"), "données")
	var story: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/story.json"))
	for pattern: String in presets.get_value("preset.1", "exclude_filter").split(", "):
		for ending: Dictionary in story["endings"]:
			check(not ("assets/illustrations/fins/%s.png" % ending["id"]).match(pattern), "%s retirée par %s" % [ending["id"], pattern])
