extends TestCase
## Fusionneurs, répartiteurs et trieurs (Issue #62).

const EAST: int = 0
const SOUTH: int = 1
const WEST: int = 2
const NORTH: int = 3
const TICK: float = 0.1
const CENTER: Vector2i = Vector2i(10, 10)

var _factory: FactorySystem


func _start() -> void:
	var zone: Zone = Zone.new()
	zone.size = Vector2i(40, 20)
	zone.start_credits = 100000
	_factory = FactorySystem.new(FactoryCatalog.load_from_file(), zone)


func _line(from: Vector2i, count: int, steps: int) -> void:
	for i: int in count:
		_factory.place(&"conveyor", from + Building.DIRECTIONS[steps] * i, steps)


func _deliver_at(cell: Vector2i) -> Building:
	return _factory._add_building(_factory.catalog.types[&"delivery"], cell, EAST)


## Remplit ces tapis (cellule -> ressources, à tour de rôle) pendant `ticks` ticks.
func _feed(sources: Dictionary, ticks: int) -> void:
	var sent: Dictionary = {}
	for i: int in ticks:
		_factory.update_layout()
		for cell: Vector2i in sources:
			var segment: ConveyorSegment = _factory.get_building_at(cell).segment
			if segment.has_room():
				var items: Array = sources[cell]
				sent[cell] = sent.get(cell, 0) + 1
				segment.push_back(items[sent[cell] % items.size()])
		_factory.step(i + 1, TICK)
		for junction: Building in _factory._junctions:
			if junction.item_sides.size() != junction.segment.items.size():
				check(false, "trajets et items désaccordés")


## Une pièce au centre, un tapis de 4 cases sur chaque sortie. Renvoie la première case de chaque sortie.
func _place_with_exits(type_id: StringName) -> Building:
	var piece: Building = _factory.place(type_id, CENTER, EAST)
	for side: int in piece.type.output_sides:
		_line(CENTER + piece.get_direction_of(side), 4, side)
	return piece


func _count_out(side: int) -> Dictionary[StringName, int]:
	var counts: Dictionary[StringName, int] = {}
	for item: StringName in _factory.get_building_at(CENTER + Building.DIRECTIONS[side]).segment.items:
		counts[item] = counts.get(item, 0) + 1
	return counts


func test_belts_do_not_merge_alone() -> void:
	_start()
	_line(Vector2i(5, 10), 10, EAST)
	_line(Vector2i(10, 6), 4, SOUTH)
	_deliver_at(Vector2i(15, 10))
	_feed({Vector2i(5, 10): [&"metal"], Vector2i(10, 6): [&"plate"]}, 200)
	check(_factory.delivered.get(&"metal", 0) > 0, "la ligne droite livre")
	check_equal(_factory.delivered.get(&"plate", 0), 0, "le tapis de côté ne livre pas")
	check(_factory.get_building_at(Vector2i(10, 9)).is_refused, "tapis signalé")
	check_equal(_factory.get_building_at(Vector2i(10, 6)).segment.items.size(), 11, "sa file attend au bord")


## Le tapis retenu dépend de sa place, pas de l'ordre de construction.
func test_refused_belt_does_not_depend_on_building_order() -> void:
	for order: Array in [[NORTH, SOUTH], [SOUTH, NORTH]]:
		_start()
		_factory.place(&"conveyor", CENTER, EAST)
		for steps: int in order:
			_factory.place(&"conveyor", CENTER - Building.DIRECTIONS[steps], steps)
		_factory.update_layout()
		check(_factory.get_building_at(CENTER + Vector2i.UP).is_refused, "la gauche attend")
		check(not _factory.get_building_at(CENTER + Vector2i.DOWN).is_refused, "la droite passe")


func test_machines_still_drop_on_a_fed_belt() -> void:
	_start()
	_line(Vector2i(5, 10), 10, EAST)
	var smelter: Building = _factory.place(&"smelter", Vector2i(10, 9), SOUTH)
	_deliver_at(Vector2i(15, 10))
	smelter.stock_out[&"plate"] = 2
	_feed({Vector2i(5, 10): [&"metal"]}, 100)
	check_equal(_factory.delivered.get(&"plate", 0), 2, "plaques livrées")


