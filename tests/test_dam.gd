extends TestCase
## Chapitre 4 : contrôles des ingénieurs, rapports falsifiés et mâts, puis le chapitre joué du début à la fin.

const UnionTest: GDScript = preload("res://tests/test_union.gd")
const TICK: float = 0.1
const PATH: String = "user://test_dam.json"
const DAM_CELL: Vector2i = Vector2i(8, 23)

var _config: SimulationConfig = SimulationConfig.load_from_file()
var _game: Game
var _factory: FactorySystem
var _inspection: InspectionSystem
var _results: Array[StringName] = []


func _use(game: Game) -> void:
	_game = game
	_factory = game.factory
	_inspection = game.inspection


# Salle d'essai, centrale reliée, aucune machine. Le critère est toujours la méfiance, facile à régler.
func _start(mistrust: float) -> void:
	_use(Game.new(_config, 3, false))
	check_equal(_game.errors, [] as Array[String], "réglages")
	_factory.credits = 10000
	_link_dam()
	_game.mistrust.scar = 0.0
	_game.mistrust.value = mistrust
	_results.clear()
	Events.inspection_ended.connect(_on_ended)


func _finish_rules() -> void:
	Events.inspection_ended.disconnect(_on_ended)


func _on_ended(_criterion: StringName, result: StringName) -> void:
	_results.append(result)


func _link_dam() -> void:
	for cell: Vector2i in [Vector2i(9, 7), Vector2i(9, 13), Vector2i(9, 19)]:
		check(_factory.place(&"relay", cell, 0) != null, "relais")
	_game.network.update_network()
	check(_inspection.is_active(), "centrale reliée")


# Annonce un contrôle de la méfiance, puis attend sa mesure.
func _announce_calm() -> void:
	_wait_phase(InspectionSystem.NOTICE)
	_inspection.criterion = &"calm"


func _step(seconds: float) -> void:
	for i: int in roundi(seconds / TICK):
		_game.network.update_network()
		_inspection.step(i, TICK)


func _wait_phase(phase: StringName) -> void:
	for i: int in 2000:
		if _inspection.phase == phase:
			return
		_step(TICK)
	check(false, "phase jamais atteinte : %s" % phase)


func _pass_inspections(count: int) -> void:
	for i: int in count:
		_announce_calm()
		_wait_phase(InspectionSystem.REST)


func test_trust_brings_energy_and_speed() -> void:
	_start(20.0)
	var before: int = _game.network.energy_produced
	var credits: int = _factory.credits
	_pass_inspections(2)
	_game.network.update_network()
	check_equal(_results, [InspectionSystem.PASSED, InspectionSystem.PASSED] as Array[StringName], "deux réussites")
	check_equal(_inspection.trust, 2, "confiance")
	check_equal(_game.network.energy_produced - before, 24, "énergie de la centrale")
	check(absf(_factory.tuning - 1.12) < 0.0001, "machines réglées")
	check_equal(_factory.credits - credits, 300, "primes")
	_pass_inspections(3)
	check_equal(_inspection.trust, 3, "confiance au maximum")
	check_equal(_inspection.streak, 5, "série honnête")
	_finish_rules()


func test_tuned_machines_are_faster() -> void:
	_start(20.0)
	var smelter: Building = _factory.place(&"smelter", Vector2i(12, 7), 0)
	smelter.network_speed = 1.0
	smelter.stock_in[&"metal"] = 4
	_factory.tuning = 1.5
	_factory.step(1, TICK)
	check(absf(smelter.progress - 1.5) < 0.0001, "vitesse (%.2f)" % smelter.progress)
	_finish_rules()


func test_failure_costs_trust() -> void:
	_start(20.0)
	_pass_inspections(1)
	_game.mistrust.value = 50.0
	_announce_calm()
	_wait_phase(InspectionSystem.REST)
	check_equal(_results.back(), InspectionSystem.FAILED, "manqué")
	check_equal(_inspection.trust, 0, "confiance perdue")
	check_equal(_game.mistrust.scar, 0.0, "aucune trace définitive")
	_announce_calm()
	_wait_phase(InspectionSystem.REST)
	check_equal(_inspection.trust, 0, "jamais négative")
	_finish_rules()


func test_forged_report_passes_then_is_exposed() -> void:
	_start(50.0)
	check_equal(_inspection.check_forgery(), InspectionSystem.NOT_NOW, "aucun contrôle")
	_announce_calm()
	check(_inspection.forge_report(), "rapport falsifié")
	check(not _inspection.forge_report(), "une seule fois")
	check_equal(_game.mistrust.scar, 1.0, "trace définitive")
	_wait_phase(InspectionSystem.REST)
	check_equal(_results.back(), InspectionSystem.FORGED, "le faux passe")
	check_equal(_inspection.trust, 1, "confiance usurpée")
	_game.mistrust.value = 50.0
	_announce_calm()
	_wait_phase(InspectionSystem.REST)
	check_equal(_results.back(), InspectionSystem.EXPOSED, "découvert")
	check_equal(_inspection.trust, 0, "plus de confiance")
	check_equal(_game.mistrust.scar, 4.0, "trace plus profonde")
	check_equal(_inspection.streak, 0, "série rompue")
	_finish_rules()


