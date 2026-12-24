extends TestCase
## Mode libre : aucune menace, méfiance à zéro, et une sauvegarde qui ne touche jamais à celle de l'histoire.

const TICK: float = 0.1
const PATH: String = "user://test_libre.json"
const STORY_PATH: String = "user://test_libre_histoire.json"
const LONG_SECONDS: float = 1500.0
const THREAT_SOURCES: Array[StringName] = [&"hall", &"barracks", &"dam", &"office"]

var _config: SimulationConfig = SimulationConfig.load_from_file()


func _start(map_id: StringName) -> Game:
	var errors: Array[String] = []
	var map: FreeMap = FreeMap.find(map_id, errors)
	check_equal(errors, [] as Array[String], "carte %s" % map_id)
	var game: Game = Game.new(_config, 3, false, {}, map)
	check_equal(game.errors, [] as Array[String], "partie sur %s" % map_id)
	return game


func _run(game: Game, seconds: float) -> void:
	for i: int in roundi(seconds / TICK):
		game.simulation.advance(TICK)


# Petite ligne du chapitre 1, tenue par des robots : de quoi attirer toutes les menaces de l'histoire.
func _build_line(factory: FactorySystem) -> void:
	factory.credits = 20000
	factory.place(&"relay", Vector2i(7, 2), 0)
	factory.place(&"relay", Vector2i(6, 7), 0)
	factory.place(&"generator", Vector2i(8, 0), 0)
	factory.place(&"extractor", Vector2i(3, 4), 0)
	for x: int in 5:
		factory.place(&"conveyor", Vector2i(4 + x, 4), 0)
	factory.place(&"smelter", Vector2i(9, 4), 0)
	for x: int in 4:
		factory.place(&"conveyor", Vector2i(10 + x, 4), 0)
	for y: int in 2:
		factory.place(&"conveyor", Vector2i(14, 4 + y), 1)
	for x: int in 7:
		factory.place(&"conveyor", Vector2i(14 + x, 6), 0)
	for cell: Vector2i in [Vector2i(3, 4), Vector2i(9, 4)]:
		factory.set_operator(factory.get_building_at(cell).id, Building.ROBOT)


func _make_runner() -> Node:
	var runner: Node = load("res://gameplay/simulation/simulation_runner.gd").new()
	runner.config = _config
	runner.save_path = STORY_PATH
	runner.free_save_path = PATH
	SaveFile.remove(PATH)
	SaveFile.remove(STORY_PATH)
	return runner


func _free_runner(runner: Node) -> void:
	SaveFile.remove(PATH)
	SaveFile.remove(STORY_PATH)
	runner.free()


func test_every_map_opens_without_threat_buildings() -> void:
	var errors: Array[String] = []
	var maps: Array[FreeMap] = FreeMap.load_all(errors)
	check(errors.is_empty() and maps.size() >= 2, "plusieurs cartes")
	for map: FreeMap in maps:
		var game: Game = _start(map.id)
		check_equal(game.factory.credits, map.start_credits, "crédits de départ sur %s" % map.id)
		check(game.story == null, "sans histoire")
		for building: Building in game.factory.buildings.values():
			check(not building.type.id in THREAT_SOURCES, "%s sur %s" % [building.type.id, map.id])
		check_equal(game.factory.locked.size(), map.locked.size(), "le reste est débloqué")
		for type_id: StringName in map.removed + map.locked:
			check(game.factory.catalog.types.has(type_id), "bâtiment inconnu : %s" % type_id)
		check_equal(game.upgrades.get_offered().size(), game.upgrades.upgrades.size(), "toutes les améliorations")
		for id: StringName in map.removed_upgrades:
			check(not game.upgrades.buy(id), "%s n'est pas proposée" % id)


func test_an_all_robot_factory_is_never_threatened() -> void:
	var game: Game = _start(&"city")
	_build_line(game.factory)
	_run(game, LONG_SECONDS)
	check(game.factory.delivered.get(&"plate", 0) > 100, "l'usine produit : %s" % game.factory.delivered)
	check_equal(game.mistrust.value, 0.0, "méfiance")
	check_equal(game.mistrust.scar, 0.0, "méfiance définitive")
	check_equal(game.network.count_cut_links() + game.factory.count_wrecks(), 0, "dégâts")
	check(game.blackout.district == null and game.infiltration.technician == null, "ni coupure, ni technicien")
	check(game.militia.squad.is_empty() and not game.militia.is_present(), "pas de milice")


func test_upgrades_leave_no_mistrust() -> void:
	var game: Game = _start(&"factory")
	game.factory.credits = 100000
	for upgrade: Upgrade in game.upgrades.upgrades:
		check(game.upgrades.buy(upgrade.id), "achat de %s" % upgrade.id)
	check_equal([game.mistrust.value, game.mistrust.scar], [0.0, 0.0], "méfiance")


func test_a_reloaded_free_game_goes_on_identically() -> void:
	var runner: Node = _make_runner()
	runner.start_free(&"village")
	_build_line(runner.factory)
	runner.upgrades.buy(&"night_shift")
	_run(runner._game, 90.0)
	runner.orders.accept()
	var original: Game = runner._game
	check(runner.save_game(), "enregistrée")
	check(runner.start_free_saved() and runner.is_free(), "reprise")
	check(runner._game != original, "nouvelle partie")
	_run(original, 60.0)
	_run(runner._game, 60.0)
	check_equal(JSON.stringify(runner._game.save_state(), "", true, true), JSON.stringify(original.save_state(), "", true, true), "suite identique")
	_free_runner(runner)