func test_merger_serves_its_inputs_in_turn() -> void:
	for type_id: StringName in [&"merger_2", &"merger_3"]:
		_start()
		_factory.place(type_id, CENTER, EAST)
		_line(CENTER + Vector2i(0, -4), 4, SOUTH)
		_line(CENTER + Vector2i(0, 4), 4, NORTH)
		var sources: Dictionary = {CENTER + Vector2i(0, -4): [&"metal"], CENTER + Vector2i(0, 4): [&"plate"]}
		if type_id == &"merger_3":
			_line(CENTER + Vector2i(-4, 0), 4, EAST)
			sources[CENTER + Vector2i(-4, 0)] = [&"silicon"]
		_line(CENTER + Vector2i.RIGHT, 4, EAST)
		_deliver_at(CENTER + Vector2i(5, 0))
		_feed(sources, 600)
		var amounts: Array = _factory.delivered.values()
		check_equal(amounts.size(), sources.size(), "%s : toutes les entrées passent" % type_id)
		check(amounts.max() - amounts.min() <= 1, "%s partage mal : %s" % [type_id, _factory.delivered])
		check(amounts.reduce(func(a: int, b: int) -> int: return a + b) >= 270, "%s : débit %s" % [type_id, _factory.delivered])


func test_merger_refuses_the_wrong_side() -> void:
	_start()
	_factory.place(&"merger_2", CENTER, EAST)
	_line(CENTER + Vector2i(-3, 0), 3, EAST)
	_feed({CENTER + Vector2i(-3, 0): [&"metal"]}, 60)
	check_equal(_factory.get_building_at(CENTER).segment.items.size(), 0, "rien n'entre par l'arrière d'un double")


func test_splitter_shares_and_skips_missing_exits() -> void:
	_start()
	var piece: Building = _place_with_exits(&"splitter_3")
	for side: int in piece.type.output_sides:
		_deliver_at(CENTER + piece.get_direction_of(side) * 5)
	_line(CENTER + Vector2i(-4, 0), 4, EAST)
	_feed({CENTER + Vector2i(-4, 0): [&"metal"]}, 600)
	var totals: Array = piece.type.output_sides.map(
			func(side: int) -> int: return _factory.get_building_at(CENTER + piece.get_direction_of(side)).segment.total_out)
	check(totals.max() - totals.min() <= 1, "partage : %s" % [totals])
	check(_factory.delivered[&"metal"] >= 270, "débit d'un tapis plein : %s" % _factory.delivered)
	# Une sortie retirée : les deux autres prennent tout.
	_factory.remove(_factory.get_building_at(CENTER + Vector2i.RIGHT).id)
	var before: int = _factory.delivered[&"metal"]
	_feed({CENTER + Vector2i(-4, 0): [&"metal"]}, 200)
	check(_factory.delivered[&"metal"] - before >= 90, "débit à deux sorties : %d" % (_factory.delivered[&"metal"] - before))


## Une sortie bouchée ou très lente ne freine pas l'autre, même si le répartiteur suivant est plein lui aussi.
func test_slow_exit_does_not_hold_the_others() -> void:
	for has_second: bool in [false, true]:
		_start()
		_place_with_exits(&"splitter_2")
		_deliver_at(CENTER + Vector2i(0, 5))
		if has_second:
			_factory.remove(_factory.get_building_at(CENTER + Vector2i(0, -2)).id)
			_factory.place(&"splitter_2", CENTER + Vector2i(0, -2), NORTH)
			_line(CENTER + Vector2i(1, -2), 2, EAST)
		_line(CENTER + Vector2i(-4, 0), 4, EAST)
		_feed({CENTER + Vector2i(-4, 0): [&"metal"]}, 200)
		var before: int = _factory.delivered[&"metal"]
		# La sortie bouchée laisse partir un item toutes les 2 secondes.
		for i: int in 10:
			_feed({CENTER + Vector2i(-4, 0): [&"metal"]}, 20)
			var blocked: ConveyorSegment = _factory.get_building_at(CENTER + Vector2i(0, -1)).segment
			if blocked.has_item_at_exit() and not has_second:
				blocked.pop_front()
		check(_factory.delivered[&"metal"] - before >= 80, "sortie libre freinée : %d" % (_factory.delivered[&"metal"] - before))


