extends TestCase
## Grand chantier du village : étapes payées en marchandises, effets, sauvegarde et anciennes parties.

const PATH: String = "user://test_chantier.json"
const TOWER: StringName = &"water_tower"
const VILLAGE: int = 2
const CITY: int = 3

var _config: SimulationConfig = SimulationConfig.load_from_file()
var _game: Game = _open(VILLAGE)
var _work: WorksSystem.Work = _game.works.works[TOWER]


func _open(chapter: int) -> Game:
	var values: Dictionary = Game.new(_config, 3).save_for_next_chapter()
	values["chapter"] = float(chapter)
	return Game.new(_config, 4, true, values)


func _give(item: StringName, amount: int, game: Game = _game) -> void:
	var site: Building = game.works.works[TOWER].site
	for i: int in amount:
		if game.factory._can_accept(site, null, item):
			game.factory._accept(site, null, item, 0)


func _finish_stage() -> void:
	for item: StringName in _work.get_needs():
		_give(item, _work.get_needs()[item])


func test_a_stage_takes_only_what_it_needs() -> void:
	check(_game.factory._can_accept(_work.site, null, &"plate"), "les fondations demandent des plaques")
	check(not _game.factory._can_accept(_work.site, null, &"silicon"), "mais pas de silicium")
	_give(&"plate", 239)
	check_equal(_work.stage, 0, "il en manque une")
	_give(&"plate", 1)
	check_equal(_work.stage, 1, "première étape finie")
	check(_game.factory._can_accept(_work.site, null, &"silicon"), "la cuve demande du silicium")
	_give(&"silicon", 500)
	check(not _game.factory._can_accept(_work.site, null, &"silicon"), "une ressource complète est refusée")
	check(_game.factory._can_accept(_work.site, null, &"plate"), "les plaques passent encore")


func test_goods_are_not_paid() -> void:
	var credits: int = _game.factory.credits
	_give(&"plate", 100)
	check_equal(_game.factory.credits, credits, "rien n'est payé")
	check_equal(_game.factory.delivered.get(&"plate", 0), 0, "ni compté comme une livraison")


func test_a_belt_feeds_the_site_from_any_side() -> void:
	for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var game: Game = _open(VILLAGE)
		game.factory.credits = 1000
		var site: Building = game.works.works[TOWER].site
		var steps: int = 0
		while Building.DIRECTIONS[steps] != -side:
			steps += 1
		check(game.factory.place(&"conveyor", site.cell + side, steps) != null, "tapis posé")
		var belt: Building = game.factory.get_building_at(site.cell + side)
		game.factory.update_layout()
		check(site.feeders == ([belt] as Array[Building]), "le tapis mène au chantier depuis %s" % side)


func test_each_stage_reassures_and_the_tower_changes_the_houses() -> void:
	_game.mistrust.add(50.0)
	var before: float = _game.mistrust.value
	_finish_stage()
	check(_game.mistrust.value < before, "une étape rassure")
	check_equal(_game.village.calm_share, 1.0, "pas d'effet avant la fin")
	_finish_stage()
	_finish_stage()
	check(_work.is_finished(), "ouvrage fini")
	check(_work.get_needs().is_empty() and not _game.factory._can_accept(_work.site, null, &"plate"), "il n'accepte plus rien")
	check(_game.village.calm_share > 1.0, "les maisons calment davantage")
	check(_game.village.outage_share > 1.0, "une panne est reprochée plus fort")


func test_the_site_is_saved() -> void:
	_finish_stage()
	_give(&"silicon", 30)
	SaveFile.write(_game.save_state(), PATH)
	var errors: Array[String] = []
	var copy: Game = Game.new(_config, 1, true, SaveFile.read(PATH, Game.SAVE_SCHEMA, errors))
	SaveFile.remove(PATH)
	check_equal(errors + copy.errors, [] as Array[String], "lecture")
	var work: WorksSystem.Work = copy.works.works[TOWER]
	check_equal([work.stage, work.get_used(&"silicon"), work.get_used(&"plate")], [1, 30, 0], "même avancement")
	_give(&"silicon", 90, copy)
	_give(&"plate", 200, copy)
	check_equal(work.stage, 2, "la suite continue")


func test_a_finished_tower_keeps_its_effects_after_loading() -> void:
	for i: int in 3:
		_finish_stage()
	SaveFile.write(_game.save_state(), PATH)
	var errors: Array[String] = []
	var copy: Game = Game.new(_config, 1, true, SaveFile.read(PATH, Game.SAVE_SCHEMA, errors))
	SaveFile.remove(PATH)
	check(copy.works.works[TOWER].is_finished(), "toujours en service")
	check_equal(copy.village.calm_share, _game.village.calm_share, "même effet")


# Une partie commencée avant les chantiers peut avoir construit au même endroit : rien n'est détruit.
func test_an_occupied_cell_moves_the_site() -> void:
	var cell: Vector2i = _work.site.cell
	_game.factory.buildings.erase(_work.site.id)
	_game.factory._by_cell.erase(cell)
	_game.factory._add_building(_game.factory.catalog.types[&"smelter"], cell, 0)
	_game.factory.add_missing_buildings()
	check_equal(_game.factory.get_building_at(cell).type.id, &"smelter", "la fonderie reste")
	var sites: Array = _game.factory.buildings.values().filter(func(building: Building) -> bool: return building.type.id == TOWER)
	check_equal(sites.size(), 1, "un seul chantier")
	check(sites[0].cell.distance_to(cell) < 2.0, "ouvert juste à côté")
	_game.factory.add_missing_buildings()
	check_equal(_game.factory.buildings.values().filter(func(building: Building) -> bool: return building.type.id == TOWER).size(), 1, "toujours un seul")


