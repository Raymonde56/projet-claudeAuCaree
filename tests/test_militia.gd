extends TestCase
## Chapitre 5 : relèves de la milice, assauts et pylônes, puis le chapitre joué du début à la fin.

const DamTest: GDScript = preload("res://tests/test_dam.gd")
const TICK: float = 0.1
const PATH: String = "user://test_militia.json"
const BARRACKS_CELL: Vector2i = Vector2i(71, 15)

var _config: SimulationConfig = SimulationConfig.load_from_file()
var _game: Game
var _factory: FactorySystem
var _militia: MilitiaSystem


func _use(game: Game) -> void:
	_game = game
	_factory = game.factory
	_militia = game.militia


# Salle d'essai avec quelques machines près de la caserne.
func _start(mistrust: float) -> void:
	_use(Game.new(_config, 3, false))
	check_equal(_game.errors, [] as Array[String], "réglages")
	_factory.credits = 10000
	_game.mistrust.scar = 0.0
	_game.mistrust.value = mistrust
	for x: int in 6:
		_factory.place(&"smelter", Vector2i(58 + x, 17 if x < 2 else 18), 0)


# Seule la milice avance : ni sabotage, ni livraison ne viennent troubler la mesure.
func _step(seconds: float) -> void:
	for i: int in roundi(seconds / TICK):
		_game.network.update_network()
		_militia.step(i, TICK)


func _count_wrecks() -> int:
	return _factory.buildings.values().filter(func(building: Building) -> bool: return building.is_broken()).size()


# Pylône relié au noyau par une ligne de relais, sur le chemin de la milice.
func _build_pylon() -> Building:
	for cell: Vector2i in [Vector2i(15, 2), Vector2i(21, 3), Vector2i(27, 3), Vector2i(33, 4), Vector2i(39, 4),
			Vector2i(44, 4), Vector2i(50, 3), Vector2i(56, 4), Vector2i(61, 6), Vector2i(66, 9)]:
		_factory.place(&"relay", cell, 0)
	for x: int in 6:
		_factory.place(&"generator", Vector2i(12 + 2 * x, 0), 0)
	return _factory.place(&"pylon", Vector2i(66, 13), 0)


func test_calm_city_does_not_attack() -> void:
	_start(20.0)
	_step(101.0)
	check_equal(_militia.quiet_shifts, 1, "relève calme")
	check_equal(_militia.assaults, 0, "aucun assaut")
	check_equal(_militia.phase, MilitiaSystem.WATCH, "nouvelle relève")
	check_equal(_militia.count_shifts(), 1, "relèves")


func test_assault_is_announced_then_breaks_the_nearest() -> void:
	_start(35.0)
	_step(99.0)
	check_equal(_militia.phase, MilitiaSystem.WARNING, "annonce")
	check_equal(_militia.squad.size(), 0, "personne n'est parti")
	_step(21.0)
	check_equal(_militia.squad.size(), 2, "deux miliciens")
	_step(60.0)
	check_equal(_count_wrecks(), 4, "deux machines chacun")
	check_equal(_militia.assaults, 1, "assaut terminé")
	check_equal(_militia.squad.size(), 0, "tous rentrés")
	check(_factory.get_building_at(Vector2i(63, 18)).is_broken(), "la plus proche d'abord")
	check(not _factory.get_building_at(Vector2i(58, 17)).is_broken(), "la plus loin est épargnée")


func test_calming_the_city_holds_the_squad_back() -> void:
	_start(35.0)
	check(_militia.announce_assault(), "annonce")
	check(not _militia.announce_assault(), "une seule à la fois")
	_step(5.0)
	_game.mistrust.add(-6.0)
	_step(1.0)
	check_equal(_militia.phase, MilitiaSystem.WATCH, "assaut annulé")
	check_equal(_militia.quiet_shifts, 1, "compté comme une relève calme")


func test_squad_grows_with_mistrust() -> void:
	_start(20.0)
	var sizes: Array[int] = []
	for value: float in [20.0, 30.0, 60.0, 85.0]:
		_game.mistrust.value = value
		sizes.append(_militia.get_squad_size())
	check_equal(sizes, [0, 2, 4, 6] as Array[int], "taille du groupe")


func test_pylon_repels_and_worries() -> void:
	_start(35.0)
	var pylon: Building = _build_pylon()
	_game.network.update_network()
	check(pylon != null and _militia.is_armed(pylon), "pylône armé")
	_militia.announce_assault()
	_step(80.0)
	check_equal(_militia.assaults, 1, "assaut terminé")
	check(_militia.repelled > 0, "miliciens repoussés")
	check(_count_wrecks() < 4, "moins de casse que sans pylône (%d)" % _count_wrecks())
	check(absf(_game.mistrust.value - 35.0 - 0.4 * _militia.shots) < 0.3, "chaque décharge inquiète")


