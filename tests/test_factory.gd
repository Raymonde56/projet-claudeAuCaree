extends TestCase

const EAST: int = 0
const SOUTH: int = 1
const WEST: int = 2
const NORTH: int = 3
const TICK: float = 0.1


func _make(credits: int = 100000) -> FactorySystem:
	var zone: Zone = Zone.new()
	zone.size = Vector2i(40, 20)
	zone.start_credits = credits
	for y: int in 20:
		zone.deposits[Vector2i(0, y)] = true
	return FactorySystem.new(FactoryCatalog.load_from_file(), zone)


func _add_delivery(factory: FactorySystem, cell: Vector2i) -> void:
	factory._add_building(factory.catalog.types[&"delivery"], cell, EAST)


func _line(factory: FactorySystem, from: Vector2i, count: int, rotation_steps: int) -> void:
	for i: int in count:
		factory.place(&"conveyor", from + Building.DIRECTIONS[rotation_steps] * i, rotation_steps)


func _run(factory: FactorySystem, seconds: float) -> void:
	for i: int in roundi(seconds / TICK):
		factory.step(i + 1, TICK)


func _count_items(factory: FactorySystem) -> int:
	var count: int = 0
	for segment: ConveyorSegment in factory.segments:
		count += segment.items.size()
	return count


func test_project_data_is_valid() -> void:
	check_equal(FactoryCatalog.load_from_file().errors, [] as Array[String], "factory.json")
	check_equal(Zone.load_from_file().errors, [] as Array[String], "zone_central.json")


func test_placement_rules() -> void:
	var factory: FactorySystem = _make(130)
	check_equal(factory.check_placement(&"conveyor", Vector2i(-1, 0)), FactorySystem.OUT_OF_ZONE, "hors zone")
	check_equal(factory.check_placement(&"extractor", Vector2i(5, 5)), FactorySystem.NO_DEPOSIT, "sans gisement")
	check_equal(factory.check_placement(&"smelter", Vector2i(5, 5)), FactorySystem.TOO_EXPENSIVE, "trop cher")
	check(factory.place(&"extractor", Vector2i(0, 0), EAST) != null, "extracteur accepté")
	check_equal(factory.check_placement(&"conveyor", Vector2i(0, 0)), FactorySystem.OCCUPIED, "occupé")
	check_equal(factory.credits, 10, "crédits après achat")
	check(factory.place(&"delivery", Vector2i(5, 5), EAST) == null, "la livraison ne se construit pas")


func test_removal_refunds() -> void:
	var factory: FactorySystem = _make(200)
	var id: int = factory.place(&"extractor", Vector2i(0, 0), EAST).id
	check(factory.remove(id), "démontage")
	check_equal(factory.credits, 200, "remboursement")
	check(not factory.remove(id), "déjà démonté")
	check(factory.get_building_at(Vector2i(0, 0)) == null, "cellule libérée")


func test_full_chain_delivers_plates() -> void:
	var factory: FactorySystem = _make()
	factory.place(&"extractor", Vector2i(0, 0), EAST)
	_line(factory, Vector2i(1, 0), 4, EAST)
	factory.place(&"smelter", Vector2i(5, 0), EAST)
	_line(factory, Vector2i(6, 0), 4, EAST)
	_add_delivery(factory, Vector2i(10, 0))
	_run(factory, 120.0)
	var plates: int = factory.delivered.get(&"plate", 0)
	# Une plaque toutes les 3 s, moins le temps d'amorçage.
	check(plates >= 36 and plates <= 40, "plaques livrées en 120 s : %d" % plates)
	check(not factory.delivered.has(&"metal"), "le métal brut ne traverse pas la fonderie")


func test_robots_speed_up_production() -> void:
	var delivered: Array[int] = []
	for operator: StringName in [Building.HUMAN, Building.ROBOT]:
		var factory: FactorySystem = _make()
		var id: int = factory.place(&"extractor", Vector2i(0, 0), EAST).id
		factory.set_operator(id, operator)
		_add_delivery(factory, Vector2i(1, 0))
		_run(factory, 150.0)
		delivered.append(factory.delivered[&"metal"])
	# 150 et 270 recettes finies ; la dernière pièce part au tick suivant.
	check_equal(delivered, [149, 269] as Array[int], "métal livré, humain puis robot")


