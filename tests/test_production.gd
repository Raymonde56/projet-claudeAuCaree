extends TestCase
## Mesures de production, causes d'attente et défis.

const TICK: float = 0.1
const PATH: String = "user://test_production.json"

var _config: SimulationConfig = SimulationConfig.load_from_file()
var _game: Game
var _factory: FactorySystem


func _start() -> void:
	_game = Game.new(_config, 3)
	check_equal(_game.errors, [] as Array[String], "ouverture")
	_factory = _game.factory
	_factory.locked.clear()
	_factory.credits = 5000


func _run(seconds: float) -> void:
	for i: int in roundi(seconds / TICK):
		_game.simulation.advance(TICK)


func _place(type_id: StringName, cell: Vector2i, rotation_steps: int = 0) -> Building:
	var building: Building = _factory.place(type_id, cell, rotation_steps)
	check(building != null, "%s posé en %s" % [type_id, cell])
	return building


func _line(from: Vector2i, count: int, rotation_steps: int) -> void:
	for i: int in count:
		_place(&"conveyor", from + Building.DIRECTIONS[rotation_steps] * i, rotation_steps)


# Un extracteur (60 par minute) pour une fonderie qui n'en prend que 40, jusqu'à la livraison.
func _build_line() -> void:
	_place(&"relay", Vector2i(7, 2))
	_place(&"relay", Vector2i(6, 7))
	_place(&"extractor", Vector2i(3, 4))
	_line(Vector2i(4, 4), 5, 0)
	_place(&"smelter", Vector2i(9, 4))
	_line(Vector2i(10, 4), 4, 0)
	_line(Vector2i(14, 4), 2, 1)
	_line(Vector2i(14, 6), 7, 0)


func test_rates_cover_the_last_minute() -> void:
	_start()
	_build_line()
	_run(180.0)
	# La fenêtre couvre 55 à 60 secondes.
	check(_game.stats.get_produced(&"metal") in range(35, 42), "métal produit (%d)" % _game.stats.get_produced(&"metal"))
	check(_game.stats.get_delivered(&"plate") in range(16, 22), "plaques livrées (%d)" % _game.stats.get_delivered(&"plate"))
	_factory.remove(_factory.get_building_at(Vector2i(3, 4)).id)
	_run(90.0)
	check_equal(_game.stats.get_produced(&"metal"), 0, "plus rien depuis une minute")


func test_causes_point_at_the_bottleneck() -> void:
	_start()
	# Extracteur ralenti : c'est lui, et pas la fonderie, qui doit limiter la ligne.
	_factory.catalog.types[&"extractor"].recipe_seconds = 1.5
	_build_line()
	_factory.set_operator(_factory.get_building_at(Vector2i(9, 4)).id, Building.ROBOT)
	_run(120.0)
	check_equal(_game.stats.find_cause(&"extractor")[0], ProductionStats.NONE, "extracteur occupé")
	check_equal(_game.stats.find_cause(&"smelter"), [ProductionStats.TOO_FEW_MAKERS, &"metal"] as Array[StringName], "il faut un autre extracteur")
	_factory.remove(_factory.get_building_at(Vector2i(6, 4)).id)
	_run(120.0)
	check_equal(_game.stats.find_cause(&"extractor")[0], ProductionStats.FULL_OUTPUT, "le métal ne part plus")
	check_equal(_game.stats.find_cause(&"smelter"), [ProductionStats.BADLY_ROUTED, &"metal"] as Array[StringName], "ligne interrompue")


func test_unlinked_machine_is_reported() -> void:
	_start()
	_place(&"smelter", Vector2i(20, 12))
	_run(60.0)
	check_equal(_game.stats.find_cause(&"smelter")[0], ProductionStats.UNLINKED, "sans réseau")
	check_equal(_game.stats.count_machines(&"drill"), 0, "aucune foreuse")


func test_challenge_is_paid_once() -> void:
	_start()
	_game.mistrust.value = 50.0
	for i: int in 6:
		var machine: Building = _place(&"smelter", Vector2i(8 + i, 11))
		if i < 3:
			_factory.set_operator(machine.id, Building.ROBOT)
	_run(2.0)
	check(not &"mixed_crew" in _game.challenges.done, "méfiance trop haute")
	_game.mistrust.scar = 0.0
	_game.mistrust.value = 10.0
	var credits: int = _factory.credits
	_run(3.0)
	check_equal(_game.challenges.done, [&"mixed_crew"] as Array[StringName], "réussi une seule fois")
	# Pendant ces trois secondes, trois ouvriers touchent aussi leur salaire.
	check_equal(_factory.credits, credits + _game.challenges.find(&"mixed_crew").reward - 1, "prime")


func test_only_known_chapters_are_offered() -> void:
	_start()
	check(_game.challenges.get_open().all(func(challenge: Challenge) -> bool: return challenge.chapter == 1), "chapitre 1")
	check_equal(_game.challenges.get_open().size(), 3, "trois défis")


# Le défi « Toutes les voix » cite un nombre : il doit suivre les fichiers de l'histoire.
func test_journal_challenge_matches_the_story() -> void:
	_start()
	# Deux journaux du même nom n'en feraient qu'un dans la partie, et le défi deviendrait impossible.
	var names: Dictionary[String, bool] = {}
	for chapter: Chapter in _game.chapters:
		var errors: Array[String] = []
		for journal: Dictionary in JsonFile.load_dictionary(chapter.story_path, StorySystem.SCHEMA, errors)["journals"]:
			check(not names.has(journal["id"]), "journal « %s » en double" % journal["id"])
			names[journal["id"]] = true
	check_equal(int(_game.challenges.find(&"all_voices").conditions[0]["at_least"]), names.size(), "nombre de journaux")


func test_stats_and_challenges_are_saved() -> void:
	_start()
	_build_line()
	_run(100.0)
	_game.challenges.done.append(&"old_voices")
	SaveFile.write(_game.save_state(), PATH)
	var errors: Array[String] = []
	var copy: Game = Game.new(_config, 1, true, SaveFile.read(PATH, Game.SAVE_SCHEMA, errors))
	SaveFile.remove(PATH)
	check_equal(errors + copy.errors, [] as Array[String], "lecture")
	for item: StringName in [&"metal", &"plate"]:
		check_equal(copy.stats.get_produced(item), _game.stats.get_produced(item), "produit : %s" % item)
		check_equal(copy.stats.get_delivered(item), _game.stats.get_delivered(item), "livré : %s" % item)
	check_equal(copy.challenges.done, [&"old_voices"] as Array[StringName], "défis")


# Tout l'argent parti en robots : le noyau récupère de quoi reconstruire une ligne, mais pas davantage.
func test_nobody_stays_ruined() -> void:
	_start()
	_factory.credits = 0
	_run(300.0)
	check_equal(_factory.credits, _factory.catalog.salvage_below, "ferraille")