func test_pylon_needs_the_network() -> void:
	_start(35.0)
	var pylon: Building = _factory.place(&"pylon", Vector2i(66, 14), 0)
	_militia.announce_assault()
	_step(80.0)
	check(not _militia.is_armed(pylon), "désarmé")
	check_equal(_militia.shots, 0, "aucune décharge")


func test_the_hospital_heals_the_militia() -> void:
	_start(35.0)
	var work: WorksSystem.Work = _game.works.works[&"hospital"]
	for stage: Dictionary in work.stages:
		for item: StringName in stage:
			for i: int in stage[item]:
				_factory._accept(work.site, null, item, 0)
	check(work.is_finished(), "hôpital en service")
	_game.mistrust.value = 35.0
	var pylon: Building = _build_pylon()
	_game.network.update_network()
	_militia.announce_assault()
	while _militia.squad.is_empty():
		_step(TICK)
	check_equal(_militia.squad[0].nerve, 3, "une décharge de plus")
	_step(60.0)
	check(pylon != null and _militia.shots > 0, "le pylône a tiré")
	check(absf(_game.mistrust.value - 35.0 - 0.2 * _militia.shots) < 0.3, "deux fois moins d'inquiétude")
	var values: Dictionary = Game.new(_config, 3).save_for_next_chapter()
	values["chapter"] = 5
	for entry: Dictionary in _game.works.save_state()["works"]:
		if entry["id"] == &"hospital":
			values["works"] = {"works": [entry]}
	var copy: Game = Game.new(_config, 5, true, JSON.parse_string(JSON.stringify(values, "", false, true)))
	check_equal(copy.errors, [] as Array[String], "reprise")
	check_equal([copy.militia.extra_nerve, copy.militia.shot_share], [1, 0.5], "effet compté une seule fois")


# Une partie de la version 19, au chapitre 5, garde son objectif.
func test_older_save_finds_the_hospital() -> void:
	var expected: Dictionary[int, StringName] = {3: &"city_arms", 4: &"city_street", 5: &"city_orders", 6: &"fourth_shift", 7: &"whole_city", 8: &"city_upgrades", 9: &"city_modules"}
	for old_index: int in expected:
		var values: Dictionary = Game.new(_config, 3).save_for_next_chapter()
		values["chapter"] = 5
		values = JSON.parse_string(JSON.stringify(Game.new(_config, 5, true, values).save_state(), "", false, true))
		values["version"] = 19
		values["story"]["objective"] = float(old_index)
		var file: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
		file.store_string(JSON.stringify(values, "", false, true))
		file.close()
		var errors: Array[String] = []
		_use(Game.new(_config, 1, true, SaveFile.read(PATH, Game.SAVE_SCHEMA, errors)))
		SaveFile.remove(PATH)
		check_equal(errors + _game.errors, [] as Array[String], "reprise")
		check_equal(_game.story.get_objective().id, expected[old_index], "ancien rang %d" % old_index)


func test_no_barracks_no_militia() -> void:
	_use(Game.new(_config, 3))
	_game.mistrust.value = 90.0
	_step(300.0)
	check_equal(_militia.count_shifts(), 0, "aucune relève au chapitre 1")
	check(not _militia.announce_assault(), "aucun assaut")


func test_new_neighbours_are_wary() -> void:
	_use(Game.new(_config, 3))
	var values: Dictionary = _game.save_for_next_chapter()
	check(values["mistrust"]["value"] > _game.mistrust.value, "la méfiance monte à l'ouverture")


func test_robots_unsettle_people() -> void:
	_start(20.0)
	for building: Building in _factory.buildings.values():
		if building.is_machine():
			building.operator = Building.ROBOT
	for i: int in roundi(60.0 / TICK):
		_game.mistrust.step(i, TICK)
	check(absf(_game.mistrust.value - 20.72) < 0.001, "0,12 %% par robot et par minute (%.3f)" % _game.mistrust.value)


func test_fifth_chapter_can_be_finished() -> void:
	play_fifth_chapter()


## Joue tout le jeu jusqu'à la fin du chapitre 5. Sert aussi au test du dernier chapitre.
func play_fifth_chapter() -> TestCase:
	var play: TestCase = _open_city()
	check_equal(_game.village.get_houses().size(), 30, "maisons")
	check(_factory.locked.has(&"pylon"), "pylône à débloquer")
	_factory.credits = 4000
	for cell: Vector2i in [Vector2i(10, 14), Vector2i(14, 14), Vector2i(22, 14), Vector2i(18, 15)]:
		play._place(&"generator", cell)
	for cell: Vector2i in [Vector2i(56, 4), Vector2i(61, 4)]:
		play._place(&"relay", cell)
	play._repair_everything()
	play._finish(&"city_window")
	for cell: Vector2i in [Vector2i(60, 7), Vector2i(58, 5)]:
		play._place(&"pylon", cell)
	play._finish(&"first_shift")
	play._finish(&"city_gifts")
	_build_arm_line(play)
	play._finish(&"city_arms")
	play._supply_work(&"hospital", 1)
	play._finish(&"hospital_walls")
	play._place(&"relay", Vector2i(67, 4))
	play._finish(&"city_street")
	play._supply_work(&"hospital", 2)
	play._finish(&"hospital_wards")
	play._finish(&"city_orders")
	play._finish(&"fourth_shift")
	_open_second_line(play)
	play._finish(&"city_shelter")
	for cell: Vector2i in [Vector2i(67, 8), Vector2i(72, 6), Vector2i(72, 11)]:
		play._place(&"relay", cell)
	play._finish(&"whole_city")
	play._buy_upgrades(5)
	play._finish(&"city_upgrades")
	play._supply_work(&"hospital", 3)
	play._finish(&"hospital_arms")
	play._finish_rate(&"city_modules")
	check(_game.story.is_finished(), "chapitre terminé")
	check(_factory.locked.is_empty(), "tout est débloqué")
	check_equal(play.failures, PackedStringArray(), "partie")
	return play