func test_blocked_line_stops_then_loses_nothing() -> void:
	var factory: FactorySystem = _make()
	var extractor: Building = factory.place(&"extractor", Vector2i(0, 0), EAST)
	_line(factory, Vector2i(1, 0), 3, EAST)
	_run(factory, 120.0)
	check_equal(extractor.state, Building.IDLE, "extracteur bloqué")
	# 300 unités avec un item toutes les 40 : 0, 20, 60… 300.
	check_equal(_count_items(factory), 8, "convoyeur plein")


func test_merge_is_fair() -> void:
	var factory: FactorySystem = _make()
	# Deux lignes pleines se rejoignent en (3, 1).
	for y: int in [0, 2]:
		factory.place(&"conveyor", Vector2i(3, y), SOUTH if y == 0 else NORTH)
	factory.place(&"merger_2", Vector2i(3, 1), EAST)
	_line(factory, Vector2i(4, 1), 3, EAST)
	_add_delivery(factory, Vector2i(7, 1))
	var north: Building = factory.get_building_at(Vector2i(3, 0))
	var south: Building = factory.get_building_at(Vector2i(3, 2))
	for i: int in 600:
		factory.update_layout()
		for conveyor: Building in [north, south]:
			if conveyor.segment.has_room():
				conveyor.segment.push_back(&"metal" if conveyor == north else &"plate")
		factory.step(i + 1, TICK)
	var difference: int = absi(factory.delivered[&"metal"] - factory.delivered[&"plate"])
	check(difference <= 1, "écart entre les deux lignes : %d" % difference)
	# Un item toutes les 2 ticks au maximum.
	check(factory.delivered[&"metal"] + factory.delivered[&"plate"] >= 280, "débit après fusion : %s" % factory.delivered)


func test_layout_change_keeps_items() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 7
	var factory: FactorySystem = _make()
	_line(factory, Vector2i(5, 5), 12, EAST)
	factory.update_layout()
	for i: int in 200:
		if factory.segments[0].has_room():
			factory.segments[0].push_back(&"metal")
		factory.step(i + 1, TICK)
	var count: int = _count_items(factory)
	for i: int in 100:
		# Une dérivation branchée au milieu coupe puis recolle le segment.
		var branch: Building = factory.place(&"conveyor", Vector2i(random.randi_range(6, 15), 4), SOUTH)
		factory.step(i, TICK)
		factory.remove(branch.id)
		factory.step(i, TICK)
		check_equal(_count_items(factory), count, "items après modification %d" % i)
	check_equal(factory.segments.size(), 1, "segment recollé")


func test_loop_keeps_turning() -> void:
	var factory: FactorySystem = _make()
	factory.place(&"conveyor", Vector2i(5, 5), EAST)
	factory.place(&"conveyor", Vector2i(6, 5), SOUTH)
	factory.place(&"conveyor", Vector2i(6, 6), WEST)
	factory.place(&"conveyor", Vector2i(5, 6), NORTH)
	factory.update_layout()
	check_equal(factory.segments.size(), 1, "une boucle, un segment")
	factory.segments[0].push_back(&"metal")
	_run(factory, 60.0)
	check_equal(_count_items(factory), 1, "item toujours sur la boucle")
	check(factory.segments[0].total_out >= 28, "tours effectués : %d" % factory.segments[0].total_out)


func test_facing_conveyors_do_not_exchange() -> void:
	var factory: FactorySystem = _make()
	factory.place(&"conveyor", Vector2i(5, 5), EAST)
	factory.place(&"conveyor", Vector2i(6, 5), WEST)
	factory.update_layout()
	check_equal(factory.segments.size(), 2, "deux segments séparés")
	check(factory._consumers.is_empty(), "aucun échange")


