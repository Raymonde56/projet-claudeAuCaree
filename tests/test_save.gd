extends TestCase
## Une partie reprise doit continuer exactement comme si elle n'avait jamais été quittée.

const TICK: float = 0.1
const PRECISION: float = 0.000001
const PATH: String = "user://test_partie.json"

var _config: SimulationConfig = SimulationConfig.load_from_file()


func _run(game: Game, seconds: float) -> void:
	for i: int in roundi(seconds / TICK):
		game.simulation.advance(TICK)


# Usine complète, avec portes, compteur, minuterie, épave et câble coupé.
func _build_factory() -> Game:
	var game: Game = Game.new(_config, 3)
	var factory: FactorySystem = game.factory
	factory.locked.clear()
	factory.credits = 5000
	factory.place(&"relay", Vector2i(7, 2), 0)
	factory.place(&"relay", Vector2i(6, 7), 0)
	factory.place(&"extractor", Vector2i(3, 4), 0)
	factory.place(&"extractor", Vector2i(3, 9), 0)
	_line(factory, Vector2i(4, 4), 5, 0)
	factory.place(&"smelter", Vector2i(9, 4), 0)
	_line(factory, Vector2i(10, 4), 4, 0)
	_line(factory, Vector2i(14, 4), 2, 1)
	_line(factory, Vector2i(14, 6), 7, 0)
	_line(factory, Vector2i(4, 9), 2, 0)
	factory.place(&"gate", Vector2i(6, 9), 0)
	_line(factory, Vector2i(7, 9), 2, 0)
	_line(factory, Vector2i(9, 9), 5, 3)
	_line(factory, Vector2i(6, 10), 2, 1)
	factory.place(&"counter", Vector2i(10, 7), 2)
	factory.place(&"timer", Vector2i(5, 7), 0)
	factory.place(&"floodlight", Vector2i(8, 6), 0)
	factory.place(&"generator", Vector2i(8, 0), 0)
	factory.set_operator(factory.get_building_at(Vector2i(3, 4)).id, Building.ROBOT)
	game.logic.cycle_setting(factory.get_building_at(Vector2i(5, 7)))
	return game


func _line(factory: FactorySystem, from: Vector2i, count: int, rotation_steps: int) -> void:
	for i: int in count:
		factory.place(&"conveyor", from + Building.DIRECTIONS[rotation_steps] * i, rotation_steps)


func _reload(game: Game) -> Game:
	check(SaveFile.write(game.save_state(), PATH), "écriture")
	var errors: Array[String] = []
	var values: Dictionary = SaveFile.read(PATH, Game.SAVE_SCHEMA, errors)
	check_equal(errors, [] as Array[String], "lecture")
	SaveFile.remove(PATH)
	var copy: Game = Game.new(_config, 999, true, values)
	check_equal(copy.errors, [] as Array[String], "reprise")
	return copy


func _dump(game: Game) -> String:
	return JSON.stringify(game.save_state(), "", true, true)


# Première différence lisible entre deux états.
func _check_same(actual: Game, expected: Game, label: String) -> void:
	var a: Dictionary = JSON.parse_string(_dump(actual))
	var b: Dictionary = JSON.parse_string(_dump(expected))
	for key: String in b:
		check(_is_same(a[key], b[key]), "%s : %s diffère\n%s\n%s" % [label, key, a[key], b[key]])


# Un nombre lu dans un fichier JSON peut différer du dernier chiffre : seul cet écart est toléré.
func _is_same(a: Variant, b: Variant) -> bool:
	if typeof(a) != typeof(b):
		return false
	if a is float:
		return absf(a - b) < PRECISION
	if a is Array:
		return a.size() == b.size() and range(a.size()).all(func(i: int) -> bool: return _is_same(a[i], b[i]))
	if a is Dictionary:
		return a.keys() == b.keys() and a.keys().all(func(key: Variant) -> bool: return _is_same(a[key], b[key]))
	return a == b


# Reprend la partie à plusieurs moments : chaque copie doit vivre la même suite.
func _check_resume(game: Game, moments: int, step_seconds: float) -> void:
	for i: int in moments:
		_run(game, step_seconds)
		var copy: Game = _reload(game)
		_check_same(copy, game, "à la reprise %d" % i)
		var twin: Game = _reload(game)
		_run(copy, 40.0)
		_run(twin, 40.0)
		_check_same(copy, twin, "deux reprises %d" % i)
		_run(game, 40.0)
		_check_same(copy, game, "40 s après la reprise %d" % i)
		if not failures.is_empty():
			return


func test_calm_factory_resumes_identically() -> void:
	_check_resume(_build_factory(), 4, 7.3)


func test_threatened_factory_resumes_identically() -> void:
	var game: Game = _build_factory()
	game.mistrust.scar = 90.0
	game.mistrust.value = 95.0
	_check_resume(game, 6, 23.7)


func test_every_visitor_state_is_saved() -> void:
	var game: Game = _build_factory()
	game.mistrust.scar = 70.0
	game.mistrust.value = 90.0
	_run(game, 5.0)
	game.sabotage.send_saboteur(false)
	game.sabotage.send_saboteur(true)
	game.infiltration.send_technician()
	game.blackout.start_blackout()
	_check_resume(game, 3, 6.0)


