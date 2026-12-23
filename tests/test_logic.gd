extends TestCase

const TICK: float = 0.1
const EAST: int = 0
const SOUTH: int = 1
const NORTH: int = 3

var _factory: FactorySystem
var _network: NetworkSystem
var _logic: LogicSystem
var _tick: int = 0


func _init() -> void:
	var zone: Zone = Zone.new()
	zone.size = Vector2i(30, 20)
	zone.start_credits = 100000
	zone.deposits[Vector2i(0, 5)] = true
	zone.buildings.append({"type": &"core", "cell": Vector2i(5, 8), "rotation": 0})
	zone.buildings.append({"type": &"delivery", "cell": Vector2i(12, 5), "rotation": 0})
	_factory = FactorySystem.new(FactoryCatalog.load_from_file(), zone)
	_network = NetworkSystem.new(_factory)
	_logic = LogicSystem.new(_factory, _network)


func _place(type_id: StringName, x: int, y: int, rotation_steps: int = EAST) -> Building:
	return _factory.place(type_id, Vector2i(x, y), rotation_steps)


func _line(from: Vector2i, count: int, rotation_steps: int) -> void:
	for i: int in count:
		_factory.place(&"conveyor", from + Building.DIRECTIONS[rotation_steps] * i, rotation_steps)


func _run(ticks: int) -> void:
	for i: int in ticks:
		_tick += 1
		_network.step(_tick, TICK)
		_logic.step(_tick, TICK)
		_factory.step(_tick, TICK)


# Ligne vers la livraison, avec une porte en (6, 5).
func _make_gated_line() -> Building:
	_line(Vector2i(1, 5), 5, EAST)
	var gate: Building = _place(&"gate", 6, 5)
	_line(Vector2i(7, 5), 5, EAST)
	_run(1)
	return gate


func _feed(count: int) -> int:
	var segment: ConveyorSegment = _factory.get_building_at(Vector2i(1, 5)).segment
	var fed: int = 0
	for i: int in count:
		if segment.has_room():
			segment.push_back(&"metal")
			fed += 1
		_run(2)
	return fed


func _count_on_belts() -> int:
	var total: int = 0
	for segment: ConveyorSegment in _factory.segments:
		total += segment.items.size()
	return total


func _get_delivered() -> int:
	return _factory.delivered.get(&"metal", 0)


func test_project_data_is_valid() -> void:
	check_equal(_logic.errors, [] as Array[String], "logic.json")


func test_open_gate_keeps_full_flow() -> void:
	_make_gated_line()
	var fed: int = _feed(100)
	_run(100)
	check_equal(fed, 100, "la porte ne ralentit pas une ligne pleine")
	check_equal(_get_delivered(), 100, "tout est livré")


func test_signal_closes_then_reopens() -> void:
	var gate: Building = _make_gated_line()
	var timer: Building = _place(&"timer", 6, 6)
	_run(1)
	_logic.sources[timer.id].active = true
	_logic.sources[timer.id].elapsed = -1000.0
	_run(1)
	check_equal(gate.state, Building.CLOSED, "fermée")
	var fed: int = _feed(30)
	_run(100)
	check_equal(_get_delivered(), 0, "rien ne passe")
	check_equal(_count_on_belts(), fed, "les items attendent")
	_logic.sources[timer.id].active = false
	_run(200)
	check_equal(_get_delivered(), fed, "tout repart sans perte")


func test_signal_diverts_to_the_right() -> void:
	var gate: Building = _make_gated_line()
	_line(Vector2i(6, 6), 6, SOUTH)
	var timer: Building = _place(&"timer", 7, 7)
	_run(1)
	_logic.sources[timer.id].elapsed = -1000.0
	_logic.sources[timer.id].active = true
	_run(1)
	check_equal(gate.state, Building.DIVERTED, "déviée")
	_feed(5)
	_run(100)
	check_equal(_get_delivered(), 0, "rien tout droit")
	check_equal(_factory.get_building_at(Vector2i(6, 9)).segment.items.size(), 5, "tout à droite")


func test_no_item_lost_or_jumping_while_switching() -> void:
	_make_gated_line()
	_line(Vector2i(6, 6), 3, SOUTH)
	_line(Vector2i(6, 9), 6, EAST)
	_line(Vector2i(12, 9), 4, NORTH)
	var timer: Building = _place(&"timer", 7, 7)
	_logic.cycle_setting(timer)
	var gate_segment: ConveyorSegment = _factory.get_building_at(Vector2i(6, 5)).segment
	var fed: int = 0
	var largest: float = 0.0
	for i: int in 60:
		fed += _feed(5)
		check_equal(_count_on_belts() + _get_delivered(), fed, "items au tour %d" % i)
		for position: float in gate_segment.get_positions():
			var point: Vector2 = gate_segment.get_path_point(position)
			largest = maxf(largest, point.distance_to(Vector2(6, 5)))
	check(largest <= 0.51, "les items restent sur la porte : %f" % largest)
	_run(600)
	check_equal(_get_delivered(), fed, "tout finit livré")


