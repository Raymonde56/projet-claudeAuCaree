extends TestCase
## Argent et cadences : demande limitée, salaires, débits à tenir, et reprise des parties d'avant.

const TICK: float = 0.1
const PATH: String = "user://test_economy.json"
const MARKET_CELL: Vector2i = Vector2i(68, 7)
const DELIVERY_CELL: Vector2i = Vector2i(21, 6)
## Part des gisements qu'une cadence demandée peut occuper, avec des ouvriers seulement.
const DEPOSIT_SHARE: float = 0.75

var _config: SimulationConfig = SimulationConfig.load_from_file()
var _game: Game
var _factory: FactorySystem


# Salle d'essai : la plus grande carte, tout débloqué, aucune histoire.
func _start(credits: int = 1000) -> void:
	_use(Game.new(_config, 3, false))
	_factory.credits = credits


func _use(game: Game) -> void:
	_game = game
	check_equal(_game.errors, [] as Array[String], "ouverture")
	_factory = game.factory


func _run(seconds: float) -> void:
	for i: int in roundi(seconds / TICK):
		_game.simulation.advance(TICK)


# Livre d'un coup et renvoie les crédits gagnés.
func _sell(cell: Vector2i, item: StringName, count: int) -> int:
	var before: int = _factory.credits
	for i: int in count:
		_factory._deliver(_factory.get_building_at(cell), item)
	return _factory.credits - before


func test_a_delivery_point_only_wants_so_much() -> void:
	_start()
	check_equal(_sell(DELIVERY_CELL, &"circuit", 15), 210, "quinze circuits au prix fort")
	check_equal(_sell(DELIVERY_CELL, &"circuit", 10), 28, "les suivants à 20 %")
	check_equal(_factory.accounts.surplus, 10, "surplus compté")
	var point: Building = _factory.get_building_at(DELIVERY_CELL)
	check_equal(_factory.accounts.get_full_items(point.id), [&"circuit"] as Array[StringName], "le quai le dit")
	check_equal(_sell(DELIVERY_CELL, &"plate", 10), 50, "une autre ressource se vend bien")
	check_equal(_sell(MARKET_CELL, &"circuit", 15), 105, "un autre marché aussi, à moitié prix")
	_run(20.0)
	check_equal(_sell(DELIVERY_CELL, &"circuit", 5), 70, "l'appétit revient : cinq en vingt secondes")
	check_equal(_sell(DELIVERY_CELL, &"circuit", 5), 14, "pas davantage")


func test_workers_are_paid_every_minute() -> void:
	_start(20000)
	for x: int in 6:
		_factory.place(&"smelter", Vector2i(10 + x, 13), 0)
	_factory.set_operator(_factory.get_building_at(Vector2i(10, 13)).id, Building.ROBOT)
	var before: int = _factory.credits
	_run(60.0)
	check(absi(before - _factory.credits - 50) <= 1, "cinq ouvriers, un robot (%d)" % (before - _factory.credits))


# Le salaire ne ruine personne : rien sous le plancher, et aucune dette à rembourser ensuite.
func test_wages_never_ruin_anyone() -> void:
	_start(20000)
	for x: int in 6:
		_factory.place(&"smelter", Vector2i(10 + x, 13), 0)
	_factory.credits = 130
	_run(300.0)
	check_equal(_factory.credits, _factory.catalog.wage_floor, "arrêt au plancher")
	_factory.credits = 300
	_run(1.0)
	check(_factory.credits >= 298, "rien de rattrapé (%d)" % _factory.credits)


# Chaque cadence de l'histoire doit tenir sur les gisements de sa carte, sans robot ni amélioration.
func test_every_rate_fits_its_map() -> void:
	var catalog: FactoryCatalog = FactoryCatalog.load_from_file()
	var last: Dictionary[StringName, float] = {}
	var count: int = 0
	for chapter: Chapter in Chapter.load_all([] as Array[String]):
		var errors: Array[String] = []
		var story: Dictionary = JsonFile.load_dictionary(chapter.story_path, StorySystem.SCHEMA, errors)
		var zone: Zone = Zone.load_from_file(chapter.zone_path)
		for objective: Dictionary in story["objectives"]:
			var asked: Array = objective.get("while", []).filter(func(condition: Dictionary) -> bool: return condition["goal"] == "rate")
			if objective["goal"] == "rate":
				asked.append({"item": objective["item"], "at_least": objective["amount"]})
			for rate: Dictionary in asked:
				count += 1
				var item: StringName = StringName(rate["item"])
				check(rate["at_least"] >= last.get(item, 0.0), "%s demande moins que la fois d'avant" % objective["id"])
				last[item] = rate["at_least"]
				_check_deposits(catalog, zone, objective["id"], rate)
	check_equal(count, 18, "cadences demandées")


