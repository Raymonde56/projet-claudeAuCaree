extends TestCase

const EAST: int = 0
const SOUTH: int = 1
const NORTH: int = 3
const TICK: float = 0.1
const TOLERANCE: float = 0.0001
## En quittant un croisement, l'item change de repère : un écart de 5 centièmes de cellule est admis.
const CELL_CHANGE_TOLERANCE: float = 0.06
## Deux items passent le virage, et la file n'est pas encore serrée contre la sortie.
const CORNER_TICKS: int = 60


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
	var view: ConveyorsView = ConveyorsView.new()
	view.setup(factory)
	view.refresh(0, 0.0)
	check_equal(factory.segments.size(), 1, "segments")
	var turns: Array[int] = []
	for belt: ConveyorBelt in view._lines[0].belts:
		turns.append(belt.entry.x)
	check_equal(turns, [0, 0, 0, 1, 0, -1, 0] as Array[int], "virages")
	view.free()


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
		if junction != null and not junction.belts[0].paths.is_empty():
			seen[junction.belts[0].paths[-1].x] = true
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
		check(view.count_items() > 0, "aucun item dessiné")
		_check_branch_moves_nothing(factory, view, ticks, Vector2i(3, 4), SOUTH)
	view.free()


## Brancher un convoyeur sur un virage en fait un croisement tout droit : les items déjà engagés
## doivent finir leur virage.
func test_building_on_a_corner_does_not_move_items() -> void:
	var factory: FactorySystem = _make()
	var view: ConveyorsView = _make_corner(factory)
	for tick: int in range(1, CORNER_TICKS):
		factory.step(tick, TICK)
		view.refresh(tick, 0.5)
		_check_branch_moves_nothing(factory, view, tick, Vector2i(4, 6), NORTH)
	check(view.count_items() > 1, "aucun item n'a pris le virage")
	view.free()


## Même chose pendant que le jeu tourne : la fin d'un tick doit coïncider avec le début du suivant.
func test_items_stay_continuous_while_building_on_a_corner() -> void:
	var factory: FactorySystem = _make()
	var view: ConveyorsView = _make_corner(factory)
	var branch: Building = null
	for tick: int in range(1, CORNER_TICKS):
		view.refresh(tick - 1, 1.0)
		var before: Array[Vector2] = _get_drawn_points(view, 1.0)
		if branch == null:
			branch = factory.place(&"conveyor", Vector2i(4, 6), NORTH)
		else:
			factory.remove(branch.id)
			branch = null
		factory.step(tick, TICK)
		view.refresh(tick, 0.0)
		_check_close(before, _get_drawn_points(view, 0.0), CELL_CHANGE_TOLERANCE, "tick %d" % tick)
	check(view.count_items() > 1, "aucun item n'a pris le virage")
	view.free()


## Une porte qui dévie change de tracé sans signal de construction : son tapis tourne et les items suivent.
func test_gate_belt_turns_with_its_exit() -> void:
	var factory: FactorySystem = _make()
	factory.place(&"extractor", Vector2i(0, 5), EAST)
	_line(factory, Vector2i(1, 5), 3, EAST)
	var gate: Building = factory.place(&"gate", Vector2i(4, 5), EAST)
	_line(factory, Vector2i(5, 5), 6, EAST)
	_line(factory, Vector2i(4, 6), 6, SOUTH)
	var view: ConveyorsView = ConveyorsView.new()
	view.setup(factory)
	var turns: Dictionary[StringName, int] = {}
	for tick: int in range(1, 110):
		view.refresh(tick - 1, 1.0)
		var before: Array[Vector2] = _get_drawn_points(view, 1.0)
		if tick == 45:
			factory.set_gate_signal(gate, true)
		elif tick == 80:
			factory.set_gate_signal(gate, false)
		factory.step(tick, TICK)
		view.refresh(tick, 0.0)
		_check_close(before, _get_drawn_points(view, 0.0), CELL_CHANGE_TOLERANCE, "tick %d" % tick)
		turns[gate.state] = view._belts[gate.id].entry.x
	check_equal(turns, {Building.OPEN: 0, Building.DIVERTED: 1} as Dictionary[StringName, int], "virage du tapis selon l'état")
	check(factory.get_building_at(Vector2i(4, 7)).segment.total_out + factory.count_items(factory.get_building_at(Vector2i(4, 7))) > 0, "aucun item dévié")
	view.free()


## Une porte fermée qui se vide change de sortie sans changer d'état : le tapis doit suivre quand même.
func test_closed_gate_belt_follows_its_exit() -> void:
	var factory: FactorySystem = _make()
	var gate: Building = factory.place(&"gate", Vector2i(4, 5), EAST)
	var view: ConveyorsView = ConveyorsView.new()
	view.setup(factory)
	gate.state = Building.CLOSED
	gate.diverted = true
	view.refresh(1, 0.0)
	check_equal(view._belts[gate.id].exit_steps, SOUTH, "sortie déviée")
	gate.diverted = false
	view.refresh(2, 0.0)
	check_equal(view._belts[gate.id].exit_steps, EAST, "sortie tout droit")
	view.free()


func _make_corner(factory: FactorySystem) -> ConveyorsView:
	factory.place(&"extractor", Vector2i(0, 5), EAST)
	_line(factory, Vector2i(1, 5), 3, EAST)
	_line(factory, Vector2i(4, 5), 4, NORTH)
	var view: ConveyorsView = ConveyorsView.new()
	view.setup(factory)
	return view


func _check_branch_moves_nothing(factory: FactorySystem, view: ConveyorsView, tick: int, cell: Vector2i, steps: int) -> void:
	var before: Array[Vector2] = _get_drawn_points(view, 0.5)
	var branch: Building = factory.place(&"conveyor", cell, steps)
	view.refresh(tick, 0.5)
	_check_close(before, _get_drawn_points(view, 0.5), TOLERANCE, "branche posée au tick %d" % tick)
	factory.remove(branch.id)
	view.refresh(tick, 0.5)
	_check_close(before, _get_drawn_points(view, 0.5), TOLERANCE, "branche retirée au tick %d" % tick)


# Chaque point de `before` doit se retrouver dans `after`.
func _check_close(before: Array[Vector2], after: Array[Vector2], tolerance: float, label: String) -> void:
	check(after.size() >= before.size(), "%s : il manque des items" % label)
	for point: Vector2 in before:
		var nearest: float = INF
		for other: Vector2 in after:
			nearest = minf(nearest, point.distance_to(other))
		check(nearest <= tolerance, "%s : l'item en %s a sauté de %.3f" % [label, point, nearest])


# Points du sol où le shader dessine les items.
func _get_drawn_points(view: ConveyorsView, interpolation: float) -> Array[Vector2]:
	var points: Array[Vector2] = []
	for batch: InstanceBatch in view._item_batches.values():
		for index: int in batch.count:
			var base: int = index * InstanceBatch.STRIDE
			var custom: Vector4 = batch.get_custom(index)
			var progress: float = custom.x - custom.y * (1.0 - interpolation)
			var local: Vector3 = ConveyorPath.sample_path(progress, Vector2i(int(custom.z), int(custom.w)))
			var forward: Vector2 = Vector2(batch.buffer[base], batch.buffer[base + 8])
			var cell: Vector2 = Vector2(batch.buffer[base + 3], batch.buffer[base + 11])
			points.append(cell + forward * local.x + forward.orthogonal() * -local.y)
	return points
