extends TestCase

const EAST: int = 0
const SOUTH: int = 1
const NORTH: int = 3
const TICK: float = 0.1
const TOLERANCE: float = 0.0001


func _make() -> FactorySystem:
	var zone: Zone = Zone.new()
	zone.size = Vector2i(40, 20)
	zone.start_credits = 100000
	for y: int in 20:
		zone.deposits[Vector2i(0, y)] = true
	return FactorySystem.new(FactoryCatalog.load_from_file(), zone)


func _line(factory: FactorySystem, from: Vector2i, count: int, rotation_steps: int) -> void:
	for i: int in count:
		factory.place(&"conveyor", from + Building.DIRECTIONS[rotation_steps] * i, rotation_steps)


func _find_junction(view: ConveyorsView) -> ConveyorLine:
	for line: ConveyorLine in view._lines:
		if line.is_junction():
			return line
	return null


func test_path_enters_and_leaves_at_the_cell_edges() -> void:
	for turn: int in [-1, 0, 1]:
		var entry: Vector3 = ConveyorPath.sample(0.0, turn)
		var exit: Vector3 = ConveyorPath.sample(1.0, turn)
		var expected: Vector2 = Vector2(-0.5, 0.0) if turn == 0 else Vector2(0.0, 0.5 * turn)
		check(Vector2(entry.x, entry.y).distance_to(expected) < TOLERANCE, "entrée du virage %d : %s" % [turn, entry])
		check(Vector2(exit.x, exit.y).distance_to(Vector2(0.5, 0.0)) < TOLERANCE, "sortie du virage %d : %s" % [turn, exit])
		check(absf(exit.z) < TOLERANCE, "cap de sortie du virage %d" % turn)


func test_path_heading_follows_the_movement() -> void:
	for turn: int in [-1, 0, 1]:
		var here: Vector3 = ConveyorPath.sample(0.5, turn)
		var next: Vector3 = ConveyorPath.sample(0.501, turn)
		var moved: float = Vector2(next.x - here.x, next.y - here.y).angle()
		check(absf(angle_difference(moved, here.z)) < 0.01, "cap du virage %d : %s au lieu de %s" % [turn, here.z, moved])


func test_turns_match_the_layout() -> void:
	var factory: FactorySystem = _make()
	_line(factory, Vector2i(1, 5), 3, EAST)
	_line(factory, Vector2i(4, 5), 2, SOUTH)
	_line(factory, Vector2i(4, 7), 2, EAST)
	factory.update_layout()
	check_equal(factory.segments.size(), 1, "segments")
	check_equal(ConveyorLine.new(factory.segments[0]).turns, PackedInt32Array([0, 0, 0, 1, 0, -1, 0]), "virages")


func test_blocked_belts_stop_and_restart() -> void:
	var factory: FactorySystem = _make()
	factory.place(&"extractor", Vector2i(0, 5), EAST)
	_line(factory, Vector2i(1, 5), 6, EAST)
	var view: ConveyorsView = ConveyorsView.new()
	view.setup(factory)
	var tick: int = 0
	for i: int in 55:
		tick += 1
		factory.step(tick, TICK)
		view.refresh(tick, 0.5)
	check_equal(view._lines[0].first_stopped, 5, "seul le dernier tapis est arrêté au début du bouchon")
	for i: int in 400:
		tick += 1
		factory.step(tick, TICK)
		view.refresh(tick, 0.5)
	check_equal(view._lines[0].first_stopped, 0, "toute la ligne finit par s'arrêter")
	check_equal(view.count_items(), factory.segments[0].items.size(), "items dessinés")
	_line(factory, Vector2i(7, 5), 6, EAST)
	for i: int in 5:
		tick += 1
		factory.step(tick, TICK)
		view.refresh(tick, 0.5)
	check(view._lines[0].first_stopped > 6, "la ligne prolongée doit repartir")
	view.free()


func test_items_enter_a_junction_from_their_side() -> void:
	var factory: FactorySystem = _make()
	factory.place(&"extractor", Vector2i(0, 5), EAST)
	_line(factory, Vector2i(1, 5), 3, EAST)
	factory.place(&"extractor", Vector2i(0, 7), EAST)
	_line(factory, Vector2i(1, 7), 3, EAST)
	# La ligne du bas remonte et rejoint celle du haut à angle droit.
	_line(factory, Vector2i(4, 7), 2, NORTH)
	_line(factory, Vector2i(4, 5), 8, EAST)
	var view: ConveyorsView = ConveyorsView.new()
	view.setup(factory)
	var seen: Dictionary[int, bool] = {}
	for tick: int in range(1, 80):
		factory.step(tick, TICK)
		view.refresh(tick, 1.0)
		var junction: ConveyorLine = _find_junction(view)
		if junction != null and not junction._entries.is_empty():
			seen[junction._entries[-1].x] = true
	check(seen.has(0), "aucun item arrivé tout droit")
	check(seen.has(ConveyorPath.get_turn(NORTH, EAST)), "aucun item arrivé par le côté")
	view.free()


func test_building_while_paused_updates_the_belts() -> void:
	var factory: FactorySystem = _make()
	var view: ConveyorsView = ConveyorsView.new()
	view.setup(factory)
	view.refresh(0, 0.0)
	_line(factory, Vector2i(1, 5), 4, EAST)
	view.refresh(0, 0.0)
	check_equal(view._belts.size(), 4, "tapis après construction")
	factory.remove(factory.get_building_at(Vector2i(2, 5)).id)
	view.refresh(0, 0.0)
	check_equal(view._belts.size(), 3, "tapis après démontage")
	view.free()


## Construire sur une ligne, entre deux ticks ou en pause, ne doit pas faire bouger ses items.
func test_building_on_a_line_does_not_move_items() -> void:
	var factory: FactorySystem = _make()
	factory.place(&"extractor", Vector2i(0, 5), EAST)
	_line(factory, Vector2i(1, 5), 6, EAST)
	var view: ConveyorsView = ConveyorsView.new()
	view.setup(factory)
	for ticks: int in [40, 400]:
		for i: int in ticks:
			factory.step(i + 1, TICK)
		view.refresh(ticks, 0.5)
		var before: Array[Vector2] = _get_drawn_points(view, 0.5)
		check(not before.is_empty(), "aucun item dessiné")
		var branch: Building = factory.place(&"conveyor", Vector2i(3, 4), SOUTH)
		view.refresh(ticks, 0.5)
		check_equal(_get_drawn_points(view, 0.5), before, "ligne coupée après %d ticks" % ticks)
		factory.remove(branch.id)
		view.refresh(ticks, 0.5)
		check_equal(_get_drawn_points(view, 0.5), before, "ligne recollée après %d ticks" % ticks)
	view.free()


# Points du sol, en centièmes de cellule, calculés comme dans le shader. Lignes droites seulement.
func _get_drawn_points(view: ConveyorsView, interpolation: float) -> Array[Vector2]:
	var points: Array[Vector2] = []
	for batch: InstanceBatch in view._item_batches.values():
		for index: int in batch.count:
			var base: int = index * InstanceBatch.STRIDE
			var custom: Vector4 = batch.get_custom(index)
			var along: float = custom.x - custom.y * (1.0 - interpolation) - ConveyorPath.HALF_CELL
			var cell: Vector2 = Vector2(batch.buffer[base + 3], batch.buffer[base + 11])
			points.append(((cell + Vector2(batch.buffer[base], batch.buffer[base + 8]) * along) * 100.0).round())
	points.sort()
	return points
