extends TestCase
## Chapitre 2 : la carte s'ouvre autour de l'usine, le village s'éclaire, et le chapitre se termine.

const TICK: float = 0.1
const LIMIT_SECONDS: float = 900.0
## Un joueur attentif répare ce que les habitants cassent, sans être à la seconde.
const REPAIR_TICKS: int = 100
## Objets par minute d'une seule ligne tenue par des ouvriers.
const SMALL_RATE: float = 4.0
const SMALL_FOOTING: int = 30
const PATH: String = "user://test_village.json"

var _config: SimulationConfig = SimulationConfig.load_from_file()
var _game: Game
var _factory: FactorySystem


func _run(seconds: float) -> void:
	for i: int in roundi(seconds / TICK):
		_game.simulation.advance(TICK)


func _place(type_id: StringName, cell: Vector2i, rotation_steps: int = 0) -> Building:
	_wait_credits(_factory.catalog.types[type_id].cost)
	var building: Building = _factory.place(type_id, cell, rotation_steps)
	check(building != null, "%s posé en %s (%s, %d crédits)" % [type_id, cell, _factory.check_placement(type_id, cell), _factory.credits])
	return building


func _line(from: Vector2i, count: int, rotation_steps: int) -> void:
	for i: int in count:
		_place(&"conveyor", from + Building.DIRECTIONS[rotation_steps] * i, rotation_steps)


# Usine telle que le chapitre 1 la laisse, avec des items en route.
func _finish_first_chapter() -> void:
	_game = Game.new(_config, 5)
	_factory = _game.factory
	_factory.locked.clear()
	_factory.credits = 5000
	_place(&"relay", Vector2i(7, 2))
	_place(&"relay", Vector2i(6, 7))
	for row: int in [4, 9]:
		_place(&"extractor", Vector2i(3, row))
		_line(Vector2i(4, row), 5, 0)
		_place(&"smelter", Vector2i(9, row))
	_line(Vector2i(10, 4), 4, 0)
	_line(Vector2i(14, 4), 2, 1)
	_line(Vector2i(14, 6), 7, 0)
	_line(Vector2i(10, 9), 11, 0)
	_line(Vector2i(21, 9), 2, 3)
	for cell: Vector2i in [Vector2i(8, 0), Vector2i(12, 2), Vector2i(12, 0)]:
		_place(&"generator", cell)
	for cell: Vector2i in [Vector2i(3, 4), Vector2i(9, 4), Vector2i(3, 9)]:
		_factory.set_operator(_factory.get_building_at(cell).id, Building.ROBOT)
	_factory.delivered = {&"metal": 5, &"plate": 100}
	_run(60.0)
	# La cadence du chapitre 1 est jouée pour de vrai dans test_story.gd.
	for objective: Objective in _game.story.objectives:
		objective.conditions.clear()
		if objective.goal in [&"rate", &"energy", &"linked", &"trucks", &"hauled"]:
			objective.goal = &"always"
			objective.amount = 1.0
			objective.hold_seconds = 0.0
	for objective: Objective in _game.story.objectives:
		_run(1.0)
	check(_game.story.is_finished(), "chapitre 1 terminé")


func _open_village() -> void:
	_finish_first_chapter()
	_game = Game.new(_config, 6, true, _game.save_for_next_chapter())
	check_equal(_game.errors, [] as Array[String], "ouverture")
	_factory = _game.factory


# Relais jusqu'aux premières maisons.
func _reach_village() -> void:
	for cell: Vector2i in [Vector2i(15, 2), Vector2i(21, 3), Vector2i(27, 3), Vector2i(33, 3), Vector2i(39, 3), Vector2i(45, 3),
			Vector2i(51, 3), Vector2i(57, 3), Vector2i(63, 3)]:
		_place(&"relay", cell)
	for x: int in [30, 36, 42]:
		_place(&"generator", Vector2i(x, 1))


# Une fonderie de la carrière charge un camion pour le marché du village.
func _open_line() -> void:
	_place(&"extractor", Vector2i(59, 3))
	_place(&"smelter", Vector2i(60, 3))
	var from: Building = _place(&"dock", Vector2i(61, 3))
	var to: Building = _place(&"dock", Vector2i(63, 9))
	_line(Vector2i(64, 9), 7, 0)
	_line(Vector2i(71, 9), 2, 3)
	_line(Vector2i(71, 7), 3, 2)
	_wait_credits(_game.transport.truck_cost)
	check(_game.transport.add_line(from, to) != null, "ligne de camions")