func test_honest_success_buries_the_lie() -> void:
	_start(50.0)
	_announce_calm()
	_inspection.forge_report()
	_wait_phase(InspectionSystem.REST)
	_game.mistrust.value = 20.0
	_announce_calm()
	check_equal(_inspection.check_forgery(), InspectionSystem.NOTHING_TO_HIDE, "en règle")
	_wait_phase(InspectionSystem.REST)
	_game.mistrust.value = 50.0
	_announce_calm()
	_wait_phase(InspectionSystem.REST)
	check_equal(_results.back(), InspectionSystem.FAILED, "le mensonge est oublié")
	_finish_rules()


func test_unlinked_dam_waits() -> void:
	_use(Game.new(_config, 3, false))
	_step(400.0)
	check_equal(_inspection.phase, InspectionSystem.REST, "aucun contrôle")
	_use(Game.new(_config, 3))
	check(not _inspection.is_present(), "pas d'ingénieurs au chapitre 1")
	_step(400.0)
	check_equal(_inspection.passed + _inspection.failed, 0, "aucun contrôle au chapitre 1")


func test_criteria_never_repeat() -> void:
	_start(20.0)
	var seen: Dictionary[StringName, bool] = {}
	var last: StringName = &""
	for i: int in 40:
		_wait_phase(InspectionSystem.NOTICE)
		check(_inspection.criterion != last, "critère différent du précédent")
		last = _inspection.criterion
		seen[last] = true
		_wait_phase(InspectionSystem.REST)
	check_equal(seen.size(), 5, "tous les critères reviennent")
	_finish_rules()


func test_masts_reach_far_only_between_themselves() -> void:
	_use(Game.new(_config, 3, false))
	_factory.credits = 1000
	var first: Building = _factory.place(&"mast", Vector2i(10, 6), 0)
	var second: Building = _factory.place(&"mast", Vector2i(10, 20), 0)
	_game.network.update_network()
	check(_game.network.is_online(first) and _game.network.is_online(second), "quatorze cellules d'écart")
	check_equal(_game.network.check_link(first, _factory.place(&"relay", Vector2i(18, 9), 0)), NetworkSystem.TOO_FAR, "un relais reste à sa portée")
	check_equal(_game.network.check_link(first, _factory.place(&"mast", Vector2i(25, 6), 0)), NetworkSystem.TOO_FAR, "pas au-delà")


func test_inspection_is_saved() -> void:
	var values: Dictionary = Game.new(_config, 3).save_for_next_chapter()
	values["chapter"] = 4
	_use(Game.new(_config, 5, true, values))
	check_equal(_game.errors, [] as Array[String], "ouverture")
	_factory.locked.clear()
	_factory.credits = 5000
	_link_dam()
	_step(50.0)
	_inspection._set_trust(2)
	_inspection.has_lied = true
	SaveFile.write(_game.save_state(), PATH)
	var errors: Array[String] = []
	var copy: Game = Game.new(_config, 1, true, SaveFile.read(PATH, Game.SAVE_SCHEMA, errors))
	SaveFile.remove(PATH)
	check_equal(errors + copy.errors, [] as Array[String], "lecture")
	check_equal(copy.factory.tuning, _factory.tuning, "réglage des machines")
	for i: int in 2000:
		_game.simulation.advance(TICK)
		copy.simulation.advance(TICK)
	check_equal(JSON.stringify(copy.inspection.save_state()), JSON.stringify(_inspection.save_state()), "même suite")
	check_equal(copy.network.energy_produced, _game.network.energy_produced, "même énergie")


