extends TestCase
## Questions posées en cours de chapitre : quand elles se posent, ce qu'elles changent, et ce qui en reste plus tard.

const PATH: String = "user://test_dilemmas.json"
const TICK: float = 0.1

var _config: SimulationConfig = SimulationConfig.load_from_file()


func _open_chapter(chapter: int, done: Array[StringName] = [], answers: Dictionary = {}) -> Game:
	var values: Dictionary = Game.new(_config, 3).save_for_next_chapter()
	values["chapter"] = float(chapter)
	for id: StringName in done:
		values["story"]["completed_ticks"][id] = 1.0
	values["story"]["answers"] = answers
	var game: Game = Game.new(_config, 4, true, values)
	check_equal(game.errors, [] as Array[String], "chapitre %d" % chapter)
	return game


func _reload(state: Dictionary) -> Game:
	check(SaveFile.write(state, PATH), "écriture")
	var errors: Array[String] = []
	var values: Dictionary = SaveFile.read(PATH, Game.SAVE_SCHEMA, errors)
	check_equal(errors, [] as Array[String], "lecture")
	SaveFile.remove(PATH)
	var game: Game = Game.new(_config, 5, true, values)
	check_equal(game.errors, [] as Array[String], "reprise")
	return game


func _find_entry(game: Game, id: StringName) -> StoryEntry:
	for entry: StoryEntry in game.story.unlocked:
		if entry.id == id:
			return entry
	return null


func test_a_question_waits_for_its_moment() -> void:
	var game: Game = Game.new(_config, 3)
	check(game.story.get_dilemma() == null, "aucune question au départ")
	check(not game.story.answer(&"take_back"), "pas de réponse sans question")
	game.story.completed_ticks[&"steady_flow"] = 10
	check_equal(game.story.get_dilemma().id, &"gate_worker", "l'ouvrier attend à la grille")
	check(not game.story.answer(&"dismantle_generators"), "réponse d'une autre question refusée")
	check(game.story.answer(&"take_back"), "réponse donnée")
	check(game.story.get_dilemma() == null, "question fermée")
	check(not game.story.answer(&"keep_pace"), "réponse définitive")
	check(_find_entry(game, &"take_back") != null, "la réponse a une suite")


func test_taking_the_worker_back() -> void:
	var game: Game = _open_chapter(1, [&"steady_flow"])
	game.mistrust.scar = 0.0
	game.mistrust.value = 30.0
	var paid: int = game.factory.count_paid_workers()
	var quota: int = game.union.quota
	game.story.answer(&"take_back")
	check_equal(game.mistrust.value, 24.0, "méfiance")
	check_equal(game.factory.count_paid_workers(), paid + 1, "un salaire de plus")
	check_equal(game.union.quota, quota - 1, "le syndicat demande un ouvrier de moins")


func test_keeping_the_pace() -> void:
	var game: Game = _open_chapter(1, [&"steady_flow"])
	var speed: float = game.factory.catalog.operator_speeds[Building.HUMAN]
	var paid: int = game.factory.count_paid_workers()
	game.story.answer(&"keep_pace")
	check(is_equal_approx(game.factory.catalog.operator_speeds[Building.HUMAN], speed * 1.1), "ouvriers plus rapides")
	check_equal(game.factory.count_paid_workers(), paid, "aucun salaire de plus")


func test_only_the_first_strike_lasts_longer() -> void:
	var calm: Game = _open_chapter(3)
	var bitter: Game = _open_chapter(3, [], {"gate_worker": "keep_pace"})
	var lengths: Array[float] = []
	for game: Game in [calm, bitter, bitter]:
		game.union._start_strike()
		lengths.append(game.union.time_left)
	check_equal(lengths[1], lengths[0] + 30.0, "première grève")
	check_equal(lengths[2], lengths[0], "deuxième grève")


func test_old_generators() -> void:
	var game: Game = _open_chapter(2, [&"lit_street"], {"gate_worker": "take_back"})
	check_equal(game.story.get_dilemma().id, &"old_generators", "question du village")
	game.network.update_network()
	var energy: int = game.network.get_energy(game.network.get_core())
	game.story.answer(&"dismantle_generators")
	check_equal(game.network.get_energy(game.network.get_core()), energy + 12, "énergie du noyau")
	var kind: Game = _open_chapter(2, [&"lit_street"], {"gate_worker": "take_back"})
	kind.story.answer(&"leave_generators")
	check_equal(kind.village.fallback_share, 0.5, "pannes moins reprochées")


func test_answers_survive_a_save() -> void:
	var game: Game = _open_chapter(2, [&"steady_flow", &"lit_street"])
	game.mistrust.scar = 0.0
	game.mistrust.value = 30.0
	game.story.answer(&"take_back")
	game.story.answer(&"dismantle_generators")
	var again: Game = _reload(game.save_state())
	check_equal(again.story.answers, game.story.answers, "réponses")
	check(again.story.get_dilemma() == null, "aucune question reposée")
	check_equal(again.mistrust.value, game.mistrust.value, "méfiance comptée une seule fois")
	check_equal(again.factory.gate_keepers, 1, "un seul gardien")
	check_equal(again.network.get_energy(again.network.get_core()), game.network.get_energy(game.network.get_core()), "énergie ajoutée une seule fois")


func test_the_worker_comes_back_in_chapter_three() -> void:
	var names: Dictionary = {"take_back": &"delegate_grateful", "keep_pace": &"delegate_bitter"}
	for answer: String in names:
		var game: Game = _open_chapter(3, [], {"gate_worker": answer})
		for i: int in 20:
			game.simulation.advance(TICK)
		for other: String in names:
			check_equal(_find_entry(game, names[other]) != null, other == answer, "%s après %s" % [names[other], answer])
		game.story._unlock(&"first_agreement")
		var entry: StoryEntry = _find_entry(game, &"first_agreement")
		check_equal(entry.text, entry.variants[StringName(answer)], "accord après %s" % answer)


func test_old_questions_close_after_chapter_three() -> void:
	var done: Array[StringName] = [&"steady_flow", &"lit_street"]
	check(_open_chapter(3, done).story.get_dilemma() != null, "encore posées au chapitre 3")
	check(_open_chapter(4, done).story.get_dilemma() == null, "fermées au chapitre 4")
	var game: Game = _open_chapter(5, done, {"gate_worker": "take_back"})
	check_equal(game.factory.gate_keepers, 1, "les réponses comptent encore")


func test_a_save_from_before_the_questions() -> void:
	var old: Dictionary = _open_chapter(2, [&"steady_flow"]).save_state()
	old["story"].erase("answers")
	check(SaveFile.write(old, PATH), "écriture")
	var text: String = FileAccess.get_file_as_string(PATH)
	var values: Dictionary = JSON.parse_string(text)
	values["version"] = 16
	var file: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(values, "", true, true))
	file.close()
	var errors: Array[String] = []
	var read: Dictionary = SaveFile.read(PATH, Game.SAVE_SCHEMA, errors)
	SaveFile.remove(PATH)
	check_equal(errors, [] as Array[String], "ancienne partie lisible")
	if errors.is_empty():
		check_equal(Game.new(_config, 5, true, read).story.get_dilemma().id, &"gate_worker", "la question peut encore se poser")