func _finish(id: StringName) -> void:
	check_equal(_game.story.get_objective().id, id, "objectif en cours")
	# Sa seule ligne : la même part réduite que dans _finish_rate.
	for condition: Dictionary in _game.story.get_objective().conditions:
		if condition["goal"] == "rate":
			condition["at_least"] = SMALL_RATE
	for i: int in roundi(LIMIT_SECONDS / TICK):
		if _game.story.is_finished() or _game.story.get_objective().id != id:
			return
		if i % REPAIR_TICKS == 0:
			_repair_everything()
			_accept_order()
		_game.simulation.advance(TICK)
	check(false, "objectif jamais atteint : %s (%.0f), énergie %d sur %d" % [id, _game.story.get_progress(), _game.network.energy_used, _game.network.energy_produced])


# La seule ligne de ce joueur livre peu : les fondations lui demandent moins de plaques, comme pour _finish_rate.
func _shrink_footing() -> void:
	var work: WorksSystem.Work = _game.works.works[&"water_tower"]
	work.stages[0][&"plate"] = SMALL_FOOTING
	work.site.needs[&"plate"] = SMALL_FOOTING


# Ce joueur n'a pas de ligne de silicium ni de circuits vers ses chantiers : ils lui sont donnés.
func _supply_work(id: StringName, stage: int) -> void:
	var work: WorksSystem.Work = _game.works.works[id]
	while work.stage < stage:
		for item: StringName in work.get_needs().keys():
			if work.stage < stage and work.site.needs[item] > 0:
				_factory._accept(work.site, null, item, 0)


# La seule ligne de ce joueur ne suffit pas aux cadences du jeu : il tient ici sa part, aussi longtemps que demandé.
# test_economy.gd vérifie que chaque carte porte la cadence entière.
func _finish_rate(id: StringName) -> void:
	_game.story.get_objective().amount = SMALL_RATE
	_finish(id)


func test_opening_keeps_the_factory() -> void:
	_finish_first_chapter()
	var before: Dictionary = JSON.parse_string(JSON.stringify(_game.save_state(), "", false, true))
	var old: Game = _game
	_game = Game.new(_config, 6, true, old.save_for_next_chapter())
	check_equal(_game.errors, [] as Array[String], "ouverture")
	var after: Dictionary = JSON.parse_string(JSON.stringify(_game.save_state(), "", false, true))
	check_equal(after["factory"]["credits"], before["factory"]["credits"], "crédits")
	check_equal(after["factory"]["items"], before["factory"]["items"], "items en route")
	check_equal(after["factory"]["buildings"].slice(0, before["factory"]["buildings"].size()), before["factory"]["buildings"], "bâtiments")
	check_equal(after["network"]["links"], before["network"]["links"], "câbles")
	check_equal(_game.village.get_houses().size(), 8, "maisons")
	check_equal(_game.factory.zone.size, Vector2i(78, 16), "taille de la carte")
	check_equal(_game.story.unlocked.size(), old.story.unlocked.size(), "textes gardés")
	check_equal(_game.story.get_objective().id, &"first_house", "premier objectif")


# Ce joueur n'accepte que ce que sa seule ligne livre au marché.
func _accept_order() -> void:
	var has_workshop: bool = _factory.buildings.values().any(func(building: Building) -> bool: return building.type.id == &"workshop")
	if _game.orders.item == (&"module" if has_workshop else &"circuit"):
		_game.orders.accept()
	else:
		_game.orders.ask_another()


# Achète les améliorations les moins chères, sauf celles qui inquiètent.
func _buy_upgrades(count: int) -> void:
	for upgrade: Upgrade in _game.upgrades.get_offered():
		if _game.upgrades.owned.size() < count and upgrade.mistrust <= 0.0 and not upgrade.id in _game.upgrades.owned:
			_wait_credits(upgrade.cost)
			check(_game.upgrades.buy(upgrade.id), "amélioration %s" % upgrade.id)