func _check_deposits(catalog: FactoryCatalog, zone: Zone, id: String, rate: Dictionary) -> void:
	var needs: Dictionary[StringName, float] = {}
	_add_needs(catalog, StringName(rate["item"]), rate["at_least"], needs)
	for raw: StringName in needs:
		# Une veine épuisée ne compte que pour ce qu'il en reste.
		var cells: Array[Vector2i] = zone.get_cells(raw).keys()
		var deposits: float = 0.0
		for cell: Vector2i in cells:
			deposits += zone.vein_left_share if zone.veins.has(cell) else 1.0
		check(needs[raw] <= deposits * DEPOSIT_SHARE, "%s : %.1f machines de %s pour %.1f gisements" % [id, needs[raw], raw, deposits])


# Nombre de machines tenues par des ouvriers sur chaque gisement.
func _add_needs(catalog: FactoryCatalog, item: StringName, per_minute: float, needs: Dictionary[StringName, float]) -> void:
	for type: BuildingType in catalog.types.values():
		if not type.outputs.has(item):
			continue
		var recipes: float = per_minute / type.outputs[item]
		if type.deposit != &"":
			needs[item] = needs.get(item, 0.0) + recipes * type.recipe_seconds / 60.0
		for input: StringName in type.inputs:
			_add_needs(catalog, input, recipes * type.inputs[input], needs)


# Chapitre 1 à son dernier objectif.
func _reach_last_rate() -> StorySystem:
	_use(Game.new(_config, 3))
	var story: StorySystem = _game.story
	story._index = story.objectives.size() - 1
	# Les camions demandés en même temps sont joués pour de vrai dans test_truck_chapter.gd.
	story.get_objective().conditions.clear()
	return story


# Livraisons régulières sans usine : seul le compteur de débit compte ici.
func _deliver_plates(per_second: int, seconds: int) -> void:
	for i: int in seconds:
		for j: int in per_second:
			_factory._deliver(_factory.get_building_at(DELIVERY_CELL), &"plate")
		_run(1.0)


func test_a_rate_must_be_held() -> void:
	var story: StorySystem = _reach_last_rate()
	_deliver_plates(2, 60)
	check(not story.is_finished(), "atteindre la cadence ne suffit pas")
	var left: float = story.get_hold_left()
	check(left > 0.0 and left < 60.0, "décompte entamé (%.0f s)" % left)
	_run(90.0)
	check(story.get_hold_left() > left, "un creux fait reculer le décompte")
	_deliver_plates(3, 130)
	check(story.is_finished(), "tenue assez longtemps")


# Éclairer ne suffit pas : l'usine doit garder sa cadence pendant ce temps.
func test_an_objective_can_ask_for_two_things_at_once() -> void:
	_use(Game.new(_config, 3))
	var values: Dictionary = _game.save_for_next_chapter()
	values["chapter"] = 2
	_use(Game.new(_config, 3, true, values))
	var story: StorySystem = _game.story
	story._index = 1
	var street: Objective = story.get_objective()
	check_equal(street.id, &"lit_street", "objectif du chapitre 2")
	street.goal = &"always"
	street.amount = 1.0
	_run(120.0)
	check_equal(story.get_hold_left(), street.hold_seconds, "rien ne compte sans la production")
	_deliver_plates(3, 90)
	check(story.get_hold_left() < street.hold_seconds, "décompte entamé")
	_deliver_plates(3, 90)
	check(story.get_objective() != street, "les deux tenues ensemble")


func test_held_time_and_accounts_are_saved() -> void:
	var story: StorySystem = _reach_last_rate()
	_deliver_plates(3, 70)
	SaveFile.write(_game.save_state(), PATH)
	var errors: Array[String] = []
	var copy: Game = Game.new(_config, 1, true, SaveFile.read(PATH, Game.SAVE_SCHEMA, errors))
	SaveFile.remove(PATH)
	check_equal(errors + copy.errors, [] as Array[String], "lecture")
	check_equal(copy.story.get_hold_left(), story.get_hold_left(), "temps tenu")
	check_equal(JSON.stringify(copy.factory.accounts.save_state()), JSON.stringify(_factory.accounts.save_state()), "comptes")


## Une partie de la version 13 reprend son chapitre : les commandes déjà tenues ne comptent pas pour lui.
func test_older_save_does_not_count_its_orders_twice() -> void:
	for place: Vector2i in [Vector2i(3, 4), Vector2i(3, 1), Vector2i(6, 11)]:
		var values: Dictionary = Game.new(_config, 3).save_for_next_chapter()
		values["chapter"] = place.x
		values = JSON.parse_string(JSON.stringify(Game.new(_config, 5, true, values).save_state(), "", false, true))
		values["version"] = 13
		if place.x > 5:
			forget_glass_village(values)
		values["orders"]["kept"] = float(place.y)
		values["factory"].erase("accounts")
		values["mistrust"].erase("goods_calm")
		values["story"].erase("orders_before")
		values["story"].erase("held_seconds")
		var file: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
		file.store_string(JSON.stringify(values, "", false, true))
		file.close()
		var errors: Array[String] = []
		_use(Game.new(_config, 1, true, SaveFile.read(PATH, Game.SAVE_SCHEMA, errors)))
		SaveFile.remove(PATH)
		check_equal(errors, [] as Array[String], "lecture")
		var expected: int = 0
		check_equal(int(_game.story.measures.read(&"orders_here", &"")), expected, "chapitre %d, %d commandes" % [place.x, place.y])