func test_sorting_splitter_follows_its_rules() -> void:
	_start()
	var piece: Building = _place_with_exits(&"sort_splitter_3")
	check(_factory.set_sort_rule(piece.id, Building.RIGHT, &"metal"), "règle à droite")
	check(_factory.set_sort_rule(piece.id, Building.LEFT, &"plate"), "règle à gauche")
	check(not _factory.set_sort_rule(piece.id, Building.BACK, &"plate"), "l'entrée ne se trie pas")
	check(not _factory.set_sort_rule(piece.id, Building.LEFT, &"gate"), "une porte n'est pas une ressource")
	_line(CENTER + Vector2i(-4, 0), 4, EAST)
	_feed({CENTER + Vector2i(-4, 0): [&"metal", &"plate", &"silicon"]}, 60)
	check_equal(_count_out(Building.RIGHT).keys(), [&"metal"], "à droite")
	check_equal(_count_out(Building.LEFT).keys(), [&"plate"], "à gauche")
	check_equal(_count_out(Building.FRONT).keys(), [&"silicon"], "devant, le reste")
	# Tout se remplit : le tri ne déborde jamais ailleurs, et le voyant dit quel côté coince.
	_feed({CENTER + Vector2i(-4, 0): [&"metal"]}, 200)
	check_equal(_count_out(Building.FRONT).keys(), [&"silicon"], "aucun débordement")
	check_equal(piece.jammed_side, Building.RIGHT, "côté coincé")


func test_sorter_waits_when_nobody_wants_the_item() -> void:
	_start()
	var piece: Building = _place_with_exits(&"sort_splitter_2")
	_factory.set_sort_rule(piece.id, Building.RIGHT, &"metal")
	_factory.set_sort_rule(piece.id, Building.LEFT, JunctionRules.CLOSED)
	_line(CENTER + Vector2i(-4, 0), 4, EAST)
	_feed({CENTER + Vector2i(-4, 0): [&"plate"]}, 30)
	check_equal(piece.jammed_side, JunctionRules.NO_SIDE, "le voyant attend 2 secondes")
	_feed({CENTER + Vector2i(-4, 0): [&"plate"]}, 40)
	check_equal(piece.segment.items.size(), 0, "rien n'entre")
	check_equal(piece.jammed_side, Building.BACK, "l'entrée coince")
	_factory.set_sort_rule(piece.id, Building.LEFT, JunctionRules.REST)
	_feed({CENTER + Vector2i(-4, 0): [&"plate"]}, 30)
	check_equal(piece.jammed_side, JunctionRules.NO_SIDE, "le voyant s'éteint")
	check_equal(_count_out(Building.LEFT).keys(), [&"plate"], "la file repart")


func test_sorting_merger_filters_its_inputs() -> void:
	_start()
	var piece: Building = _factory.place(&"sort_merger_2", CENTER, EAST)
	_line(CENTER + Vector2i(0, -4), 4, SOUTH)
	_line(CENTER + Vector2i(0, 4), 4, NORTH)
	_line(CENTER + Vector2i.RIGHT, 4, EAST)
	_deliver_at(CENTER + Vector2i(5, 0))
	_factory.set_sort_rule(piece.id, Building.LEFT, &"plate")
	_feed({CENTER + Vector2i(0, -4): [&"metal"], CENTER + Vector2i(0, 4): [&"silicon"]}, 200)
	check_equal(_factory.delivered.keys(), [&"silicon"], "le métal attend à gauche")
	check_equal(piece.jammed_side, Building.LEFT, "côté coincé")