func test_second_chapter_can_be_finished() -> void:
	_open_village()
	_factory.credits = 1500
	_reach_village()
	_finish(&"first_house")
	_place(&"relay", Vector2i(69, 4))
	_finish(&"lit_street")
	_open_line()
	_finish(&"fair_trade")
	check(not _factory.locked.has(&"drill"), "foreuse débloquée")
	_place(&"drill", Vector2i(75, 6), 2)
	_line(Vector2i(74, 6), 3, 2)
	_line(Vector2i(71, 6), 3, 2)
	_line(Vector2i(68, 6), 1, 1)
	_finish(&"first_silicon")
	_factory.remove(_factory.get_building_at(Vector2i(71, 6)).id)
	for x: int in [70, 69]:
		_factory.remove(_factory.get_building_at(Vector2i(x, 7)).id)
	_factory.rotate_building(_factory.get_building_at(Vector2i(71, 7)).id, 3)
	_place(&"assembler", Vector2i(71, 6), 2)
	_finish(&"first_circuits")
	_finish(&"village_orders")
	# Une part des plaques quitte la ligne du marché pour le chantier voisin.
	_factory.remove(_factory.get_building_at(Vector2i(68, 9)).id)
	_place(&"splitter_3", Vector2i(68, 9))
	_shrink_footing()
	_finish(&"tower_footing")
	for cell: Vector2i in [Vector2i(60, 3), Vector2i(75, 6), Vector2i(71, 6)]:
		_wait_credits(_factory.catalog.operator_costs[Building.ROBOT])
		check(_factory.set_operator(_factory.get_building_at(cell).id, Building.ROBOT), "robot en %s" % cell)
	_finish(&"village_shift")
	_supply_work(&"water_tower", 2)
	_finish(&"tower_tank")
	for cell: Vector2i in [Vector2i(14, 1), Vector2i(16, 1), Vector2i(14, 3)]:
		_place(&"generator", cell)
	_place(&"relay", Vector2i(71, 10))
	_repair_everything()
	_finish(&"whole_village")
	_buy_upgrades(1)
	_finish(&"village_upgrade")
	_supply_work(&"water_tower", 3)
	_finish(&"tower_pumps")
	_finish_rate(&"village_circuits")
	check(_game.story.is_finished(), "chapitre terminé")
	check_equal(_game.story.unlocked.back().type, StoryEntry.ENDING, "la fin est le dernier texte")
	check_equal(_factory.locked.keys(), [&"workshop", &"wire_mill", &"winder", &"arm_line", &"sand_pit", &"glass_furnace", &"mast", &"pylon"] as Array[StringName], "il ne manque que les chapitres suivants")


func _wait_credits(amount: int) -> void:
	for i: int in roundi(LIMIT_SECONDS / TICK):
		if _factory.credits >= amount:
			return
		_game.simulation.advance(TICK)


func _repair_everything() -> void:
	for link: NetworkLink in _game.network.links.values():
		_game.network.repair_link(link.id)
	for building: Building in _factory.buildings.values():
		if building.is_broken():
			_factory.repair_building(building.id)
	for line: TransportLine in _game.transport.lines:
		for truck: Truck in line.trucks:
			_game.transport.repair_truck(truck)


func test_house_calms_then_outage_worries() -> void:
	_open_village()
	_factory.credits = 2000
	_reach_village()
	_run(1.0)
	check_equal(_game.village.count_served(), 2, "deux maisons à portée")
	_game.mistrust.scar = 0.0
	_game.mistrust.value = 45.0
	_game.village.step(1, 60.0)
	check(absf(_game.mistrust.value - 44.5) < 0.001, "0,25 %% par maison et par minute (%.3f)" % _game.mistrust.value)
	for link: NetworkLink in _game.network.links.values():
		if Vector2i(57, 3) in [link.from.cell, link.to.cell]:
			_game.network.cut_link(link.id)
	_run(10.0)
	check_equal(_game.village.outages, 0, "le temps de réparer")
	_run(10.0)
	check_equal(_game.village.outages, 2, "deux reproches")
	_run(60.0)
	check_equal(_game.village.outages, 2, "une seule fois par panne")
	_repair_everything()
	_run(1.0)
	check_equal(_game.village.count_served(), 2, "rallumées")


func test_people_do_not_blame_their_own_blackout() -> void:
	_open_village()
	_factory.credits = 2000
	_reach_village()
	_run(1.0)
	_game.network.set_dark_area(Rect2i(62, 0, 16, 14))
	_run(40.0)
	check_equal(_game.village.count_served(), 0, "éteintes")
	check_equal(_game.village.outages, 0, "aucun reproche")


func test_overload_turns_houses_off() -> void:
	_open_village()
	_factory.credits = 2000
	_reach_village()
	_run(1.0)
	for building: Building in _factory.buildings.values():
		if building.type.id == &"generator":
			_factory.break_building(building.id)
	_run(1.0)
	check(_game.network.get_energy_ratio() < 1.0, "surcharge")
	check_equal(_game.village.count_served(), 0, "maisons éteintes")


