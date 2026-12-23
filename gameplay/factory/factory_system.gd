class_name FactorySystem
extends SimulationSystem
## Usine d'une zone : grille, construction, machines, convoyeurs, livraisons et crédits.

signal building_added(building: Building)
signal building_dropped(building: Building)
## Un bâtiment vient d'être détruit ou réparé.
signal building_condition_changed
signal worker_replaced
signal worker_rehired
signal goods_delivered(amount: int)

const VALID: StringName = &"valid"
const OUT_OF_ZONE: StringName = &"out_of_zone"
const OCCUPIED: StringName = &"occupied"
const NO_DEPOSIT: StringName = &"no_deposit"
const TOO_EXPENSIVE: StringName = &"too_expensive"

## Une machine garde d'avance de quoi lancer ce nombre de recettes, et stocke autant de produits finis.
const STOCK_RECIPES: int = 2
const FLOW_PERIOD_SECONDS: float = 1.0

var catalog: FactoryCatalog
var zone: Zone
var credits: int
var buildings: Dictionary[int, Building] = {}
var segments: Array[ConveyorSegment] = []
## Ressource -> quantité livrée depuis le début.
var delivered: Dictionary[StringName, int] = {}

var _by_cell: Dictionary[Vector2i, Building] = {}
var _machines: Array[Building] = []
var _gates: Array[Building] = []
# Bâtiments qui reçoivent des items : entrées de segment, machines, points de livraison.
var _consumers: Array[Building] = []
var _next_id: int = 1
var _next_segment_id: int = 1
var _layout_changed: bool = false
var _flow_totals: Dictionary[int, int] = {}


func _init(factory_catalog: FactoryCatalog, factory_zone: Zone) -> void:
	catalog = factory_catalog
	zone = factory_zone
	credits = zone.start_credits
	for entry: Dictionary in zone.buildings:
		_add_building(catalog.types[entry["type"]], entry["cell"], entry["rotation"])


func step(tick: int, tick_duration: float) -> void:
	update_layout()
	for gate: Building in _gates:
		_update_gate(gate)
	for segment: ConveyorSegment in segments:
		segment.advance()
	for consumer: Building in _consumers:
		_pull(consumer)
	for machine: Building in _machines:
		_work(machine, tick_duration)
	if tick % roundi(FLOW_PERIOD_SECONDS / tick_duration) == 0:
		_report_flows()


# --- Construction ---

func get_building_at(cell: Vector2i) -> Building:
	return _by_cell.get(cell)


## Dit si l'on peut construire ici : VALID, ou la raison du refus.
func check_placement(type_id: StringName, cell: Vector2i) -> StringName:
	var type: BuildingType = catalog.types[type_id]
	if not zone.contains(cell):
		return OUT_OF_ZONE
	if _by_cell.has(cell):
		return OCCUPIED
	if type.needs_deposit and not zone.deposits.has(cell):
		return NO_DEPOSIT
	if type.cost > credits:
		return TOO_EXPENSIVE
	return VALID


## Construit et renvoie le bâtiment, ou null si l'emplacement est refusé.
func place(type_id: StringName, cell: Vector2i, rotation_steps: int) -> Building:
	var type: BuildingType = catalog.types[type_id]
	if not type.buildable or check_placement(type_id, cell) != VALID:
		return null
	credits -= type.cost
	return _add_building(type, cell, rotation_steps)


## Démonte un bâtiment et rembourse son prix, moins la réparation pour une épave. Les robots ne sont
## pas remboursés.
func remove(id: int) -> bool:
	var building: Building = buildings.get(id)
	if building == null or not building.type.buildable:
		return false
	credits += building.type.cost - (get_repair_cost(building) if building.is_broken() else 0)
	buildings.erase(id)
	_by_cell.erase(building.cell)
	_machines.erase(building)
	_gates.erase(building)
	_layout_changed = true
	building_dropped.emit(building)
	Events.building_removed.emit(id, &"player")
	return true


func rotate_building(id: int, rotation_steps: int) -> void:
	var building: Building = buildings.get(id)
	var steps: int = posmod(rotation_steps, Building.DIRECTIONS.size())
	if building == null or not building.type.buildable or building.rotation_steps == steps:
		return
	building.rotation_steps = steps
	_layout_changed = true
	Events.building_rotated.emit(id, steps)


