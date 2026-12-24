extends TestCase
## Chapitre 5 : des verriers qui s'en vont quand des robots prennent leur métier, puis le chapitre joué du début à la fin.

const DamTest: GDScript = preload("res://tests/test_dam.gd")
const TICK: float = 0.1
const PATH: String = "user://test_glass.json"
const CHAPTER: float = 5.0
const FAMILIES: int = 6
const FURNACES: Array[Vector2i] = [Vector2i(86, 24), Vector2i(87, 24), Vector2i(88, 24)]

var _config: SimulationConfig = SimulationConfig.load_from_file()
var _game: Game
var _factory: FactorySystem
var _craft: CraftSystem


func _use(game: Game) -> void:
	_game = game
	_factory = game.factory
	_craft = game.craft
	check_equal(game.errors, [] as Array[String], "ouverture")


func _start(chapter: float = CHAPTER) -> void:
	var values: Dictionary = Game.new(_config, 3).save_for_next_chapter()
	values["chapter"] = chapter
	_use(Game.new(_config, 5, true, values))
	_factory.locked.clear()
	_factory.credits = 20000


func _place_furnaces(operators: Array[StringName]) -> void:
	for i: int in operators.size():
		var furnace: Building = _factory.place(&"glass_furnace", FURNACES[i], 0)
		furnace.operator = operators[i]
		furnace.network_speed = 1.0


# Seuls les verriers avancent.
func _step(seconds: float) -> void:
	for i: int in roundi(seconds / TICK):
		_craft.step(i, TICK)


# Écrit la partie dans un fichier, la modifie, puis la reprend.
func _reload(change: Callable) -> void:
	var values: Dictionary = JSON.parse_string(JSON.stringify(_game.save_state(), "", false, true))
	values["version"] = SaveFile.VERSION
	change.call(values)
	var file: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(values, "", false, true))
	file.close()
	var errors: Array[String] = []
	_use(Game.new(_config, 1, true, SaveFile.read(PATH, Game.SAVE_SCHEMA, errors)))
	SaveFile.remove(PATH)
	check_equal(errors, [] as Array[String], "lecture")


func test_nobody_leaves_without_a_reason() -> void:
	_start()
	_step(600.0)
	check_equal([_craft.count_homes(), _craft.count_families()], [FAMILIES, FAMILIES], "tout le monde est là")
	_place_furnaces([Building.HUMAN, Building.HUMAN])
	_step(600.0)
	check_equal(_craft.count_families(), FAMILIES, "des fours tenus par des gens ne chassent personne")


func test_robots_empty_the_village_one_house_at_a_time() -> void:
	_start()
	var mistrust: float = _game.mistrust.value
	_place_furnaces([Building.ROBOT, Building.ROBOT])
	check_equal(_craft.get_wanted_families(), 2, "deux familles par robot")
	_step(46.0)
	check_equal(_craft.count_families(), 5, "une seule à la fois")
	_step(600.0)
	check_equal([_craft.count_families(), _craft.departures], [2, 4], "les autres suivent, puis plus personne")
	check_equal(_game.mistrust.value, mistrust, "elles ne protestent pas")


func test_giving_a_furnace_back_brings_families_home() -> void:
	_start()
	_place_furnaces([Building.ROBOT, Building.ROBOT])
	_step(600.0)
	_factory.get_building_at(FURNACES[0]).operator = Building.HUMAN
	_step(61.0)
	check_equal([_craft.count_families(), _craft.returns], [3, 1], "la première revient")
	_step(600.0)
	check_equal(_craft.count_families(), FAMILIES, "un four de chaque : l'équilibre suffit")


func test_an_idle_furnace_changes_nothing() -> void:
	_start()
	_place_furnaces([Building.ROBOT, Building.HUMAN])
	_step(600.0)
	check_equal(_craft.count_families(), FAMILIES, "l'ouvrier compense le robot")
	_factory.get_building_at(FURNACES[1]).network_speed = 0.0
	_step(100.0)
	check_equal([_craft.count_craftsmen(), _craft.count_families()], [0, 4], "son four débranché ne retient plus personne")
	_factory.get_building_at(FURNACES[0]).network_speed = 0.0
	_step(200.0)
	check_equal(_craft.count_families(), FAMILIES, "un robot débranché ne prend le travail de personne")