func test_core_down_is_saved() -> void:
	var game: Game = _build_factory()
	game.infiltration.core_down_left = 8.0
	game.network.set_core_enabled(false)
	_run(game, 1.0)
	var copy: Game = _reload(game)
	check(not copy.network.is_core_enabled(), "noyau toujours arrêté")
	_run(copy, 10.0)
	check(copy.network.is_core_enabled(), "puis il redémarre")


func test_story_progress_is_saved() -> void:
	var game: Game = Game.new(_config, 3)
	game.factory.place(&"relay", Vector2i(7, 2), 0)
	game.factory.place(&"extractor", Vector2i(3, 4), 0)
	_run(game, 2.0)
	game.factory.delivered[&"metal"] = 5
	_run(game, 1.0)
	var copy: Game = _reload(game)
	check_equal(copy.story.get_objective().id, &"first_plates", "objectif")
	check(not copy.factory.locked.has(&"smelter"), "fonderie débloquée")
	check(copy.factory.locked.has(&"generator"), "générateur encore bloqué")
	check_equal(copy.story.unlocked.size(), game.story.unlocked.size(), "textes lus")
	_run(copy, 2.0)
	check_equal(copy.story.unlocked.size(), game.story.unlocked.size(), "aucun texte répété")


func _get_errors(values: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	SaveFile.write(values, PATH)
	var read: Dictionary = SaveFile.read(PATH, Game.SAVE_SCHEMA, errors)
	SaveFile.remove(PATH)
	return errors if not errors.is_empty() else Game.new(_config, 1, true, read).errors


func test_damaged_saves_are_refused() -> void:
	var game: Game = _build_factory()
	_run(game, 12.0)
	check(_get_errors(game.save_state()).is_empty(), "l'originale est lisible")
	var damages: Dictionary[String, Callable] = {
		"partie manquante": func(v: Dictionary) -> void: v.erase("network"),
		"type inconnu": func(v: Dictionary) -> void: v["factory"]["buildings"][3]["type"] = "canon",
		"hors zone": func(v: Dictionary) -> void: v["factory"]["buildings"][3]["cell"] = [90, 2],
		"superposés": func(v: Dictionary) -> void: v["factory"]["buildings"][3]["cell"] = v["factory"]["buildings"][4]["cell"],
		"sans noyau": func(v: Dictionary) -> void: v["factory"]["buildings"].remove_at(0),
		"opérateur": func(v: Dictionary) -> void: v["factory"]["buildings"][4]["operator"] = "chat",
		"item perdu": func(v: Dictionary) -> void: v["factory"]["items"][0]["conveyor"] = 9999,
		"câble": func(v: Dictionary) -> void: v["network"]["links"][0]["to"] = 9999,
		"objectif": func(v: Dictionary) -> void: v["story"]["objective"] = 50,
		"texte": func(v: Dictionary) -> void: v["story"]["unlocked"].append("inconnu"),
	}
	for label: String in damages:
		var values: Dictionary = JSON.parse_string(_dump(game))
		damages[label].call(values)
		var errors: Array[String] = _get_errors(values)
		check(not errors.is_empty(), "refusée : %s" % label)


func test_truncated_file_falls_back_to_the_previous_one() -> void:
	var runner: Node = load("res://gameplay/simulation/simulation_runner.gd").new()
	runner.config = _config
	runner.save_path = PATH
	SaveFile.remove(PATH)
	check(not runner.has_save() and not runner.start_saved(), "rien à reprendre")
	runner.start_new()
	runner.factory.credits = 111
	check(runner.save_game(), "première sauvegarde")
	runner.factory.credits = 222
	check(runner.save_game(), "deuxième sauvegarde")
	var file: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string("{\"version\": 1, \"fact")
	file.close()
	check(runner.start_saved(), "la précédente est reprise")
	check_equal(runner.factory.credits, 111, "crédits de la précédente")
	SaveFile.remove(PATH)
	runner.start_sandbox()
	check(not runner.save_game() and not runner.has_save(), "la salle d'essai n'est pas enregistrée")
	runner.free()


func test_closing_the_window_saves_even_from_a_menu() -> void:
	var runner: Node = load("res://gameplay/simulation/simulation_runner.gd").new()
	runner.config = _config
	runner.save_path = PATH
	SaveFile.remove(PATH)
	runner.start_sandbox()
	runner.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check(not runner.has_save(), "la salle d'essai n'est pas enregistrée")
	runner.start_new()
	runner.running = false
	runner.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check(runner.has_save(), "partie enregistrée, menu ouvert")
	SaveFile.remove(PATH)
	runner.free()


# Le joueur construit et démonte en pause, puis quitte : la reprise doit suivre le même cours.
func test_changes_made_in_pause_are_saved() -> void:
	var game: Game = _build_factory()
	game.mistrust.scar = 90.0
	game.mistrust.value = 95.0
	for i: int in 6:
		_run(game, 9.0)
		var saboteur: Saboteur = game.sabotage.send_saboteur(true)
		_run(game, 1.0)
		if saboteur != null and saboteur.building != null:
			game.factory.remove(saboteur.building.id)
		game.factory.place(&"relay", Vector2i(16 + i, 9), 0)
		var copy: Game = _reload(game)
		_run(copy, 20.0)
		_run(game, 20.0)
		_check_same(copy, game, "pause %d" % i)
		if not failures.is_empty():
			return
