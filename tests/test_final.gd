extends TestCase
## Dernier chapitre : offensive contre le noyau, choix de la fin, puis le jeu entier joué jusqu'aux quatre fins.

const MilitiaTest: GDScript = preload("res://tests/test_militia.gd")
const TICK: float = 0.1
const PATH: String = "user://test_final.json"
const LAST_CHAPTER: float = 7.0

var _config: SimulationConfig = SimulationConfig.load_from_file()
var _game: Game
var _factory: FactorySystem


func _use(game: Game) -> void:
	_game = game
	_factory = game.factory


func _run(seconds: float) -> void:
	for i: int in roundi(seconds / TICK):
		_game.simulation.advance(TICK)


# Dernier chapitre ouvert directement, usine vide.
func _start(mistrust: float) -> void:
	_use(Game.new(_config, 3))
	var values: Dictionary = _game.save_for_next_chapter()
	values["chapter"] = LAST_CHAPTER
	_use(Game.new(_config, 4, true, values))
	check_equal(_game.errors, [] as Array[String], "ouverture")
	_factory.credits = 20000
	_game.mistrust.scar = 0.0
	_game.mistrust.value = mistrust


# Amène l'histoire devant le choix, sans la jouer.
func _reach_decision(mistrust: float) -> void:
	_start(mistrust)
	_game.story._index = _game.story.objectives.size() - 1
	check(_game.story.is_choosing(), "le choix est ouvert")


func _get_open_choices() -> Array[StringName]:
	var ids: Array[StringName] = []
	for choice: StoryChoice in _game.story.choices:
		if _game.story.is_available(choice):
			ids.append(choice.id)
	return ids


func _find_plan() -> void:
	_game.story._unlock(&"journal_plan")


func test_wave_stops_an_undefended_core() -> void:
	_start(10.0)
	for x: int in 6:
		_factory.place(&"smelter", Vector2i(68 + x, 9), 0)
	_game.offensive.start()
	_run(61.0)
	check_equal(_game.militia.squad.size(), 4, "quatre assaillants")
	check_equal(_game.militia.squad.filter(func(man: Militiaman) -> bool: return man.aims_core).size(), 2, "la moitié vise le noyau")
	var was_down: bool = false
	for i: int in 180:
		_run(1.0)
		was_down = was_down or _game.infiltration.is_core_down()
		if _game.offensive.phase == OffensiveSystem.WARNING:
			break
	check(was_down, "le noyau s'est arrêté")
	check_equal(_game.offensive.repelled, 0, "la vague ne compte pas")
	check_equal(_game.offensive.phase, OffensiveSystem.WARNING, "une autre se prépare")


func test_pylons_hold_the_core() -> void:
	_start(10.0)
	for cell: Vector2i in [Vector2i(8, 1), Vector2i(12, 1), Vector2i(10, 3), Vector2i(11, 3)]:
		check(_factory.place(&"pylon", cell, 0) != null, "pylône")
	for cell: Vector2i in [Vector2i(9, 4), Vector2i(12, 3)]:
		_factory.place(&"generator", cell, 0)
	_game.offensive.start()
	_run(200.0)
	check(_game.offensive.repelled >= 1, "vague repoussée")
	check(not _game.infiltration.is_core_down(), "le noyau a tenu")


func test_the_refuge_keeps_people_out_of_the_waves() -> void:
	_start(30.0)
	var size: int = _game.offensive.get_wave_size()
	var work: WorksSystem.Work = _game.works.works[&"refuge"]
	for stage: Dictionary in work.stages:
		for item: StringName in stage:
			for i: int in stage[item]:
				_factory._accept(work.site, null, item, 0)
	check(work.is_finished(), "refuge en service")
	_game.mistrust.value = 30.0
	check_equal(_game.offensive.get_wave_size(), size - 2, "deux de moins")
	_game.offensive._end_wave()
	check_equal(_game.offensive.warning_left, 24.0, "la suivante vient plus tôt")
	var copy: Game = Game.new(_config, 1, true, JSON.parse_string(JSON.stringify(_game.save_state(), "", false, true)))
	check_equal(copy.errors, [] as Array[String], "reprise")
	check_equal(copy.offensive.absent, 2, "effet compté une seule fois")