func test_market_pays_half_and_calms() -> void:
	_open_village()
	_game.mistrust.scar = 0.0
	_game.mistrust.value = 50.0
	var credits: int = _factory.credits
	_factory._deliver(_factory.get_building_at(Vector2i(68, 7)), &"circuit")
	check_equal(_factory.credits - credits, 7, "moitié prix")
	check(absf(_game.mistrust.value - 49.6) < 0.001, "méfiance")
	check_equal(_factory.shared[&"circuit"], 1, "livraison au village comptée")


# Un bras rapporte, mais inquiète plus que la livraison n'apaise, à l'usine comme au marché.
func test_delivered_arms_worry() -> void:
	_open_village()
	for cell: Vector2i in [Vector2i(21, 6), Vector2i(68, 7)]:
		_game.mistrust.scar = 0.0
		_game.mistrust.value = 0.0
		_factory._deliver(_factory.get_building_at(cell), &"arm")
		check(_game.mistrust.value > 0.0, "méfiance en %s (%.2f)" % [cell, _game.mistrust.value])
		_game.mistrust.value = 50.0
		_factory._deliver(_factory.get_building_at(cell), &"arm")
		check(_game.mistrust.value >= 50.0, "méfiance haute en %s (%.2f)" % [cell, _game.mistrust.value])


func test_too_many_gifts_become_a_habit() -> void:
	_open_village()
	_game.mistrust.scar = 0.0
	_game.mistrust.value = 50.0
	for i: int in 30:
		_factory._deliver(_factory.get_building_at(Vector2i(68, 7)), &"plate")
	check(absf(_game.mistrust.value - 46.0) < 0.001, "dix cadeaux rassurent, pas trente (%.2f)" % _game.mistrust.value)
	check_equal(_factory.shared[&"plate"], 30, "tous comptent pour les objectifs")


func test_deposits_are_not_interchangeable() -> void:
	_open_village()
	_factory.locked.clear()
	_factory.credits = 1000
	check_equal(_factory.check_placement(&"extractor", Vector2i(76, 5)), FactorySystem.NO_DEPOSIT, "extracteur sur silicium")
	check_equal(_factory.check_placement(&"drill", Vector2i(2, 3)), FactorySystem.NO_DEPOSIT, "foreuse sur métal")
	check_equal(_factory.check_placement(&"drill", Vector2i(76, 5)), FactorySystem.VALID, "foreuse sur silicium")


func test_village_state_is_saved() -> void:
	_open_village()
	_factory.credits = 2000
	_reach_village()
	_run(5.0)
	_game.network.cut_link(_game.network.links.values().back().id)
	_run(6.0)
	SaveFile.write(_game.save_state(), PATH)
	var errors: Array[String] = []
	var copy: Game = Game.new(_config, 1, true, SaveFile.read(PATH, Game.SAVE_SCHEMA, errors))
	SaveFile.remove(PATH)
	check_equal(errors + copy.errors, [] as Array[String], "lecture")
	check_equal(copy.chapter, 2, "chapitre")
	check_equal(copy.village.save_state()["houses"].size(), 8, "maisons")
	_run(20.0)
	for i: int in 200:
		copy.simulation.advance(TICK)
	check_equal(copy.village.outages, _game.village.outages, "reproches")
	check(absf(copy.mistrust.value - _game.mistrust.value) < 0.0001, "méfiance")


func test_first_version_saves_are_upgraded() -> void:
	_finish_first_chapter()
	var values: Dictionary = JSON.parse_string(JSON.stringify(_game.save_state(), "", false, true))
	values.erase("chapter")
	values.erase("village")
	values.erase("union")
	values.erase("militia")
	values.erase("inspection")
	values["story"].erase("delivered_before")
	values["story"].erase("shared_before")
	values["story"].erase("decision")
	values.erase("offensive")
	values["factory"].erase("shared")
	values["factory"].erase("accounts")
	values["mistrust"].erase("goods_calm")
	values["story"].erase("orders_before")
	values["story"].erase("held_seconds")
	values["version"] = 1
	var file: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(values, "", false, true))
	file.close()
	var errors: Array[String] = []
	var read: Dictionary = SaveFile.read(PATH, Game.SAVE_SCHEMA, errors)
	SaveFile.remove(PATH)
	check_equal(errors, [] as Array[String], "lecture")
	var copy: Game = Game.new(_config, 1, true, read)
	check_equal(copy.errors, [] as Array[String], "reprise")
	check_equal(copy.chapter, 1, "chapitre 1")
	check(copy.story.is_finished() and copy.has_next_chapter(), "la suite peut s'ouvrir")