## Une partie déjà en ville avant l'arrivée des ingénieurs y reste, avec le barrage en plus au sud.
func test_older_city_save_keeps_its_chapter() -> void:
	var values: Dictionary = Game.new(_config, 3).save_for_next_chapter()
	values["chapter"] = 5
	values = JSON.parse_string(JSON.stringify(Game.new(_config, 5, true, values).save_state(), "", false, true))
	values["version"] = 9
	values["chapter"] = 4.0
	values.erase("inspection")
	var added: Array = values["factory"]["buildings"].filter(
			func(building: Dictionary) -> bool: return int(building["cell"][1]) >= 20).map(func(building: Dictionary) -> int: return int(building["id"]))
	values["village"]["houses"] = values["village"]["houses"].filter(func(house: Dictionary) -> bool: return not int(house["id"]) in added)
	values["factory"]["buildings"] = values["factory"]["buildings"].filter(
			func(building: Dictionary) -> bool: return int(building["cell"][1]) < 20)
	var file: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(values, "", false, true))
	file.close()
	var errors: Array[String] = []
	_use(Game.new(_config, 1, true, SaveFile.read(PATH, Game.SAVE_SCHEMA, errors)))
	SaveFile.remove(PATH)
	check_equal(errors + _game.errors, [] as Array[String], "reprise")
	check_equal(_game.chapter, 5, "toujours en ville")
	check_equal(_game.village.get_houses().size(), 30, "maisons du barrage ajoutées")
	check(_inspection.is_present(), "centrale ajoutée")


## Le cahier d'école du chapitre 4 portait le nom de celui du chapitre 2 : une ancienne partie garde le premier, l'autre reste à lire.
func test_older_save_can_find_both_school_books() -> void:
	var values: Dictionary = Game.new(_config, 3).save_for_next_chapter()
	values["chapter"] = 4
	values["story"]["unlocked"].append("journal_school")
	_use(Game.new(_config, 5, true, JSON.parse_string(JSON.stringify(values, "", false, true))))
	check_equal(_game.errors, [] as Array[String], "reprise")
	check(not _game.story.hidden_journals.has(&"journal_school"), "déjà lu")
	check(_game.story.hidden_journals.has(&"journal_exercise"), "reste à lire")


## Une partie de la version 12 garde son objectif, et les machines qu'il aurait débloquées.
func test_older_save_skips_the_motor_objective() -> void:
	for place: Vector2i in [Vector2i(2, 2), Vector2i(3, 3), Vector2i(4, 6), Vector2i(9, 14)]:
		var values: Dictionary = Game.new(_config, 3).save_for_next_chapter()
		values["chapter"] = 4
		values = JSON.parse_string(JSON.stringify(Game.new(_config, 5, true, values).save_state(), "", false, true))
		values["version"] = 12
		values["story"]["objective"] = float(place.x)
		var file: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
		file.store_string(JSON.stringify(values, "", false, true))
		file.close()
		var errors: Array[String] = []
		_use(Game.new(_config, 1, true, SaveFile.read(PATH, Game.SAVE_SCHEMA, errors)))
		SaveFile.remove(PATH)
		check_equal(errors + _game.errors, [] as Array[String], "reprise")
		check_equal(int(_game.story.save_state()["objective"]), place.y, "rang après %d" % place.x)
		check_equal(_factory.locked.has(&"winder"), place.y < 3, "bobineuse au rang %d" % place.y)


func test_the_turbine_hall_raises_the_stakes() -> void:
	var values: Dictionary = Game.new(_config, 3).save_for_next_chapter()
	values["chapter"] = 4
	_use(Game.new(_config, 5, true, values))
	var work: WorksSystem.Work = _game.works.works[&"turbine_hall"]
	_inspection._set_trust(3)
	var energy: int = _inspection.get_dam_energy()
	for stage: Dictionary in work.stages:
		for item: StringName in stage:
			for i: int in stage[item]:
				_factory._accept(work.site, null, item, 0)
	check(work.is_finished(), "halle en service")
	check_equal(_inspection.get_dam_energy(), energy + 18, "6 de plus par degré")
	check_equal(_game.network.get_energy(_inspection._dam), energy + 18, "la centrale les donne")
	var copy: Game = Game.new(_config, 1, true, JSON.parse_string(JSON.stringify(_game.save_state(), "", false, true)))
	check_equal(copy.errors, [] as Array[String], "reprise")
	check_equal(copy.inspection.get_dam_energy(), energy + 18, "effet compté une seule fois")
	_inspection.criterion = &"crew"
	_inspection._inspect()
	check_equal(_inspection.trust, 1, "un contrôle raté coûte deux degrés")


# Une partie de la version 18, au chapitre 4, garde son objectif.
func test_older_save_finds_the_turbine_hall() -> void:
	var expected: Dictionary[int, StringName] = {4: &"dam_motors", 5: &"dam_orders", 6: &"dam_trust", 7: &"dam_village", 8: &"dam_upgrades", 9: &"dam_modules"}
	for old_index: int in expected:
		var values: Dictionary = Game.new(_config, 3).save_for_next_chapter()
		values["chapter"] = 4
		values = JSON.parse_string(JSON.stringify(Game.new(_config, 5, true, values).save_state(), "", false, true))
		values["version"] = 18
		values["story"]["objective"] = float(old_index)
		var file: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
		file.store_string(JSON.stringify(values, "", false, true))
		file.close()
		var errors: Array[String] = []
		_use(Game.new(_config, 1, true, SaveFile.read(PATH, Game.SAVE_SCHEMA, errors)))
		SaveFile.remove(PATH)
		check_equal(errors + _game.errors, [] as Array[String], "reprise")
		check_equal(_game.story.get_objective().id, expected[old_index], "ancien rang %d" % old_index)