## Deux items ne se dessinent plus l'un sur l'autre là où une file arrêtée passe d'un segment à l'autre.
func test_blocked_queue_keeps_its_spacing() -> void:
	for cells: int in [1, 2, 3, 4]:
		_start()
		_line(Vector2i(2, 10), 8, EAST)
		_factory.place(&"splitter_3", CENTER, EAST)
		_line(CENTER + Vector2i.RIGHT, cells, EAST)
		_feed({Vector2i(2, 10): [&"metal"]}, 400)
		var places: Array[float] = []
		var start: float = 0.0
		for cell: Vector2i in [Vector2i(2, 10), CENTER, CENTER + Vector2i.RIGHT]:
			var segment: ConveyorSegment = _factory.get_building_at(cell).segment
			for position: float in segment.get_positions():
				places.append(start + position)
			start += segment.length
		places.sort()
		for i: int in range(1, places.size()):
			check(places[i] - places[i - 1] >= 40.0, "%d cases : écart de %s" % [cells, places[i] - places[i - 1]])


## Une porte bouchée devant elle dévie toujours, alors que sa file s'arrête un peu avant le bout.
func test_blocked_gate_still_diverts() -> void:
	for cells: int in [1, 2, 3]:
		_start()
		_line(Vector2i(5, 10), 5, EAST)
		var gate: Building = _factory.place(&"gate", CENTER, EAST)
		_line(CENTER + Vector2i.RIGHT, cells, EAST)
		_line(CENTER + Vector2i.DOWN, 3, SOUTH)
		_deliver_at(CENTER + Vector2i(0, 4))
		_feed({Vector2i(5, 10): [&"metal"]}, 200)
		_factory.set_gate_signal(gate, true)
		_feed({Vector2i(5, 10): [&"metal"]}, 100)
		check(_factory.delivered.get(&"metal", 0) > 30, "%d cases : la porte ne dévie pas" % cells)


func test_loops_with_junctions_do_not_freeze() -> void:
	_start()
	_factory.place(&"merger_2", Vector2i(10, 10), EAST)
	_line(Vector2i(11, 10), 2, EAST)
	_line(Vector2i(13, 10), 2, SOUTH)
	_line(Vector2i(13, 12), 3, WEST)
	_line(Vector2i(10, 12), 2, NORTH)
	_line(Vector2i(10, 6), 4, SOUTH)
	_feed({Vector2i(10, 6): [&"metal"]}, 20)
	var piece: Building = _factory.get_building_at(Vector2i(10, 10))
	var before: int = piece.segment.total_out
	for i: int in 300:
		_factory.step(i, TICK)
	check(piece.segment.total_out - before > 10, "la boucle tourne : %d" % (piece.segment.total_out - before))


func test_junctions_are_saved_and_resume_identically() -> void:
	_start()
	var piece: Building = _place_with_exits(&"sort_splitter_3")
	_factory.set_sort_rule(piece.id, Building.RIGHT, &"metal")
	_line(CENTER + Vector2i(-4, 0), 4, EAST)
	for moment: int in 30:
		_feed({CENTER + Vector2i(-4, 0): [&"metal", &"plate"]}, 7)
		var copy: FactorySystem = _reload()
		for i: int in 25:
			_factory.step(i, TICK)
			copy.step(i, TICK)
		check_equal(JSON.stringify(copy.save_state()), JSON.stringify(_factory.save_state()), "reprise %d" % moment)
		if not failures.is_empty():
			return


func _reload() -> FactorySystem:
	var values: Dictionary = JSON.parse_string(JSON.stringify(_factory.save_state(), "", false, true))
	var errors: Array[String] = []
	JsonFile.check(values, FactorySystem.SAVE_SCHEMA, "usine", errors)
	var copy: FactorySystem = FactorySystem.new(_factory.catalog, _factory.zone)
	copy.load_state(values, errors)
	check_equal(errors, [] as Array[String], "chargement")
	return copy