# Une partie de la version 20, au dernier chapitre, reprend son chapitre et trouve le nouveau chantier.
func test_older_save_finds_the_refuge() -> void:
	for old_index: int in 6:
		_start(10.0)
		var values: Dictionary = JSON.parse_string(JSON.stringify(_game.save_state(), "", false, true))
		values["version"] = 20
		forget_glass_village(values)
		values["story"]["objective"] = float(old_index)
		values["works"]["works"] = values["works"]["works"].filter(func(entry: Dictionary) -> bool: return entry["id"] != "refuge")
		values["factory"]["buildings"] = values["factory"]["buildings"].filter(func(entry: Dictionary) -> bool: return entry["type"] != "refuge")
		var file: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
		file.store_string(JSON.stringify(values, "", false, true))
		file.close()
		var errors: Array[String] = []
		_use(Game.new(_config, 1, true, SaveFile.read(PATH, Game.SAVE_SCHEMA, errors)))
		SaveFile.remove(PATH)
		check_equal(errors + _game.errors, [] as Array[String], "reprise")
		check_equal(_game.story.get_objective().id, &"last_harvest", "le chapitre reprend, ancien rang %d" % old_index)
		check(_game.works.works.has(&"refuge"), "chantier ajouté à une ancienne partie")


func test_fear_brings_more_people() -> void:
	_start(10.0)
	var calm: int = _game.offensive.get_wave_size()
	_game.mistrust.value = 90.0
	check(_game.offensive.get_wave_size() >= calm * 2, "deux fois plus nombreux")


func test_militia_waits_during_the_offensive() -> void:
	_start(90.0)
	_game.offensive.start()
	check(_game.militia.is_mobilized, "caserne mobilisée")
	for i: int in 600:
		_game.militia.step(i, TICK)
	check_equal(_game.militia.phase, MilitiaSystem.WATCH, "aucun assaut de la caserne")


func test_endings_depend_on_the_past() -> void:
	_reach_decision(70.0)
	check_equal(_get_open_choices(), [&"final_domination", &"final_collapse"] as Array[StringName], "méfiance haute")
	_game.mistrust.value = 40.0
	check_equal(_get_open_choices().size(), 2, "sans accord, pas de coexistence")
	_game.union.is_signed = true
	check(&"final_coexistence" in _get_open_choices(), "accord signé")
	_game.mistrust.value = 15.0
	check(not &"final_door" in _get_open_choices(), "la porte reste inconnue sans le plan")
	_find_plan()
	check(&"final_door" in _get_open_choices(), "la porte D")
	_game.mistrust.value = 20.0
	check(not &"final_door" in _get_open_choices(), "fermée à 20 %")
	check(not _game.story.choose(&"final_door"), "choix refusé")


func test_each_ending_can_be_seen_again() -> void:
	_reach_decision(10.0)
	_game.union.is_signed = true
	_find_plan()
	for choice: StoryChoice in _game.story.choices:
		check(_game.story.choose(choice.id), "choix %s" % choice.id)
		_run(1.0)
		check(_game.story.is_finished(), "histoire terminée")
		check_equal(_game.story.unlocked.back().id, choice.id, "texte de la fin")
		check_equal(_game.story.unlocked.back().type, StoryEntry.ENDING, "écran de fin")
		check(_game.story.reconsider(), "retour au choix")
	check(not _game.has_next_chapter(), "dernier chapitre")