func test_dam_chapter_can_be_finished() -> void:
	play_dam_chapter()


## Joue tout le jeu jusqu'à la fin du chapitre 4. Sert aussi au test du chapitre suivant.
func play_dam_chapter() -> TestCase:
	var play: TestCase = _open_dam()
	check_equal(_game.village.get_houses().size(), 20, "maisons")
	_factory.credits = 3000
	for cell: Vector2i in [Vector2i(33, 15), Vector2i(30, 19)]:
		play._place(&"relay", cell)
	for cell: Vector2i in [Vector2i(20, 14), Vector2i(12, 14)]:
		play._place(&"generator", cell)
	play._place(&"relay", Vector2i(16, 11))
	play._repair_everything()
	play._finish(&"dam_house")
	for cell: Vector2i in [Vector2i(24, 19), Vector2i(12, 21)]:
		play._place(&"mast", cell)
	play._finish(&"dam_masts")
	play._finish(&"dam_link")
	play._finish(&"first_inspection")
	_build_motor_line(play)
	play._finish(&"dam_motors")
	play._supply_work(&"turbine_hall", 1)
	play._finish(&"turbine_base")
	play._finish(&"dam_orders")
	play._finish(&"dam_trust")
	play._supply_work(&"turbine_hall", 2)
	play._finish(&"turbine_vault")
	for cell: Vector2i in [Vector2i(41, 22), Vector2i(29, 23)]:
		play._place(&"relay", cell)
	play._finish(&"dam_village")
	_open_second_line(play)
	play._finish(&"dam_shelter")
	play._buy_upgrades(4)
	play._finish(&"dam_upgrades")
	play._supply_work(&"turbine_hall", 3)
	play._finish(&"turbine_rotors")
	play._finish_rate(&"dam_modules")
	check(_game.story.is_finished(), "chapitre terminé")
	check_equal(_factory.locked.keys(), [&"arm_line", &"pylon"] as Array[StringName], "il ne manque que la ville")
	check_equal(play.failures, PackedStringArray(), "partie")
	return play


# Un mât dans la friche ouest relie la mine au mât du barrage : la boucle fait le tour par l'est.
func _open_second_line(play: TestCase) -> void:
	check_equal(_game.story.get_progress(), 0.0, "une seule ligne au départ")
	play._place(&"mast", Vector2i(14, 16))
	var middle: Building = _factory.get_building_at(Vector2i(14, 16))
	for cell: Vector2i in [Vector2i(16, 11), Vector2i(12, 21)]:
		var end: Building = _factory.get_building_at(cell)
		if _game.network.find_link(middle, end) == null:
			check(_game.network.add_link(middle, end) != null, "câble vers %s (%s)" % [cell, _game.network.check_link(middle, end)])
	play._repair_everything()


# Dans la friche est : une fonderie et une tréfileuse nourrissent la bobineuse, qui livre au marché du barrage.
func _build_motor_line(play: TestCase) -> void:
	for cell: Vector2i in [Vector2i(36, 20), Vector2i(41, 20), Vector2i(46, 19)]:
		play._place(&"relay", cell)
	for cell: Vector2i in [Vector2i(47, 16), Vector2i(48, 18)]:
		play._place(&"generator", cell)
	play._place(&"extractor", Vector2i(44, 17), 2)
	play._place(&"smelter", Vector2i(43, 17), 2)
	play._line(Vector2i(42, 17), 1, 2)
	play._line(Vector2i(41, 17), 1, 1)
	play._place(&"extractor", Vector2i(44, 18), 2)
	play._place(&"wire_mill", Vector2i(43, 18), 2)
	play._line(Vector2i(42, 18), 1, 2)
	play._place(&"winder", Vector2i(41, 18), 2)
	play._line(Vector2i(40, 18), 5, 2)
	play._line(Vector2i(35, 18), 4, 1)


# Partie arrivée au bout du chapitre 3, puis carte du barrage.
func _open_dam() -> TestCase:
	var union: TestCase = UnionTest.new()
	union.test_third_chapter_can_be_finished()
	check_equal(union.failures, PackedStringArray(), "chapitre 3")
	var next: Game = Game.new(_config, 9, true, union._game.save_for_next_chapter())
	check_equal(next.errors, [] as Array[String], "ouverture")
	union._play._game = next
	union._play._factory = next.factory
	_use(next)
	return union._play