# Une ligne de relais par le sud des deux cités, jusqu'aux deux pylônes.
func _open_second_line(play: TestCase) -> void:
	var path: Array[Vector2i] = [Vector2i(33, 15), Vector2i(37, 12), Vector2i(39, 10), Vector2i(45, 10), Vector2i(51, 11), Vector2i(56, 10), Vector2i(61, 9)]
	var links: Array[Array] = [[Vector2i(61, 9), Vector2i(61, 4)]]
	for i: int in path.size() - 1:
		links.append([path[i], path[i + 1]])
	for cell: Vector2i in path.slice(1):
		play._place(&"relay", cell)
	play._repair_everything()
	for pylon: Vector2i in [Vector2i(60, 7), Vector2i(58, 5)]:
		for relay: Vector2i in [Vector2i(56, 4), Vector2i(61, 4), Vector2i(61, 9)]:
			links.append([relay, pylon])
	for pair: Array in links:
		var from: Building = _factory.get_building_at(pair[0])
		var to: Building = _factory.get_building_at(pair[1])
		if _game.network.find_link(from, to) == null and _game.network.get_links(to).size() < 2 + 4 * int(to.type.id == &"relay"):
			if _game.network.add_link(from, to) == null:
				print("câble %s à %s : %s" % [pair[0], pair[1], _game.network.check_link(from, to)])


# Sur la ligne de moteurs du barrage : un assembleur prend une part des plaques et un silicium venu de l'ouest.
func _build_arm_line(play: TestCase) -> void:
	play._repair_everything()
	play._place(&"relay", Vector2i(28, 15))
	play._place(&"generator", Vector2i(30, 17))
	play._place(&"generator", Vector2i(32, 17))
	play._place(&"drill", Vector2i(26, 12), 1)
	play._line(Vector2i(26, 13), 3, 1)
	play._line(Vector2i(26, 16), 12, 0)
	play._line(Vector2i(38, 16), 1, 1)
	for cell: Vector2i in [Vector2i(41, 17), Vector2i(38, 18)]:
		_factory.remove(_factory.get_building_at(cell).id)
	play._place(&"splitter_3", Vector2i(41, 17), 2)
	play._line(Vector2i(40, 17), 2, 2)
	play._place(&"assembler", Vector2i(38, 17), 1)
	play._place(&"arm_line", Vector2i(38, 18), 2)


# Partie arrivée au bout du chapitre 4, puis carte de la ville.
func _open_city() -> TestCase:
	var dam: TestCase = DamTest.new()
	var play: TestCase = dam.play_dam_chapter()
	check_equal(dam.failures, PackedStringArray(), "chapitre 4")
	_use(Game.new(_config, 10, true, dam._game.save_for_next_chapter()))
	check_equal(_game.errors, [] as Array[String], "ouverture")
	play._game = _game
	play._factory = _factory
	return play


func test_assault_is_saved() -> void:
	_use(Game.new(_config, 3))
	var values: Dictionary = _game.save_for_next_chapter()
	values["chapter"] = 5
	values["mistrust"]["value"] = 70.0
	_use(Game.new(_config, 5, true, values))
	check_equal(_game.errors, [] as Array[String], "ouverture")
	_factory.locked.clear()
	_factory.credits = 5000
	for x: int in 6:
		_factory.place(&"smelter", Vector2i(60 + x, 17), 0)
	_militia.announce_assault()
	for i: int in 240:
		_game.simulation.advance(TICK)
	check_equal(_militia.squad.size(), 4, "groupe en route")
	SaveFile.write(_game.save_state(), PATH)
	var errors: Array[String] = []
	var copy: Game = Game.new(_config, 1, true, SaveFile.read(PATH, Game.SAVE_SCHEMA, errors))
	SaveFile.remove(PATH)
	check_equal(errors + copy.errors, [] as Array[String], "lecture")
	for i: int in 200:
		_game.simulation.advance(TICK)
		copy.simulation.advance(TICK)
	check_equal(JSON.stringify(copy.militia.save_state()), JSON.stringify(_militia.save_state()), "même suite")
