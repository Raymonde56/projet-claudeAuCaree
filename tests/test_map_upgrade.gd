extends TestCase
## Parties d'avant les camions : l'usine reste, le dehors est remboursé, le chapitre reprend, l'ancien fichier est gardé.

const PATH: String = "user://test_map_upgrade.json"
const OLD_VERSION: float = 21.0
const COPY: String = PATH + SaveFile.OLD_MAPS_SUFFIX

var _config: SimulationConfig = SimulationConfig.load_from_file()
var _errors: Array[String] = []


# Une partie au chapitre voulu, avec une fonderie et un relais dans l'usine, puis autant dehors.
func _make_old(chapter: int, objective: int) -> Dictionary:
	var values: Dictionary = Game.new(_config, 3).save_for_next_chapter()
	values["chapter"] = chapter
	var game: Game = Game.new(_config, 5, true, values)
	check_equal(game.errors, [] as Array[String], "ouverture")
	game.factory.locked.clear()
	game.factory.credits = 5000
	for cell: Vector2i in [Vector2i(9, 4), Vector2i(66, 5)] if chapter > 1 else [Vector2i(9, 4)]:
		game.factory.set_operator(game.factory.place(&"smelter", cell, 0).id, Building.ROBOT)
	for cell: Vector2i in [Vector2i(7, 2), Vector2i(64, 4), Vector2i(69, 4)]:
		game.factory.place(&"relay", cell, 0)
	game.factory.credits = 1000
	game.mistrust.value = 37.0
	game.simulation.advance(0.1)
	values = JSON.parse_string(JSON.stringify(game.save_state(), "", false, true))
	values["version"] = OLD_VERSION
	values["story"]["objective"] = float(objective)
	values.erase("transport")
	return values


func _reopen(values: Dictionary) -> Game:
	var file: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(values, "", false, true))
	file.close()
	_errors.clear()
	var game: Game = Game.new(_config, 1, true, SaveFile.read(PATH, Game.SAVE_SCHEMA, _errors))
	check_equal(_errors + game.errors, [] as Array[String], "reprise")
	return game


func _clean() -> void:
	SaveFile.remove(PATH)
	DirAccess.remove_absolute(COPY)


func test_the_factory_stays_and_the_rest_is_refunded() -> void:
	var values: Dictionary = _make_old(2, 5)
	var game: Game = _reopen(values)
	var catalog: FactoryCatalog = game.factory.catalog
	check(game.factory.get_building_at(Vector2i(9, 4)) != null, "la fonderie de l'usine reste")
	check(game.factory.get_building_at(Vector2i(66, 5)) == null, "celle du village est démontée")
	var refund: int = catalog.types[&"smelter"].cost + catalog.operator_costs[Building.ROBOT] + 2 * catalog.types[&"relay"].cost
	check_equal(game.factory.credits - int(values["factory"]["credits"]), refund, "remboursement entier")
	check_equal(game.village.get_houses().size(), 8, "le village est à sa nouvelle place")
	check(absf(game.mistrust.value - values["mistrust"]["value"]) < 0.001, "la méfiance reste")
	check_equal(game.story.get_objective().id, &"first_house", "le chapitre reprend")
	check(not game.factory.locked.has(&"dock"), "les quais sont là")
	check(FileAccess.get_file_as_string(COPY) == FileAccess.get_file_as_string(PATH), "l'ancien fichier est gardé tel quel")
	for i: int in 600:
		game.simulation.advance(0.1)
	_clean()


func test_a_finished_chapter_stays_finished() -> void:
	for chapter: int in range(1, 7):
		var game: Game = _reopen(_make_old(chapter, MapUpgrade.OLD_COUNTS[chapter]))
		check(game.story.is_finished(), "chapitre %d" % chapter)
	_clean()


func test_the_first_chapter_goes_on() -> void:
	var game: Game = _reopen(_make_old(1, 6))
	check_equal(game.story.get_objective().id, &"restore_power", "même objectif")
	game = _reopen(_make_old(1, 7))
	check_equal(game.story.get_objective().id, &"open_quarry", "la carrière remplace la dernière cadence")
	check(not game.factory.locked.has(&"dock"), "quai débloqué")
	_clean()


func test_the_kept_copy_is_never_replaced() -> void:
	_reopen(_make_old(2, 5))
	var first: String = FileAccess.get_file_as_string(COPY)
	_reopen(_make_old(3, 1))
	check_equal(FileAccess.get_file_as_string(COPY), first, "première copie")
	_clean()
