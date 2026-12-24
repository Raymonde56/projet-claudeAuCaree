extends TestCase
## Essai du chapitre 1 avec les camions : une carte à part, jouable jusqu'au bout, qui s'enregistre.

const StoryTest: GDScript = preload("res://tests/test_story.gd")
const PATH: String = "user://test_truck_chapter.json"

var _config: SimulationConfig = SimulationConfig.load_from_file()


func _open(saved: Dictionary = {}) -> Game:
	Chapter.list_path = TruckTrial.CHAPTERS_PATH
	var game: Game = Game.new(_config, 11, true, saved)
	Chapter.list_path = Chapter.DEFAULT_PATH
	check_equal(game.errors, [] as Array[String], "ouverture")
	return game


func test_the_story_has_no_trucks_without_the_trial() -> void:
	var game: Game = Game.new(_config, 3)
	check(not game.factory.catalog.types.has(TransportSystem.DOCK), "pas de quai")
	check(not game.save_state().has("transport"), "rien de plus dans la sauvegarde")


# Mêmes gestes que le chapitre 1 au début, puis la carrière.
func test_the_chapter_can_be_finished() -> void:
	var play: TestCase = StoryTest.new()
	var game: Game = _open()
	play._game = game
	play._factory = game.factory
	play._place(&"relay", Vector2i(7, 2))
	play._place(&"extractor", Vector2i(3, 4))
	play._finish(&"wake_extractor")
	play._place_line(Vector2i(4, 4), 10, 0)
	play._place_line(Vector2i(14, 4), 2, 1)
	play._place_line(Vector2i(14, 6), 7, 0)
	play._finish(&"first_metal")
	game.factory.remove(game.factory.get_building_at(Vector2i(9, 4)).id)
	play._place(&"smelter", Vector2i(9, 4))
	play._finish(&"first_plates")
	play._hire_robot(Vector2i(3, 4))
	play._finish(&"first_robot")
	play._hire_robot(Vector2i(9, 4))
	play._finish(&"steady_flow")
	play._place(&"relay", Vector2i(6, 7))
	play._place_foundry(9)
	play._place_line(Vector2i(10, 9), 11, 0)
	play._place_line(Vector2i(21, 9), 3, 3)
	for cell: Vector2i in [Vector2i(3, 9), Vector2i(9, 9)]:
		play._hire_robot(cell)
	play._finish(&"robot_shift")
	check(game.factory.locked.has(&"dock"), "le quai attend l'énergie")
	for cell: Vector2i in [Vector2i(8, 0), Vector2i(9, 0), Vector2i(11, 0), Vector2i(12, 0)]:
		play._place(&"generator", cell)
	play._finish(&"restore_power")
	_open_quarry(play)
	play._finish(&"open_quarry")
	play._wait_credits(game.transport.truck_cost)
	var line: TransportLine = game.transport.add_line(_at(game, Vector2i(50, 3)), _at(game, Vector2i(23, 12)))
	check(line != null, "ligne")
	play._finish(&"first_line")
	play._finish(&"quarry_loads")
	_check_copy(game)
	_grow_quarry(play)
	for i: int in 2:
		play._wait_credits(game.transport.truck_cost)
		game.transport.add_truck(line)
	play._finish(&"central_zone")
	check(game.story.is_finished() and not game.has_next_chapter(), "essai terminé")
	check_equal(play.failures, PackedStringArray(), "partie")


# Deux extracteurs et deux fonderies à la carrière, puis les deux quais. Celui de l'usine rejoint la livraison.
func _open_quarry(play: TestCase) -> void:
	for cell: Vector2i in [Vector2i(16, 3), Vector2i(22, 3), Vector2i(28, 4), Vector2i(34, 4), Vector2i(40, 4), Vector2i(46, 4), Vector2i(50, 6), Vector2i(55, 6), Vector2i(18, 8), Vector2i(19, 12)]:
		play._place(&"relay", cell)
	for cell: Vector2i in [Vector2i(14, 2), Vector2i(16, 1)]:
		play._place(&"generator", cell)
	for row: int in [2, 3]:
		_place_foundry(play, row)
	play._place(&"merger_3", Vector2i(51, 3), 2)
	play._place(&"conveyor", Vector2i(51, 2), 1)
	play._place_line(Vector2i(22, 12), 6, 3)
	play._place(&"conveyor", Vector2i(22, 6), 2)
	play._place(&"dock", Vector2i(50, 3), 2)
	play._place(&"dock", Vector2i(23, 12), 0)


func _place_foundry(play: TestCase, row: int) -> void:
	play._place(&"extractor", Vector2i(58, row), 2)
	play._place_line(Vector2i(57, row), 3, 2)
	play._place(&"smelter", Vector2i(54, row), 2)
	play._place_line(Vector2i(53, row), 2, 2)


# La vieille veine s'épuise : une troisième fonderie, au sud de la carrière, la remplace.
func _grow_quarry(play: TestCase) -> void:
	play._place(&"relay", Vector2i(55, 10))
	_place_foundry(play, 12)
	play._place_line(Vector2i(51, 12), 9, 3)
	for cell: Vector2i in [Vector2i(58, 2), Vector2i(58, 3), Vector2i(58, 12), Vector2i(54, 3), Vector2i(54, 2), Vector2i(54, 12)]:
		play._hire_robot(cell)


func _at(game: Game, cell: Vector2i) -> Building:
	return game.factory.get_building_at(cell)


func _check_copy(game: Game) -> void:
	SaveFile.write(game.save_state(), PATH)
	var errors: Array[String] = []
	var copy: Game = _open(SaveFile.read(PATH, Game.SAVE_SCHEMA, errors))
	SaveFile.remove(PATH)
	check_equal(errors, [] as Array[String], "lecture")
	check_equal(copy.transport.hauled, game.transport.hauled, "objets déchargés")
	check_equal(JSON.stringify(copy.transport.save_state()), JSON.stringify(game.transport.save_state()), "camions")
	check_equal(copy.story.get_objective().id, game.story.get_objective().id, "objectif")