func test_blocked_line_can_still_be_diverted() -> void:
	_line(Vector2i(1, 5), 5, EAST)
	var gate: Building = _place(&"gate", 6, 5)
	_line(Vector2i(7, 5), 3, EAST)
	_line(Vector2i(6, 6), 6, SOUTH)
	var counter: Building = _place(&"counter", 7, 6, NORTH)
	_run(1)
	check_equal(_logic.sources[counter.id].get_setting(), 5, "seuil par défaut")
	_feed(30)
	_run(100)
	check_equal(gate.state, Building.DIVERTED, "la ligne pleine dévie le surplus")
	check(_factory.get_building_at(Vector2i(6, 9)).segment.items.size() > 5, "le surplus descend")


func test_counter_limits_a_stock() -> void:
	_line(Vector2i(1, 5), 5, EAST)
	_place(&"gate", 6, 5)
	_line(Vector2i(7, 5), 4, EAST)
	var counter: Building = _place(&"counter", 8, 6, NORTH)
	_run(1)
	_feed(40)
	_run(100)
	var stock: int = _factory.get_building_at(Vector2i(8, 5)).segment.items.size()
	check(stock >= 5 and stock <= 8, "stock limité autour de 5 : %d" % stock)
	check_equal(_logic.get_count(_logic.sources[counter.id]), stock, "valeur affichée")


func test_counter_reads_machine_stock() -> void:
	var smelter: Building = _place(&"smelter", 8, 8)
	var counter: Building = _place(&"counter", 7, 8, EAST)
	smelter.stock_in[&"metal"] = 3
	smelter.stock_out[&"plate"] = 2
	check_equal(_logic.get_count(_logic.sources[counter.id]), 5, "entrée et sortie")


func test_timer_alternates() -> void:
	var timer: Building = _place(&"timer", 6, 8)
	var changes: Array[int] = []
	var active: bool = false
	for i: int in 160:
		_run(1)
		if _logic.sources[timer.id].active != active:
			active = not active
			changes.append(i + 1)
	check_equal(changes, [50, 100, 150] as Array[int], "un changement toutes les 5 s")


func test_source_cut_from_the_core_keeps_its_signal() -> void:
	var timer: Building = _place(&"timer", 6, 8)
	_run(50)
	check(_logic.sources[timer.id].active, "signal actif")
	_network.cut_link(_network.get_links(timer)[0].id)
	_run(200)
	check(_logic.sources[timer.id].active, "signal figé")


func test_wiring() -> void:
	var near: Building = _place(&"counter", 6, 6, NORTH)
	var gate: Building = _place(&"gate", 6, 5)
	check_equal(_logic.wires.get(gate.id, 0), near.id, "fil automatique")
	var other: Building = _place(&"timer", 4, 6)
	check_equal(_logic.wires[gate.id], near.id, "une porte déjà reliée ne change pas")
	_logic.toggle_wire(gate, other)
	check_equal(_logic.wires[gate.id], other.id, "nouvelle source")
	_logic.toggle_wire(other, gate)
	check(not _logic.wires.has(gate.id), "fil retiré")
	var far: Building = _place(&"gate", 20, 15)
	check_equal(_logic.check_wire(other, far), LogicSystem.TOO_FAR, "trop loin")
	check_equal(_logic.check_wire(near, other), LogicSystem.NOT_A_PAIR, "deux sources")
	_logic.toggle_wire(gate, other)
	_factory.remove(other.id)
	check(not _logic.wires.has(gate.id), "source démontée")
	_run(1)
	check_equal(gate.state, Building.OPEN, "porte ouverte sans signal")


func test_removing_the_side_line_reopens_the_gate() -> void:
	var gate: Building = _make_gated_line()
	_line(Vector2i(6, 6), 2, SOUTH)
	var timer: Building = _place(&"timer", 7, 7)
	_run(1)
	_logic.sources[timer.id].elapsed = -1000.0
	_logic.sources[timer.id].active = true
	_feed(20)
	_run(50)
	_factory.remove(_factory.get_building_at(Vector2i(6, 6)).id)
	_run(5)
	check_equal(gate.state, Building.CLOSED, "plus de sortie à droite : fermée")
	check(not gate.diverted, "les items restants partent tout droit")