func test_free_and_story_saves_stay_apart() -> void:
	var runner: Node = _make_runner()
	runner.start_new()
	check(runner.save_game() and not runner.has_free_save(), "l'histoire n'écrit pas dans la partie libre")
	var story: String = FileAccess.get_file_as_string(STORY_PATH)
	runner.start_free(&"factory")
	runner.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check(runner.has_free_save(), "partie libre enregistrée en fermant")
	check_equal(FileAccess.get_file_as_string(STORY_PATH), story, "l'histoire ne change pas")
	check(not runner.has_next_chapter(), "pas de chapitre suivant")
	check(runner.start_saved() and not runner.is_free() and runner.story != null, "l'histoire reprend")
	_free_runner(runner)


func test_an_unknown_map_is_refused() -> void:
	var runner: Node = _make_runner()
	runner.start_free(&"factory")
	var values: Dictionary = runner._game.save_state()
	values["map"] = "lune"
	SaveFile.write(values, PATH)
	var game: Game = runner._game
	check(not runner.start_free_saved() and runner._game == game, "la partie en cours ne change pas")
	runner.start_free(&"lune")
	check(not runner.errors.is_empty() and runner._game == game, "carte inconnue")
	_free_runner(runner)


# Débit maximal d'une ressource avec toutes les cellules de gisement tenues par des robots, sans amélioration.
func _get_supply(game: Game, maker: StringName) -> float:
	var type: BuildingType = game.factory.catalog.types[maker]
	var cells: int = game.factory.zone.deposits.size() if maker == &"extractor" else game.factory.zone.silicon_deposits.size()
	return cells * 60.0 / type.recipe_seconds * game.factory.catalog.operator_speeds[Building.ROBOT]


# Métal et silicium à extraire pour livrer un objet de chaque sorte.
func test_challenges_are_possible_where_they_appear() -> void:
	var metal: Dictionary = {"plate": 2.0, "silicon": 0.0, "circuit": 2.0, "module": 4.0, "wire": 0.5, "motor": 3.5, "arm": 9.0}
	var silicon: Dictionary = {"plate": 0.0, "silicon": 1.0, "circuit": 1.0, "module": 1.0, "wire": 0.0, "motor": 0.0, "arm": 1.0}
	var errors: Array[String] = []
	for map: FreeMap in FreeMap.load_all(errors):
		var game: Game = _start(map.id)
		var offered: Array[Challenge] = game.challenges.get_offered()
		check(offered.any(func(challenge: Challenge) -> bool: return challenge.chapter == map.challenge_rank), "des défis nouveaux sur %s" % map.id)
		check_equal(offered[0].chapter, map.challenge_rank, "ceux de la carte d'abord")
		for challenge: Challenge in offered:
			var needed: Vector2 = Vector2.ZERO
			for condition: Dictionary in challenge.conditions:
				if condition["goal"] == "houses":
					check(condition["at_least"] <= game.village.get_houses().size(), "maisons pour %s sur %s" % [challenge.id, map.id])
				elif condition["goal"] in ["orders", "order_streak"]:
					check(game.factory.buildings.values().any(func(building: Building) -> bool: return building.type.id == VillageSystem.MARKET), "marché")
				elif condition["goal"] == "rate":
					needed += Vector2(metal[condition["item"]], silicon[condition["item"]]) * condition["at_least"]
			check(needed.x <= _get_supply(game, &"extractor") and needed.y <= _get_supply(game, &"drill"), "gisements pour %s sur %s" % [challenge.id, map.id])


func test_free_challenge_is_paid_once_and_saved() -> void:
	var runner: Node = _make_runner()
	runner.start_free(&"factory")
	runner.factory.credits = 5000
	runner.factory.place(&"relay", Vector2i(12, 2), 0)
	for x: int in 8:
		runner.factory.place(&"generator", Vector2i(8 + x, 0), 0)
	_run(runner._game, 2.0)
	check(runner.network.energy_produced < 80 and runner.challenges.done.is_empty(), "pas encore : %d" % runner.network.energy_produced)
	runner.factory.place(&"generator", Vector2i(16, 0), 0)
	var before: int = runner.factory.credits
	_run(runner._game, 5.0)
	check_equal(runner.challenges.done, [&"free_energy"] as Array[StringName], "réussi, énergie %d" % runner.network.energy_produced)
	check_equal(runner.factory.credits - before, runner.challenges.find(&"free_energy").reward, "payé une fois")
	check(runner.save_game() and runner.start_free_saved(), "reprise")
	check_equal(runner.challenges.done, [&"free_energy"] as Array[StringName], "gardé")
	_free_runner(runner)


func test_a_free_save_from_before_the_challenges_still_opens() -> void:
	var runner: Node = _make_runner()
	runner.start_free(&"factory")
	var values: Dictionary = runner._game.save_state()
	values.erase("challenges")
	SaveFile.write(values, PATH)
	var text: String = FileAccess.get_file_as_string(PATH).replace("\"version\":%d" % SaveFile.VERSION, "\"version\":11")
	var file: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	check(runner.start_free_saved() and runner.challenges.done.is_empty(), "ancienne partie libre")
	_free_runner(runner)