func test_the_first_chapter_has_no_site() -> void:
	check(Game.new(_config, 1).works.works.is_empty(), "pas de chantier avant le village")


# Le modèle doit fournir au moins un morceau par étape, et tout montrer à la fin.
func test_the_tower_rises_piece_by_piece() -> void:
	var machines: MachinesView = MachinesView.new()
	machines.setup(_game.factory, _game.network)
	var view: WorksView = WorksView.new()
	view.setup(_game.works, machines)
	var counts: Array[int] = [_count_visible(view)]
	for i: int in 3:
		_finish_stage()
		for frame: int in 20:
			view.refresh(0.1)
		counts.append(_count_visible(view))
	check_equal(counts, [0, 4, 8, 12] as Array[int], "quatre morceaux par étape")
	check(not machines.get_model(_work.site.id).get_part(WorksView.SCAFFOLD).visible, "échafaudage démonté à la fin")
	for piece: WorksView.Piece in view._pieces[TOWER]:
		check(absf(piece.mesh.position.y) < 0.001, "morceau posé à sa place")
	view.free()
	machines.free()


func _count_visible(view: WorksView) -> int:
	return view._pieces[TOWER].filter(func(piece: WorksView.Piece) -> bool: return piece.mesh.visible).size()


func test_the_school_trains_workers_and_their_strikes() -> void:
	var game: Game = _open(CITY)
	var work: WorksSystem.Work = game.works.works[&"school"]
	var speed: float = game.factory.catalog.operator_speeds[Building.HUMAN]
	game.union._start_strike()
	var strike: float = game.union.time_left
	for stage: Dictionary in work.stages:
		check(is_equal_approx(game.factory.catalog.operator_speeds[Building.HUMAN], speed), "aucun effet avant la fin")
		for item: StringName in stage:
			for i: int in stage[item]:
				game.factory._accept(work.site, null, item, 0)
	check(work.is_finished(), "école ouverte")
	check(is_equal_approx(game.factory.catalog.operator_speeds[Building.HUMAN], speed * 1.25), "ouvriers formés")
	game.union._start_strike()
	check_equal(game.union.time_left, strike * 2.0, "grèves plus longues")
	var copy: Game = Game.new(_config, 1, true, JSON.parse_string(JSON.stringify(game.save_state(), "", false, true)))
	check_equal(copy.errors, [] as Array[String], "reprise")
	check(is_equal_approx(copy.factory.catalog.operator_speeds[Building.HUMAN], speed * 1.25), "effet compté une seule fois")


# Une partie de la version 17, au chapitre 3, garde son objectif.
func test_older_saves_find_the_school() -> void:
	var expected: Dictionary[int, StringName] = {4: &"union_orders", 5: &"hired_workers", 6: &"both_villages", 7: &"union_upgrades", 8: &"union_modules"}
	for old_index: int in expected:
		var values: Dictionary = JSON.parse_string(JSON.stringify(_open(CITY).save_state(), "", false, true))
		values["version"] = 17
		values["story"]["objective"] = old_index
		values["works"]["works"] = values["works"]["works"].filter(func(entry: Dictionary) -> bool: return entry["id"] != "school")
		values["factory"]["buildings"] = values["factory"]["buildings"].filter(func(entry: Dictionary) -> bool: return entry["type"] != "school")
		var file: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
		file.store_string(JSON.stringify(values, "", false, true))
		file.close()
		var errors: Array[String] = []
		var copy: Game = Game.new(_config, 1, true, SaveFile.read(PATH, Game.SAVE_SCHEMA, errors))
		SaveFile.remove(PATH)
		check_equal(errors + copy.errors, [] as Array[String], "lecture")
		check_equal(copy.story.get_objective().id, expected[old_index], "ancien rang %d" % old_index)
		check(copy.works.works.has(&"school"), "un chantier l'attend")


# Une partie de la version 15 garde son objectif, et trouve un chantier neuf.
func test_older_saves_get_a_new_site_and_keep_their_objective() -> void:
	var expected: Dictionary[int, StringName] = {5: &"village_orders", 6: &"village_shift", 7: &"whole_village", 9: &"village_circuits"}
	for old_index: int in expected:
		var values: Dictionary = JSON.parse_string(JSON.stringify(_game.save_state(), "", false, true))
		values["version"] = 15
		values["story"]["objective"] = old_index
		values.erase("works")
		values["factory"]["buildings"] = values["factory"]["buildings"].filter(func(entry: Dictionary) -> bool: return entry["type"] != TOWER)
		var file: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
		file.store_string(JSON.stringify(values, "", false, true))
		file.close()
		var errors: Array[String] = []
		var copy: Game = Game.new(_config, 1, true, SaveFile.read(PATH, Game.SAVE_SCHEMA, errors))
		SaveFile.remove(PATH)
		check_equal(errors + copy.errors, [] as Array[String], "lecture")
		check_equal(copy.story.get_objective().id, expected[old_index], "ancien rang %d" % old_index)
		check_equal(copy.works.count_stages(TOWER), 0, "chantier neuf")