func test_offensive_is_saved() -> void:
	_start(50.0)
	_game.offensive.start()
	_run(70.0)
	SaveFile.write(_game.save_state(), PATH)
	var errors: Array[String] = []
	var copy: Game = Game.new(_config, 1, true, SaveFile.read(PATH, Game.SAVE_SCHEMA, errors))
	SaveFile.remove(PATH)
	check_equal(errors + copy.errors, [] as Array[String], "lecture")
	_run(100.0)
	for i: int in 1000:
		copy.simulation.advance(TICK)
	for key: String in ["offensive", "militia"]:
		check_equal(JSON.stringify(copy.save_state()[key]), JSON.stringify(_game.save_state()[key]), "même suite : %s" % key)


func test_whole_game_leads_to_the_door() -> void:
	var play: TestCase = _open_final()
	_factory.credits += 3000
	play._finish_rate(&"last_harvest")
	play._supply_work(&"refuge", 1)
	play._finish(&"refuge_walls")
	play._finish(&"final_orders")
	play._supply_work(&"refuge", 2)
	play._finish(&"refuge_roof")
	# Le noyau n'a plus de branchement libre : un relais de plus porte les pylônes et leur énergie.
	play._place(&"relay", Vector2i(13, 3))
	for cell: Vector2i in [Vector2i(15, 0), Vector2i(17, 0)]:
		play._place(&"generator", cell)
	for cell: Vector2i in [Vector2i(9, 2), Vector2i(11, 2), Vector2i(11, 0)]:
		play._place(&"pylon", cell)
	_run(1.0)
	check_equal(_game.story.get_objective().id, &"refuge_beds", "trois pylônes reliés")
	check(not _game.offensive.is_active(), "l'offensive attend la fin du refuge")
	play._supply_work(&"refuge", 3)
	play._finish(&"refuge_beds")
	play._finish(&"three_waves")
	play._finish(&"lit_region")
	check(_game.story.is_choosing(), "devant le choix")
	play._place(&"relay", Vector2i(74, 18))
	_run(2.0)
	check(_game.story.open_journal(&"journal_plan"), "le plan de la porte est lu")
	# Chaque bras livré inquiète : ce joueur arrête la chaîne avant de se faire oublier.
	_factory.remove(_factory.get_building_at(Vector2i(38, 20)).id)
	for i: int in 60:
		if _game.mistrust.value < 20.0:
			break
		# L'habitude s'arrête à 24 % : seules les commandes tenues et les cadeaux au marché vont plus bas.
		play._repair_everything()
		play._accept_order()
		_run(10.0)
	check(_game.story.choose(&"final_door"), "la porte s'ouvre (méfiance %.0f)" % _game.mistrust.value)
	_run(1.0)
	check_equal(_game.story.unlocked.back().id, &"final_door", "fin secrète")
	check_equal(play.failures, PackedStringArray(), "partie")


# Partie arrivée au bout du chapitre 6, puis dernier chapitre.
func _open_final() -> TestCase:
	var militia: TestCase = MilitiaTest.new()
	var play: TestCase = militia.play_city_chapter()
	check_equal(militia.failures, PackedStringArray(), "chapitre 6")
	_use(Game.new(_config, 10, true, militia._game.save_for_next_chapter()))
	check_equal(_game.errors, [] as Array[String], "ouverture")
	play._game = _game
	play._factory = _factory
	return play


func test_failed_waves_get_smaller() -> void:
	_start(10.0)
	var size: int = _game.offensive.get_wave_size()
	_game.offensive.failures = 1
	check_equal(_game.offensive.get_wave_size(), size - 2, "moins nombreux")
	_game.offensive.failures = 50
	check_equal(_game.offensive.get_wave_size(), 2, "jamais moins de deux")


# Un journal manqué attend toujours à sa place, même plusieurs chapitres plus tard.
func test_missed_journals_can_still_be_found() -> void:
	_start(10.0)
	check(_game.story.hidden_journals.has(&"journal_core"), "journal du chapitre 1")
	_factory.place(&"relay", Vector2i(13, 3), 0)
	_run(1.0)
	check(_game.story.open_journal(&"journal_core"), "retrouvé au dernier chapitre")