func test_operator_needs_credits() -> void:
	var factory: FactorySystem = _make(120)
	var id: int = factory.place(&"extractor", Vector2i(0, 0), EAST).id
	check(not factory.set_operator(id, Building.ROBOT), "pas assez de crédits")
	factory.credits = 180
	check(factory.set_operator(id, Building.ROBOT), "robot acheté")
	check_equal(factory.credits, 0, "robot payé")
	check(not factory.set_operator(id, Building.ROBOT), "déjà un robot")


## Construire loin d'une ligne ne doit rien changer à son identifiant ni à son débit.
func test_building_elsewhere_keeps_flow_count() -> void:
	var factory: FactorySystem = _make()
	factory.place(&"extractor", Vector2i(0, 0), EAST)
	_line(factory, Vector2i(1, 0), 5, EAST)
	_add_delivery(factory, Vector2i(6, 0))
	_run(factory, 20.0)
	var segment: ConveyorSegment = factory.segments[0]
	var before: int = segment.total_out
	for i: int in 100:
		factory.place(&"conveyor", Vector2i(10 + i % 20, 10 + i / 20), EAST)
		factory.step(i + 1, TICK)
	check(segment in factory.segments, "segment conservé")
	check(segment.total_out - before >= 6, "items comptés en 10 s : %d" % (segment.total_out - before))


## Les items ne doivent pas bouger à l'écran quand on modifie leur ligne.
func test_layout_change_does_not_move_items() -> void:
	var factory: FactorySystem = _make()
	_line(factory, Vector2i(5, 5), 6, EAST)
	factory.update_layout()
	for i: int in 23:
		if factory.segments[0].has_room() and i % 5 != 4:
			factory.segments[0].push_back(&"metal")
		factory.step(i + 1, TICK)
	for blocked: bool in [false, true]:
		if blocked:
			_run(factory, 30.0)
		for interpolation: float in [0.0, 0.5, 1.0]:
			var before: Array[Vector2] = _get_item_points(factory, interpolation)
			var branch: Building = factory.place(&"conveyor", Vector2i(7, 4), SOUTH)
			factory.update_layout()
			check_equal(_get_item_points(factory, interpolation), before, "ligne coupée en deux, bloquée : %s" % blocked)
			factory.remove(branch.id)
			factory.update_layout()
			check_equal(_get_item_points(factory, interpolation), before, "ligne recollée, bloquée : %s" % blocked)


func _get_item_points(factory: FactorySystem, interpolation: float) -> Array[Vector2]:
	var points: Array[Vector2] = []
	for segment: ConveyorSegment in factory.segments:
		for position: float in segment.get_positions(interpolation):
			points.append(segment.get_path_point(position))
	points.sort()
	return points


## Recoller une ligne pendant que la file avance ne doit jamais faire reculer un item.
func test_rejoined_line_never_moves_back() -> void:
	for wait_ticks: int in 40:
		var factory: FactorySystem = _make()
		factory.place(&"extractor", Vector2i(0, 0), EAST)
		_line(factory, Vector2i(1, 0), 10, EAST)
		factory.place(&"smelter", Vector2i(11, 0), EAST)
		_run(factory, 100.0)
		var branch: Building = factory.place(&"conveyor", Vector2i(5, 1), 3)
		for i: int in wait_ticks:
			factory.step(i + 1, TICK)
		check(factory.segments[0].items.size() > 5, "la file est pleine")
		var before: Array[Vector2] = _get_item_points(factory, 1.0)
		factory.remove(branch.id)
		factory.update_layout()
		check_equal(_get_item_points(factory, 1.0), before, "raccord après %d ticks" % wait_ticks)
		for i: int in 5:
			var previous: Array[Vector2] = _get_item_points(factory, 0.0)
			var current: Array[Vector2] = _get_item_points(factory, 1.0)
			for item: int in previous.size():
				check(current[item].x >= previous[item].x, "recul après %d ticks" % wait_ticks)
			factory.step(i + 1, TICK)