func test_an_empty_house_is_dark_and_does_not_count() -> void:
	_start()
	for cell: Vector2i in [Vector2i(83, 16), Vector2i(82, 22)]:
		_factory.place(&"relay", cell, 0)
	_place_furnaces([Building.ROBOT, Building.ROBOT, Building.ROBOT])
	_step(1000.0)
	check_equal(_craft.count_families(), 0, "village désert")
	_game.network.update_network()
	for i: int in 50:
		_game.village.step(i, TICK)
	for house: Building in _game.village.get_houses():
		if _craft.is_home(house):
			check_equal(_game.village.get_house_state(house), VillageSystem.EMPTY, "maison en %s" % house.cell)


func test_their_skill_speeds_up_human_furnaces_only() -> void:
	_start()
	_place_furnaces([Building.HUMAN, Building.ROBOT])
	var human: Building = _factory.get_building_at(FURNACES[0])
	var robot: Building = _factory.get_building_at(FURNACES[1])
	var speeds: Dictionary = _factory.catalog.operator_speeds
	check(is_equal_approx(_factory.get_operator_speed(human), speeds[Building.HUMAN] * 1.5), "savoir-faire")
	check(is_equal_approx(_factory.get_operator_speed(robot), speeds[Building.ROBOT]), "un robot n'écoute personne")
	human.operator = Building.ROBOT
	_step(1000.0)
	human.operator = Building.HUMAN
	check(is_equal_approx(_craft.get_skill(), 1.0 + 0.5 * 2.0 / 6.0), "il part avec elles (%.2f)" % _craft.get_skill())


func test_the_glasshouse_binds_the_village_more_tightly() -> void:
	_start()
	var work: WorksSystem.Work = _game.works.works[&"glasshouse"]
	for stage: Dictionary in work.stages:
		for item: StringName in stage:
			for i: int in stage[item]:
				_factory._accept(work.site, null, item, 0)
	check(work.is_finished(), "verrière en service")
	check(is_equal_approx(_craft.get_skill(), 2.0), "savoir-faire doublé (%.2f)" % _craft.get_skill())
	_place_furnaces([Building.ROBOT])
	_step(23.0)
	check_equal(_craft.count_families(), 5, "elles partent deux fois plus vite")
	_reload(func(_values: Dictionary) -> void: pass)
	check_equal([_craft.skill_share, _craft.leave_share], [2.0, 0.5], "effets comptés une seule fois")


func test_empty_houses_are_saved() -> void:
	_start()
	_place_furnaces([Building.ROBOT, Building.ROBOT])
	_step(100.0)
	var before: Dictionary = _craft.save_state()
	_reload(func(_values: Dictionary) -> void: pass)
	check_equal([_craft.count_families(), _craft.save_state()], [4, before], "mêmes maisons vides")


# Avant la version 24, la ville était le chapitre 5 : une partie qui y est y reste, avec le village en plus.
func test_older_saves_keep_their_chapter() -> void:
	for chapter: float in [6.0, 7.0]:
		_start(chapter)
		var objective: StringName = _game.story.get_objective().id
		_reload(func(values: Dictionary) -> void:
			values["version"] = 23
			forget_glass_village(values))
		check_equal(float(_game.chapter), chapter, "chapitre")
		check_equal(_game.story.get_objective().id, objective, "objectif")
		check_equal([_craft.count_homes(), _craft.count_families()], [FAMILIES, FAMILIES], "village ajouté")
		check(_game.works.works.has(&"glasshouse"), "chantier ajouté")