## Remplace l'ouvrier d'une machine par un robot, ou l'inverse. Renvoie false si c'est impossible.
func set_operator(id: int, operator: StringName) -> bool:
	var machine: Building = buildings.get(id)
	if machine == null or not machine.is_machine() or machine.is_broken() or machine.operator == operator:
		return false
	if catalog.operator_costs[operator] > credits:
		return false
	credits -= catalog.operator_costs[operator]
	machine.operator = operator
	Events.operator_changed.emit(id, operator)
	if operator == Building.ROBOT:
		worker_replaced.emit()
	else:
		worker_rehired.emit()
	return true


## Vitesse accordée par le réseau de contrôle (0 à 1).
func set_network_speed(building: Building, speed: float) -> void:
	building.network_speed = speed
	if building.is_machine():
		_update_state(building)


## Détruit une machine ou un générateur (sabotage). L'épave garde sa place, ses câbles et son robot,
## mais perd ses stocks.
func break_building(id: int) -> void:
	var building: Building = buildings.get(id)
	if building == null or building.is_broken():
		return
	building.working = false
	building.progress = 0.0
	building.stock_in.clear()
	building.stock_out.clear()
	_set_state(building, Building.BROKEN)
	building_condition_changed.emit()


## Répare une épave. Renvoie false si le bâtiment est intact ou si les crédits manquent.
func repair_building(id: int) -> bool:
	var building: Building = buildings.get(id)
	if building == null or not building.is_broken() or not spend(get_repair_cost(building)):
		return false
	_set_state(building, Building.IDLE)
	building_condition_changed.emit()
	return true


func get_repair_cost(building: Building) -> int:
	return ceili(building.type.cost * catalog.repair_share)


func spend(amount: int) -> bool:
	if amount > credits:
		return false
	credits -= amount
	return true


## Signal reçu par une porte. Elle change de sortie dès que ses items sont passés.
func set_gate_signal(gate: Building, active: bool) -> void:
	gate.signal_active = active


## Quantité d'items sur la ligne d'un convoyeur, ou dans les stocks d'une machine.
func count_items(building: Building) -> int:
	if building.is_conveyor():
		return building.segment.items.size() if building.segment != null else 0
	var total: int = 0
	for stock: Dictionary[StringName, int] in [building.stock_in, building.stock_out]:
		for amount: int in stock.values():
			total += amount
	return total


func count_operators(operator: StringName) -> int:
	var count: int = 0
	for machine: Building in _machines:
		if machine.operator == operator:
			count += 1
	return count


func _add_building(type: BuildingType, cell: Vector2i, rotation_steps: int) -> Building:
	var building: Building = Building.new()
	building.id = _next_id
	building.type = type
	building.cell = cell
	building.rotation_steps = posmod(rotation_steps, Building.DIRECTIONS.size())
	_next_id += 1
	buildings[building.id] = building
	_by_cell[cell] = building
	if building.is_machine():
		_machines.append(building)
	if building.is_gate():
		_gates.append(building)
		building.state = Building.OPEN
	_layout_changed = true
	Events.building_placed.emit(building.id, type.id, cell, building.rotation_steps)
	building_added.emit(building)
	return building


# --- Tracé des convoyeurs ---

## Recalcule les liaisons et les segments si le plan a changé. Appelé à chaque tick, et par le
## rendu quand le jeu est en pause.
func update_layout() -> void:
	if not _layout_changed:
		return
	_layout_changed = false
	_link_feeders()
	_rebuild_segments()
	_consumers.clear()
	for building: Building in buildings.values():
		if building.is_conveyor() and building.segment.conveyors[0] != building:
			continue
		if not building.feeders.is_empty():
			_consumers.append(building)


func _get_target(building: Building) -> Building:
	return _get_target_toward(building, building.get_direction())


func _get_target_toward(building: Building, direction: Vector2i) -> Building:
	if not building.is_machine() and not building.is_conveyor():
		return null
	var target: Building = _by_cell.get(building.cell + direction)
	if target == null or target.type.kind == BuildingType.Kind.NETWORK:
		return null
	if target.type.kind == BuildingType.Kind.DELIVERY:
		return target
	# Deux bâtiments face à face ne s'alimentent pas.
	return null if target.get_direction() == -direction else target


func _link_feeders() -> void:
	for building: Building in buildings.values():
		building.feeders.clear()
	for building: Building in buildings.values():
		var target: Building = _get_target(building)
		if target != null:
			target.feeders.append(building)
	for gate: Building in _gates:
		var side: Building = _get_target_toward(gate, gate.get_side_direction())
		gate.has_side_exit = side != null
		if side != null:
			side.feeders.append(gate)