## Partie d'avant les aiguillages : chaque croisement devient un fusionneur, et rien n'est perdu.
func test_old_crossings_become_mergers() -> void:
	_start()
	# Gauche et droite en (10, 10), arrière et gauche en (13, 10), une machine à l'arrière en (20, 10).
	_factory.place(&"merger_2", Vector2i(10, 10), EAST)
	_line(Vector2i(11, 10), 2, EAST)
	_factory.place(&"merger_3", Vector2i(13, 10), EAST)
	_line(Vector2i(14, 10), 3, EAST)
	_deliver_at(Vector2i(17, 10))
	for from: Vector2i in [Vector2i(10, 7), Vector2i(13, 7), Vector2i(20, 7)]:
		_line(from, 3, SOUTH)
	for from: Vector2i in [Vector2i(10, 13), Vector2i(20, 13)]:
		_line(from, 3, NORTH)
	_factory.place(&"smelter", Vector2i(19, 10), EAST)
	_line(Vector2i(20, 10), 3, EAST)
	_feed({Vector2i(10, 7): [&"metal"], Vector2i(13, 7): [&"plate"], Vector2i(10, 13): [&"silicon"]}, 60)
	var values: Dictionary = JSON.parse_string(JSON.stringify(_factory.save_state(), "", false, true))
	var item_count: int = values["items"].size()
	for entry: Dictionary in values["buildings"]:
		if entry["type"].begins_with("merger"):
			entry["type"] = "conveyor"
		entry.erase("next_exit")
		entry.erase("sort_rules")
	for item: Dictionary in values["items"]:
		item.erase("entry")
		item.erase("exit")
	JunctionUpgrade.apply(values)
	var errors: Array[String] = []
	JsonFile.check(values, FactorySystem.SAVE_SCHEMA, "usine", errors)
	var copy: FactorySystem = FactorySystem.new(_factory.catalog, _factory.zone)
	copy.load_state(values, errors)
	check_equal(errors, [] as Array[String], "chargement")
	check_equal(copy.get_building_at(Vector2i(10, 10)).type.id, &"merger_2", "gauche et droite")
	check_equal(copy.get_building_at(Vector2i(13, 10)).type.id, &"merger_3", "arrière et gauche")
	check_equal(copy.get_building_at(Vector2i(20, 10)).type.id, &"merger_3", "machine à l'arrière")
	check_equal(copy.get_building_at(Vector2i(11, 10)).type.id, &"conveyor", "un tapis simple ne change pas")
	check_equal(copy.credits, _factory.credits, "sans frais")
	check_equal(copy.save_state()["items"].size(), item_count, "items gardés")
	for i: int in 100:
		copy.step(i, TICK)
	check(not copy.buildings.values().any(func(b: Building) -> bool: return b.is_refused), "aucun tapis refusé")
	for item: StringName in [&"metal", &"plate", &"silicon"]:
		check(copy.delivered.get(item, 0) > 0, "%s livré après conversion" % item)


func test_view_draws_each_item_on_its_own_path() -> void:
	_start()
	_place_with_exits(&"splitter_3")
	_line(CENTER + Vector2i(-4, 0), 4, EAST)
	var view: ConveyorsView = ConveyorsView.new()
	view.setup(_factory)
	var turns: Dictionary[int, bool] = {}
	for i: int in 60:
		_feed({CENTER + Vector2i(-4, 0): [&"metal"]}, 1)
		view.refresh(i + 1, 1.0)
		for sides: Vector2i in _factory.get_building_at(CENTER).item_sides:
			turns[JunctionsView.get_turn(sides)] = true
		var expected: int = 0
		for segment: ConveyorSegment in _factory.segments:
			expected += segment.items.size()
		check_equal(view.count_items(), expected, "items dessinés")
	check_equal(turns.size(), 3, "avant, gauche et droite")
	check_equal(JunctionsView.get_turn(Vector2i(Building.BACK, Building.RIGHT)), 1, "vers la droite")
	check_equal(JunctionsView.get_turn(Vector2i(Building.LEFT, Building.FRONT)), ConveyorPath.get_turn(SOUTH, EAST), "depuis la gauche")
	view.free()