# Un relais posé là où se dresse maintenant une maison est remboursé, le reste ne bouge pas.
func test_older_saves_make_room_for_the_village() -> void:
	_start(6.0)
	var count: int = _factory.buildings.size()
	var free: Building = _factory.place(&"relay", Vector2i(80, 17), 0)
	var home: Vector2i = SaveFile.list_glass_cells()[-1]
	var credits: int = _factory.credits
	_reload(func(values: Dictionary) -> void:
		values["version"] = 23
		forget_glass_village(values)
		for building: Dictionary in values["factory"]["buildings"]:
			if int(building["id"]) == free.id:
				var other: Dictionary = building.duplicate(true)
				other["id"] = values["factory"]["next_id"]
				other["cell"] = [home.x, home.y]
				values["factory"]["buildings"].append(other)
				values["factory"]["next_id"] += 1
				return)
	check_equal(_factory.buildings.size(), count + 1, "le village et le relais resté dehors")
	check_equal(_factory.get_building_at(home).type.id, &"house", "la maison a sa place")
	check(_factory.credits > credits, "relais remboursé")


func test_glass_chapter_can_be_finished() -> void:
	play_glass_chapter()


## Joue tout le jeu jusqu'à la fin du chapitre 5. Sert aussi au test du chapitre suivant.
func play_glass_chapter() -> TestCase:
	var play: TestCase = _open_glass()
	check_equal(_game.village.get_houses().size(), 26, "maisons")
	check(_factory.locked.has(&"sand_pit"), "sablière à débloquer")
	_factory.credits = 3000
	for cell: Vector2i in [Vector2i(22, 14), Vector2i(18, 15), Vector2i(14, 14)]:
		play._place(&"generator", cell)
	for cell: Vector2i in [Vector2i(77, 10), Vector2i(83, 10), Vector2i(83, 16), Vector2i(82, 22)]:
		play._place(&"relay", cell)
	play._repair_everything()
	play._finish(&"glass_house")
	_build_sand_line(play)
	play._finish(&"first_sand")
	_factory.remove(_factory.get_building_at(Vector2i(83, 23)).id)
	play._place(&"glass_furnace", Vector2i(83, 23))
	play._finish(&"first_glass")
	play._supply_work(&"glasshouse", 1)
	play._finish(&"glasshouse_frame")
	play._place(&"relay", Vector2i(88, 22))
	for cell: Vector2i in [Vector2i(84, 25), Vector2i(85, 25)]:
		play._place(&"glass_furnace", cell)
	play._finish(&"glass_crew")
	play._finish(&"glass_orders")
	play._supply_work(&"glasshouse", 2)
	play._finish(&"glasshouse_panes")
	play._finish(&"glass_village")
	play._supply_work(&"glasshouse", 3)
	play._finish(&"glasshouse_lamps")
	play._finish_rate(&"glass_rate")
	check(_game.story.is_finished(), "chapitre terminé")
	check_equal(_craft.departures, 0, "personne n'est parti")
	check_equal(_factory.locked.keys(), [&"arm_line", &"pylon"] as Array[StringName], "il ne manque que la ville")
	check_equal(play.failures, PackedStringArray(), "partie")
	return play


# Le sable du sud monte jusqu'au marché. Le four viendra se poser au milieu de cette ligne.
func _build_sand_line(play: TestCase) -> void:
	play._place(&"sand_pit", Vector2i(79, 25))
	play._line(Vector2i(80, 25), 2, 0)
	play._line(Vector2i(82, 25), 2, 3)
	play._line(Vector2i(82, 23), 3, 0)
	play._line(Vector2i(85, 23), 2, 3)


# Partie arrivée au bout du chapitre 4, puis carte des verriers.
func _open_glass() -> TestCase:
	var dam: TestCase = DamTest.new()
	var play: TestCase = dam.play_dam_chapter()
	check_equal(dam.failures, PackedStringArray(), "chapitre 4")
	_use(Game.new(_config, 11, true, dam._game.save_for_next_chapter()))
	play._game = _game
	play._factory = _factory
	return play