# Un segment dont le tracé n'a pas changé est gardé tel quel, avec son identifiant et son compteur.
func _rebuild_segments() -> void:
	var old_segments: Dictionary[int, ConveyorSegment] = {}
	for segment: ConveyorSegment in segments:
		old_segments[segment.conveyors[0].id] = segment
	_build_segments()
	var changed: Array[ConveyorSegment] = []
	for i: int in segments.size():
		var start: int = segments[i].conveyors[0].id
		var old: ConveyorSegment = old_segments.get(start)
		if old == null or old.conveyors != segments[i].conveyors:
			changed.append(segments[i])
			continue
		segments[i] = old
		old_segments.erase(start)
		for conveyor: Building in old.conveyors:
			conveyor.segment = old
	_restore_items(changed, _collect_items(old_segments.values()))


func _build_segments() -> void:
	segments = []
	var conveyors: Array[Building] = []
	for building: Building in buildings.values():
		if building.is_conveyor():
			building.segment = null
			conveyors.append(building)
	for conveyor: Building in conveyors:
		if not _continues_previous(conveyor):
			_trace_segment(conveyor)
	# Il ne reste que des boucles fermées : on les ouvre à un endroit quelconque.
	for conveyor: Building in conveyors:
		if conveyor.segment == null:
			_trace_segment(conveyor)


# Une porte occupe toujours un segment à elle seule.
func _continues_previous(conveyor: Building) -> bool:
	if conveyor.is_gate() or conveyor.feeders.size() != 1:
		return false
	return conveyor.feeders[0].is_conveyor() and not conveyor.feeders[0].is_gate()


func _trace_segment(start: Building) -> void:
	var segment: ConveyorSegment = ConveyorSegment.new(
			_next_segment_id, catalog.conveyor_units_per_tick, catalog.item_spacing)
	_next_segment_id += 1
	segments.append(segment)
	var conveyor: Building = start
	while conveyor != null and conveyor.segment == null:
		conveyor.segment = segment
		segment.conveyors.append(conveyor)
		segment.length += ConveyorSegment.CELL_UNITS
		var target: Building = _get_target(conveyor)
		conveyor = target if target != null and target.is_conveyor() and _continues_previous(target) else null


# Convoyeur -> liste de [item, position dans la cellule, dernier déplacement], du premier au dernier.
func _collect_items(from: Array[ConveyorSegment]) -> Dictionary[int, Array]:
	var result: Dictionary[int, Array] = {}
	for segment: ConveyorSegment in from:
		var positions: PackedFloat32Array = segment.get_positions()
		for i: int in positions.size():
			var position: int = roundi(positions[i])
			var index: int = clampi(floori(float(position) / ConveyorSegment.CELL_UNITS), 0, segment.conveyors.size() - 1)
			var id: int = segment.conveyors[index].id
			if not result.has(id):
				result[id] = []
			result[id].append([segment.items[i], position - index * ConveyorSegment.CELL_UNITS, segment.get_last_move(i)])
	return result


func _restore_items(into: Array[ConveyorSegment], items_by_conveyor: Dictionary[int, Array]) -> void:
	for segment: ConveyorSegment in into:
		for index: int in range(segment.conveyors.size() - 1, -1, -1):
			for entry: Array in items_by_conveyor.get(segment.conveyors[index].id, []):
				var item: StringName = entry[0]
				var offset: int = entry[1]
				var last_move: int = entry[2]
				segment.restore_item(item, index * ConveyorSegment.CELL_UNITS + offset, last_move)


# --- Portes ---

# Une porte ne change de sortie qu'une fois vide, pour que ses items ne sautent pas de côté. Un item
# resté au bout est bloqué par la suite de la ligne : il part alors avec la nouvelle sortie.
func _update_gate(gate: Building) -> void:
	var wanted: bool = _wants_side_exit(gate)
	if gate.diverted != wanted and (gate.segment.items.is_empty() or gate.segment.has_item_at_exit()):
		gate.diverted = wanted
	var state: StringName = Building.DIVERTED if gate.diverted else Building.OPEN
	if gate.signal_active and not gate.has_side_exit:
		state = Building.CLOSED
	if gate.state != state:
		gate.state = state
		Events.gate_state_changed.emit(gate.id, state)


func _wants_side_exit(gate: Building) -> bool:
	return gate.signal_active and gate.has_side_exit


func _is_gate_ready(gate: Building) -> bool:
	return gate.state != Building.CLOSED and gate.diverted == _wants_side_exit(gate)


# --- Production ---

# Un receveur sert ses fournisseurs à tour de rôle, pour qu'aucun ne soit bloqué par les autres.
func _pull(consumer: Building) -> void:
	var count: int = consumer.feeders.size()
	var first: int = consumer.next_feeder
	for offset: int in count:
		var index: int = (first + offset) % count
		var feeder: Building = consumer.feeders[index]
		var item: StringName = _peek_output(feeder, consumer)
		if item == &"" or not _can_accept(consumer, item):
			continue
		_accept(consumer, item, _take_output(feeder, item))
		consumer.next_feeder = (index + 1) % count


func _peek_output(feeder: Building, consumer: Building) -> StringName:
	if feeder.is_gate() and feeder.cell + feeder.get_exit_direction() != consumer.cell:
		return &""
	if feeder.is_conveyor():
		return feeder.segment.items[0] if feeder.segment.has_item_at_exit() else &""
	for item: StringName in feeder.stock_out:
		if feeder.stock_out[item] > 0:
			return item
	return &""


# Renvoie le dernier déplacement de l'item, pour que le rendu reste continu.
func _take_output(feeder: Building, item: StringName) -> int:
	if feeder.is_conveyor():
		return feeder.segment.pop_front()
	feeder.stock_out[item] -= 1
	return 0


func _can_accept(consumer: Building, item: StringName) -> bool:
	if consumer.is_broken():
		return false
	match consumer.type.kind:
		BuildingType.Kind.CONVEYOR:
			return consumer.segment.has_room()
		BuildingType.Kind.GATE:
			return _is_gate_ready(consumer) and consumer.segment.has_room()
		BuildingType.Kind.DELIVERY:
			return catalog.prices.has(item)
	var needed: int = consumer.type.inputs.get(item, 0)
	return consumer.stock_in.get(item, 0) < needed * STOCK_RECIPES


func _accept(consumer: Building, item: StringName, entry_move: int) -> void:
	match consumer.type.kind:
		BuildingType.Kind.CONVEYOR, BuildingType.Kind.GATE:
			consumer.segment.push_back(item, entry_move)
		BuildingType.Kind.DELIVERY:
			credits += catalog.prices[item]
			delivered[item] = delivered.get(item, 0) + 1
			Events.delivery_completed.emit(consumer.id, item, 1)
			goods_delivered.emit(1)
		BuildingType.Kind.MACHINE:
			consumer.stock_in[item] = consumer.stock_in.get(item, 0) + 1


func _work(machine: Building, tick_duration: float) -> void:
	if machine.is_broken() or machine.network_speed <= 0.0:
		return
	if not machine.working:
		machine.working = _start_recipe(machine)
	if machine.working:
		_advance_recipe(machine, tick_duration)
	_update_state(machine)


func _advance_recipe(machine: Building, tick_duration: float) -> void:
	var recipe_ticks: float = machine.type.recipe_seconds / tick_duration
	machine.progress += catalog.operator_speeds[machine.operator] * machine.network_speed
	if machine.progress < recipe_ticks:
		return
	machine.progress -= recipe_ticks
	for item: StringName in machine.type.outputs:
		machine.stock_out[item] = machine.stock_out.get(item, 0) + machine.type.outputs[item]
	machine.working = _start_recipe(machine)
	if not machine.working:
		machine.progress = 0.0


func _start_recipe(machine: Building) -> bool:
	for item: StringName in machine.type.outputs:
		if machine.stock_out.get(item, 0) >= machine.type.outputs[item] * STOCK_RECIPES:
			return false
	for item: StringName in machine.type.inputs:
		if machine.stock_in.get(item, 0) < machine.type.inputs[item]:
			return false
	for item: StringName in machine.type.inputs:
		machine.stock_in[item] -= machine.type.inputs[item]
	return true


func _update_state(machine: Building) -> void:
	if machine.is_broken():
		return
	var state: StringName = Building.IDLE
	if machine.network_speed <= 0.0:
		state = Building.UNLINKED
	elif machine.working:
		state = Building.RUNNING if machine.network_speed >= 1.0 else Building.SLOWED
	_set_state(machine, state)


func _set_state(building: Building, state: StringName) -> void:
	if building.state != state:
		building.state = state
		Events.machine_state_changed.emit(building.id, state)


func _report_flows() -> void:
	var totals: Dictionary[int, int] = {}
	for segment: ConveyorSegment in segments:
		totals[segment.id] = segment.total_out
		var rate: float = (segment.total_out - _flow_totals.get(segment.id, 0)) / FLOW_PERIOD_SECONDS
		Events.flow_updated.emit(segment.id, rate, segment.items.size())
	_flow_totals = totals
