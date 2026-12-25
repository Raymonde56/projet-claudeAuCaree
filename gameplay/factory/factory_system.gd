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
## Livraison d'une ressource, à l'usine comme au marché.
signal item_delivered(item: StringName)
## Livraison à prix réduit, dans un village.
signal goods_shared(amount: int)
## Un chantier a reçu un objet. Il n'est ni payé, ni compté comme une livraison.
signal item_used(site: Building, item: StringName)

const VALID: StringName = &"valid"
const OUT_OF_ZONE: StringName = &"out_of_zone"
const OCCUPIED: StringName = &"occupied"
const NO_DEPOSIT: StringName = &"no_deposit"
const TOO_EXPENSIVE: StringName = &"too_expensive"
const LOCKED: StringName = &"locked"
const ON_ROAD: StringName = &"on_road"
const OUTSIDE_SITE: StringName = &"outside_site"
const NO_ROAD: StringName = &"no_road"
const ON_RAIL: StringName = &"on_rail"
## Une gare se pose le long de la voie ferrée, assez loin d'une autre pour que deux trains tiennent à l'arrêt.
const NO_RAIL: StringName = &"no_rail"
const STATION_NEAR: StringName = &"station_near"
const STATION: StringName = &"station"
const STATION_GAP: int = 15
const AMOUNTS: Dictionary = {JsonFile.ANY: TYPE_FLOAT}
const SAVE_SCHEMA: Dictionary = {
	"credits": TYPE_FLOAT,
	"next_id": TYPE_FLOAT,
	"delivered": AMOUNTS,
	"shared": AMOUNTS,
	"produced": AMOUNTS,
	"accounts": FactoryAccounts.SAVE_SCHEMA,
	"buildings": {JsonFile.ANY: {
		"id": TYPE_FLOAT, "type": TYPE_STRING, "cell": JsonFile.CELL, "rotation": TYPE_FLOAT,
		"operator": TYPE_STRING, "state": TYPE_STRING, "working": TYPE_BOOL, "progress": TYPE_FLOAT,
		"network_speed": TYPE_FLOAT, "stock_in": AMOUNTS, "stock_out": AMOUNTS, "next_feeder": TYPE_FLOAT,
		"signal_active": TYPE_BOOL, "diverted": TYPE_BOOL,
		"next_exit": TYPE_FLOAT, "sort_rules": {JsonFile.ANY: TYPE_STRING},
	}},
	"items": {JsonFile.ANY: {
		"conveyor": TYPE_FLOAT, "item": TYPE_STRING, "offset": TYPE_FLOAT, "last_move": TYPE_FLOAT,
		"entry": TYPE_FLOAT, "exit": TYPE_FLOAT,
	}},
}

## Tapis qui se disputent l'entrée d'un autre : l'arrière passe d'abord, puis la droite, puis la gauche.
const FEEDER_PRIORITY: Array[int] = [Building.BACK, Building.RIGHT, Building.LEFT]
## Trajet noté pour un item hors d'un aiguillage.
const STRAIGHT: Vector2i = Vector2i(Building.BACK, Building.FRONT)
const FLOW_PERIOD_SECONDS: float = 1.0

var catalog: FactoryCatalog
var zone: Zone
var credits: int
var accounts: FactoryAccounts
var buildings: Dictionary[int, Building] = {}
var segments: Array[ConveyorSegment] = []
## Ressource -> quantité livrée depuis le début.
var delivered: Dictionary[StringName, int] = {}
## La même chose pour les livraisons aux villages, déjà comptées dans `delivered`.
var shared: Dictionary[StringName, int] = {}
## Ressource -> quantité sortie des machines depuis le début.
var produced: Dictionary[StringName, int] = {}
## Bâtiments que l'histoire n'a pas encore débloqués (ensemble).
var locked: Dictionary[StringName, bool] = {}
## Grève : les machines tenues par des ouvriers ne tournent plus.
var is_on_strike: bool = false
## Conducteurs de camions, payés comme les ouvriers des machines.
var drivers: int = 0
## Gardiens payés sans tenir de machine, embauchés par un choix de l'histoire.
var gate_keepers: int = 0
## Camions conduits par l'IA.
var robot_drivers: int = 0
## Réglage fin des machines : multiplie la vitesse de toutes. Seuls les ingénieurs du barrage le changent.
var tuning: float = 1.0
## Machine -> vitesse que le savoir-faire des artisans donne à un ouvrier qui la tient (CraftSystem).
var craft_speeds: Dictionary[StringName, float] = {}

## Unités déjà extraites de chaque cellule d'une veine. Démonter la machine ne la remplit pas.
var dug: Dictionary[Vector2i, int] = {}

var _by_cell: Dictionary[Vector2i, Building] = {}
var _machines: Array[Building] = []
var _gates: Array[Building] = []
var _junctions: Array[Building] = []
# Segments dans l'ordre où ils avancent : ceux de l'aval d'abord.
var _advance_order: Array[ConveyorSegment] = []
# Bâtiments qui reçoivent des items : entrées de segment, machines, points de livraison.
var _consumers: Array[Building] = []
var _next_id: int = 1
var _next_segment_id: int = 1
var _layout_changed: bool = false
var _flow_totals: Dictionary[int, int] = {}


func _init(factory_catalog: FactoryCatalog, factory_zone: Zone) -> void:
	catalog = factory_catalog
	zone = factory_zone
	accounts = FactoryAccounts.new(catalog)
	credits = zone.start_credits
	for entry: Dictionary in zone.buildings:
		_add_building(catalog.types[entry["type"]], entry["cell"], entry["rotation"])


func step(tick: int, tick_duration: float) -> void:
	update_layout()
	accounts.step(tick_duration)
	credits -= accounts.take_wages(count_paid_workers(), credits, tick_duration)
	for gate: Building in _gates:
		_update_gate(gate)
	for junction: Building in _junctions:
		_release_lost_item(junction)
	for segment: ConveyorSegment in _advance_order:
		segment.advance(_get_clearance(segment))
	for consumer: Building in _consumers:
		_pull(consumer)
	for junction: Building in _junctions:
		if junction.is_sorter():
			_update_jam(junction, tick_duration)
	for machine: Building in _machines:
		_work(machine, tick_duration)
	if credits < catalog.salvage_below and tick % maxi(roundi(catalog.salvage_seconds / tick_duration), 1) == 0:
		credits += 1
	if tick % roundi(FLOW_PERIOD_SECONDS / tick_duration) == 0:
		_report_flows()


# --- Construction ---

func get_building_at(cell: Vector2i) -> Building:
	return _by_cell.get(cell)


## Dit si l'on peut construire ici : VALID, ou la raison du refus.
func check_placement(type_id: StringName, cell: Vector2i) -> StringName:
	var type: BuildingType = catalog.types[type_id]
	if locked.has(type_id):
		return LOCKED
	if not zone.contains(cell):
		return OUT_OF_ZONE
	if _by_cell.has(cell):
		return OCCUPIED
	if zone.roads.has(cell):
		return ON_ROAD
	if zone.rails.has(cell):
		return ON_RAIL
	if type.kind != BuildingType.Kind.NETWORK and not zone.is_on_site(cell):
		return OUTSIDE_SITE
	if type_id == STATION:
		if zone.find_rail_side(cell) == Zone.NO_SIDE:
			return NO_RAIL
		if _is_near_station(cell):
			return STATION_NEAR
	elif type.kind == BuildingType.Kind.DOCK and zone.find_road_side(cell, 0) == Zone.NO_SIDE:
		return NO_ROAD
	if type.deposit != &"" and zone.get_deposit(cell) != type.deposit:
		return NO_DEPOSIT
	if type.cost > credits:
		return TOO_EXPENSIVE
	return VALID


func _is_near_station(cell: Vector2i) -> bool:
	return buildings.values().any(func(building: Building) -> bool:
		return building.type.id == STATION and Vector2(building.cell).distance_to(cell) < STATION_GAP)


## Construit et renvoie le bâtiment, ou null si l'emplacement est refusé.
func place(type_id: StringName, cell: Vector2i, rotation_steps: int) -> Building:
	var type: BuildingType = catalog.types[type_id]
	if not type.buildable or check_placement(type_id, cell) != VALID:
		return null
	credits -= type.cost
	return _add_building(type, cell, get_placed_rotation(type_id, cell, rotation_steps))


## Orientation qu'aura le bâtiment : un quai se tourne seul vers la route.
func get_placed_rotation(type_id: StringName, cell: Vector2i, rotation_steps: int) -> int:
	if catalog.types[type_id].kind != BuildingType.Kind.DOCK:
		return rotation_steps
	var side: int = zone.find_rail_side(cell) if type_id == STATION else zone.find_road_side(cell, rotation_steps)
	return rotation_steps if side == Zone.NO_SIDE else side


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
	_junctions.erase(building)
	_layout_changed = true
	building_dropped.emit(building)
	Events.building_removed.emit(id, &"player")
	return true


func rotate_building(id: int, rotation_steps: int) -> void:
	var building: Building = buildings.get(id)
	var steps: int = posmod(rotation_steps, Building.DIRECTIONS.size())
	if building == null or not building.type.buildable or building.rotation_steps == steps or building.is_dock():
		return
	building.rotation_steps = steps
	_layout_changed = true
	Events.building_rotated.emit(id, steps)


## Remplace l'ouvrier d'une machine par un robot, ou l'inverse. Renvoie false si c'est impossible.
func set_operator(id: int, operator: StringName) -> bool:
	var machine: Building = buildings.get(id)
	if machine == null or not machine.is_machine() or machine.is_broken() or machine.operator == operator:
		return false
	if operator == Building.ROBOT and machine.type.human_only:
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


## Vitesse de la personne ou du robot qui tient cette machine, améliorations et savoir-faire compris.
func get_operator_speed(machine: Building) -> float:
	var craft: float = craft_speeds.get(machine.type.id, 1.0) if machine.operator == Building.HUMAN else 1.0
	return catalog.operator_speeds.get(machine.operator, 1.0) * craft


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


## Unités qu'une cellule de veine donne encore à plein débit. Zéro ailleurs que sur une veine.
func get_vein_left(cell: Vector2i) -> int:
	return zone.vein_amount - dug.get(cell, 0) if zone.veins.has(cell) else 0


## Vrai quand cette veine ne donne plus que son reste. Toujours faux pour un gisement ordinaire.
func is_vein_empty(cell: Vector2i) -> bool:
	return zone.veins.has(cell) and get_vein_left(cell) <= 0


func spend(amount: int) -> bool:
	if amount > credits:
		return false
	credits -= amount
	return true


## Signal reçu par une porte. Elle change de sortie dès que ses items sont passés.
func set_gate_signal(gate: Building, active: bool) -> void:
	gate.signal_active = active


## Règle le tri d'un côté : une ressource, JunctionRules.REST ou JunctionRules.CLOSED. Renvoie false si c'est impossible.
func set_sort_rule(id: int, side: int, rule: StringName) -> bool:
	var sorter: Building = buildings.get(id)
	if sorter == null or not sorter.can_sort(side, rule, catalog):
		return false
	if sorter.sort_rules[side] != rule:
		sorter.sort_rules[side] = rule
		Events.sort_rule_changed.emit(id, side, rule)
	return true


## Quantité d'items sur la ligne d'un convoyeur, ou dans les stocks d'une machine.
func count_items(building: Building) -> int:
	if building.is_conveyor():
		return building.segment.items.size() if building.segment != null else 0
	return building.get_stored()


func count_wrecks() -> int:
	return buildings.values().filter(func(building: Building) -> bool: return building.is_broken()).size()


func count_paid_workers() -> int:
	return count_operators(Building.HUMAN) + drivers + gate_keepers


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
	if building.is_junction():
		_junctions.append(building)
		for side: int in type.sorted_sides:
			building.sort_rules[side] = JunctionRules.REST
	_layout_changed = true
	Events.building_placed.emit(building.id, type.id, cell, building.rotation_steps)
	building_added.emit(building)
	return building


# --- Sauvegarde ---

func save_state() -> Dictionary:
	update_layout()
	var saved_buildings: Array[Dictionary] = []
	for building: Building in buildings.values():
		saved_buildings.append(building.save_state())
	var items: Array[Dictionary] = []
	var items_by_conveyor: Dictionary[int, Array] = _collect_items(segments)
	for id: int in items_by_conveyor:
		for entry: Array in items_by_conveyor[id]:
			items.append({"conveyor": id, "item": entry[0], "offset": entry[1], "last_move": entry[2],
					"entry": entry[3].x, "exit": entry[3].y})
	var values: Dictionary = {"credits": credits, "next_id": _next_id, "delivered": delivered, "shared": shared, "produced": produced,
			"accounts": accounts.save_state(),
			"buildings": saved_buildings, "items": items}
	if not dug.is_empty():
		values["dug"] = dug.keys().map(func(cell: Vector2i) -> Array: return [cell.x, cell.y, dug[cell]])
	return values


## Remplace les bâtiments de départ par ceux de la sauvegarde. À appeler avant de créer les autres
## systèmes, qui lisent l'usine à leur création.
func load_state(values: Dictionary, errors: Array[String]) -> void:
	buildings.clear()
	_by_cell.clear()
	_machines.clear()
	_gates.clear()
	_junctions.clear()
	for entry: Dictionary in values["buildings"]:
		_load_building(entry, errors)
	if not errors.is_empty():
		return
	credits = maxi(int(values["credits"]), 0)
	_next_id = maxi(int(values["next_id"]), buildings.keys().max() + 1 if not buildings.is_empty() else 1)
	for item: String in values["delivered"]:
		delivered[StringName(item)] = int(values["delivered"][item])
	for item: String in values["shared"]:
		shared[StringName(item)] = int(values["shared"][item])
	for item: String in values["produced"]:
		produced[StringName(item)] = int(values["produced"][item])
	accounts.load_state(values["accounts"])
	_load_dug(values.get("dug", []), errors)
	update_layout()
	_load_items(values["items"], errors)


# Facultatif dans une sauvegarde : seules les cartes à veines l'écrivent.
func _load_dug(entries: Variant, errors: Array[String]) -> void:
	dug.clear()
	if not entries is Array:
		errors.append("veines illisibles")
		return
	for entry: Variant in entries:
		if not entry is Array or entry.size() != 3 or not entry.all(func(value: Variant) -> bool: return value is float or value is int):
			errors.append("veine illisible")
			return
		var cell: Vector2i = Vector2i(int(entry[0]), int(entry[1]))
		if zone.veins.has(cell):
			dug[cell] = clampi(int(entry[2]), 0, zone.vein_amount)


## Ajoute les bâtiments d'origine d'une zone qui vient de s'agrandir.
func add_missing_buildings() -> void:
	for entry: Dictionary in zone.buildings:
		var type: BuildingType = catalog.types[entry["type"]]
		if type.kind == BuildingType.Kind.SITE:
			_add_missing_site(type, entry["cell"], entry["rotation"])
		elif not _by_cell.has(entry["cell"]):
			_add_building(type, entry["cell"], entry["rotation"])


# Une partie commencée avant l'arrivée des chantiers a peut-être construit à cet endroit : le chantier s'ouvre alors à côté.
func _add_missing_site(type: BuildingType, cell: Vector2i, rotation_steps: int) -> void:
	if buildings.values().any(func(building: Building) -> bool: return building.type == type):
		return
	var best: Vector2i = cell
	var best_distance: float = INF
	for x: int in zone.size.x:
		for y: int in zone.size.y:
			var place_cell: Vector2i = Vector2i(x, y)
			var distance: float = cell.distance_to(place_cell)
			if distance < best_distance and not _by_cell.has(place_cell) and zone.get_deposit(place_cell) == &"" and not zone.roads.has(place_cell) and not zone.rails.has(place_cell):
				best = place_cell
				best_distance = distance
	if best_distance < INF:
		_add_building(type, best, rotation_steps)


func _load_building(entry: Dictionary, errors: Array[String]) -> void:
	var type: BuildingType = catalog.types.get(StringName(entry["type"]))
	var cell: Vector2i = JsonFile.to_cell(entry["cell"])
	if type == null or not zone.contains(cell) or _by_cell.has(cell) or buildings.has(int(entry["id"])):
		errors.append("bâtiment impossible : %s en %s" % [entry["type"], cell])
		return
	_next_id = int(entry["id"])
	var building: Building = _add_building(type, cell, posmod(int(entry["rotation"]), Building.DIRECTIONS.size()))
	if not building.load_state(entry, catalog):
		errors.append("état impossible : %s en %s" % [entry["type"], cell])


func _load_items(entries: Array, errors: Array[String]) -> void:
	var items_by_conveyor: Dictionary[int, Array] = {}
	for entry: Dictionary in entries:
		var conveyor: Building = buildings.get(int(entry["conveyor"]))
		if conveyor == null or not conveyor.is_conveyor() or not catalog.prices.has(StringName(entry["item"])):
			errors.append("item impossible : %s" % entry["item"])
			return
		var sides: Vector2i = Vector2i(int(entry["entry"]), int(entry["exit"]))
		if conveyor.is_junction() and not (sides.x in conveyor.type.input_sides and sides.y in conveyor.type.output_sides):
			errors.append("trajet impossible : %s" % entry["item"])
			return
		var offset: int = clampi(int(entry["offset"]), -ConveyorSegment.CELL_UNITS, ConveyorSegment.CELL_UNITS)
		var last_move: int = clampi(int(entry["last_move"]), 0, catalog.conveyor_units_per_tick)
		items_by_conveyor.get_or_add(conveyor.id, []).append([StringName(entry["item"]), offset, last_move, sides])
	_restore_items(segments, items_by_conveyor)


# --- Tracé des convoyeurs ---

## Recalcule les liaisons et les segments si le plan a changé. Appelé à chaque tick, et par le
## rendu quand le jeu est en pause.
func update_layout() -> void:
	if not _layout_changed:
		return
	_layout_changed = false
	_link_feeders()
	_rebuild_segments()
	_sort_segments()
	_consumers.clear()
	for building: Building in buildings.values():
		if building.is_conveyor() and building.segment.conveyors[0] != building:
			continue
		if not building.feeders.is_empty():
			_consumers.append(building)


func _get_output_sides(building: Building) -> Array[int]:
	if building.is_junction():
		return building.type.output_sides
	if building.is_gate():
		return [Building.FRONT, Building.RIGHT]
	# L'avant d'un quai est à la route : ce qui est déchargé sort par l'arrière.
	return [Building.BACK] if building.is_dock() else [Building.FRONT]


func _get_target_toward(building: Building, direction: Vector2i) -> Building:
	if not building.is_machine() and not building.is_conveyor() and not building.is_dock():
		return null
	var target: Building = _by_cell.get(building.cell + direction)
	if target == null or target.type.kind == BuildingType.Kind.NETWORK:
		return null
	if target.type.kind == BuildingType.Kind.DELIVERY or target.is_site():
		return target
	if target.is_junction():
		return target if target.get_side_of(building.cell) in target.type.input_sides else null
	# Deux bâtiments face à face ne s'alimentent pas.
	return null if target.get_direction() == -direction else target


func _link_feeders() -> void:
	for building: Building in buildings.values():
		building.feeders.clear()
		building.exits.clear()
		building.is_refused = false
	for building: Building in buildings.values():
		for side: int in _get_output_sides(building):
			var target: Building = _get_target_toward(building, building.get_direction_of(side))
			if target != null:
				building.exits[side] = target
				target.feeders.append(building)
	for building: Building in buildings.values():
		if building.is_belt():
			_keep_one_belt(building)
	for gate: Building in _gates:
		gate.has_side_exit = gate.exits.has(Building.RIGHT)


# Un tapis n'en reçoit qu'un autre : pour en réunir deux, il faut un fusionneur. Les machines ne comptent pas.
# Le choix dépend de la place des tapis, jamais de l'ordre de construction.
func _keep_one_belt(belt: Building) -> void:
	var by_side: Dictionary[int, Building] = {}
	for feeder: Building in belt.feeders:
		if feeder.is_conveyor():
			by_side[belt.get_side_of(feeder.cell)] = feeder
	var is_fed: bool = false
	for side: int in FEEDER_PRIORITY:
		if not by_side.has(side):
			continue
		if is_fed:
			var refused: Building = by_side[side]
			belt.feeders.erase(refused)
			refused.exits.erase(refused.get_side_of(belt.cell))
			refused.is_refused = true
		is_fed = true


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


# Une porte ou un aiguillage occupe toujours un segment à lui seul.
func _continues_previous(conveyor: Building) -> bool:
	return conveyor.is_belt() and conveyor.feeders.size() == 1 and conveyor.feeders[0].is_belt()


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
		var target: Building = conveyor.exits.get(Building.FRONT) if conveyor.is_belt() else null
		conveyor = target if target != null and _continues_previous(target) else null


# Parcours en profondeur : un segment est rangé après tous ceux qu'il alimente. Une boucle est coupée quelque part.
func _sort_segments() -> void:
	_advance_order.clear()
	var seen: Dictionary[ConveyorSegment, bool] = {}
	for start: ConveyorSegment in segments:
		if seen.has(start):
			continue
		seen[start] = true
		var stack: Array[ConveyorSegment] = [start]
		while not stack.is_empty():
			var next: ConveyorSegment = _find_unseen_exit(stack.back(), seen)
			if next != null:
				seen[next] = true
				stack.append(next)
				continue
			var segment: ConveyorSegment = stack.pop_back()
			segment.rank = _advance_order.size()
			_advance_order.append(segment)


func _find_unseen_exit(segment: ConveyorSegment, seen: Dictionary[ConveyorSegment, bool]) -> ConveyorSegment:
	for target: Building in segment.conveyors.back().exits.values():
		if target.is_conveyor() and not seen.has(target.segment):
			return target.segment
	return null


# Convoyeur -> liste de [item, position dans la cellule, dernier déplacement, trajet], du premier au dernier.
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
			var conveyor: Building = segment.conveyors[index]
			result[id].append([segment.items[i], position - index * ConveyorSegment.CELL_UNITS, segment.get_last_move(i),
					conveyor.get_item_sides(i) if conveyor.is_junction() else STRAIGHT])
	return result


func _restore_items(into: Array[ConveyorSegment], items_by_conveyor: Dictionary[int, Array]) -> void:
	for segment: ConveyorSegment in into:
		for index: int in range(segment.conveyors.size() - 1, -1, -1):
			for entry: Array in items_by_conveyor.get(segment.conveyors[index].id, []):
				var item: StringName = entry[0]
				var offset: int = entry[1]
				var last_move: int = entry[2]
				segment.restore_item(item, index * ConveyorSegment.CELL_UNITS + offset, last_move)
				if segment.conveyors[index].is_junction():
					segment.conveyors[index].item_sides.append(entry[3])


# Distance que la tête d'un segment garde avec sa sortie : l'item parti juste avant peut y être encore arrêté.
func _get_clearance(segment: ConveyorSegment) -> int:
	if segment.items.is_empty():
		return 0
	var last: Building = segment.conveyors.back()
	var target: Building = last.exits.get(_get_head_side(last))
	# Dans une boucle, le segment suivant n'a pas encore avancé : on ne le compte pas, sinon tout se fige.
	if target == null or not target.is_conveyor() or target.segment.rank >= segment.rank:
		return 0
	if target.is_junction() and not target.item_sides.is_empty() \
			and target.item_sides.back().x != target.get_side_of(last.cell):
		return 0
	return target.segment.get_clearance()


# Côté par lequel sort l'item de tête d'un convoyeur.
func _get_head_side(conveyor: Building) -> int:
	if conveyor.is_junction():
		return conveyor.item_sides[0].y
	return Building.RIGHT if conveyor.diverted else Building.FRONT


# --- Aiguillages ---

# Un item dont la sortie n'est plus raccordée en prend une autre.
func _release_lost_item(junction: Building) -> void:
	if junction.item_sides.is_empty() or junction.exits.has(junction.item_sides[0].y):
		return
	var side: int = JunctionRules.choose_exit(junction, junction.segment.items[0], catalog)
	if side != JunctionRules.NO_SIDE:
		junction.item_sides[0].y = side


func _update_jam(sorter: Building, tick_duration: float) -> void:
	var waiting: Dictionary[int, StringName] = {}
	for feeder: Building in sorter.feeders:
		var item: StringName = _peek_output(feeder, sorter)
		if item != &"":
			waiting[sorter.get_side_of(feeder.cell)] = item
	var side: int = JunctionRules.find_jam(sorter, waiting, catalog)
	sorter.jam_ticks = sorter.jam_ticks + 1 if side == sorter.jam_candidate else 0
	sorter.jam_candidate = side
	sorter.jammed_side = side if sorter.jam_ticks * tick_duration >= catalog.jam_seconds else JunctionRules.NO_SIDE


# --- Portes ---

# Une porte ne change de sortie qu'une fois vide, pour que ses items ne sautent pas de côté. Un item
# resté au bout est bloqué par la suite de la ligne : il part alors avec la nouvelle sortie.
func _update_gate(gate: Building) -> void:
	var wanted: bool = gate.wants_side_exit()
	if gate.diverted != wanted and (gate.segment.items.is_empty() or _is_blocked(gate)):
		gate.diverted = wanted
	var state: StringName = Building.DIVERTED if gate.diverted else Building.OPEN
	if gate.signal_active and not gate.has_side_exit:
		state = Building.CLOSED
	if gate.state != state:
		gate.state = state
		Events.gate_state_changed.emit(gate.id, state)


func _is_blocked(gate: Building) -> bool:
	if gate.segment.has_item_at_exit():
		return true
	var clearance: int = _get_clearance(gate.segment)
	return clearance > 0 and gate.segment.is_head_held(clearance) and gate.exits[_get_head_side(gate)].segment.is_tail_still()


# --- Production ---

# Un receveur sert ses fournisseurs à tour de rôle, pour qu'aucun ne soit bloqué par les autres.
func _pull(consumer: Building) -> void:
	var count: int = consumer.feeders.size()
	var first: int = consumer.next_feeder
	for offset: int in count:
		var index: int = (first + offset) % count
		var feeder: Building = consumer.feeders[index]
		var item: StringName = _peek_output(feeder, consumer)
		if item == &"" or not _can_accept(consumer, feeder, item):
			continue
		_accept(consumer, feeder, item, _take_output(feeder, item))
		consumer.next_feeder = (index + 1) % count


func _peek_output(feeder: Building, consumer: Building) -> StringName:
	if feeder.is_conveyor():
		if not feeder.segment.has_item_at_exit() or feeder.exits.get(_get_head_side(feeder)) != consumer:
			return &""
		return feeder.segment.items[0]
	for item: StringName in feeder.stock_out:
		if feeder.stock_out[item] > 0:
			return item
	return &""


# Renvoie le dernier déplacement de l'item, pour que le rendu reste continu.
func _take_output(feeder: Building, item: StringName) -> int:
	if feeder.is_junction():
		feeder.item_sides.pop_front()
	if feeder.is_conveyor():
		return feeder.segment.pop_front()
	feeder.stock_out[item] -= 1
	return 0


func _can_accept(consumer: Building, feeder: Building, item: StringName) -> bool:
	if consumer.is_broken():
		return false
	match consumer.type.kind:
		BuildingType.Kind.CONVEYOR:
			return consumer.segment.has_room()
		BuildingType.Kind.GATE:
			return consumer.is_gate_ready() and consumer.segment.has_room()
		BuildingType.Kind.JUNCTION:
			return consumer.segment.has_room() \
					and JunctionRules.allows_entry(consumer, item, consumer.get_side_of(feeder.cell)) \
					and JunctionRules.choose_exit(consumer, item, catalog) != JunctionRules.NO_SIDE
		BuildingType.Kind.DELIVERY:
			return catalog.prices.has(item)
		BuildingType.Kind.SITE:
			return consumer.needs.get(item, 0) > 0
		BuildingType.Kind.DOCK:
			return consumer.get_stored() < consumer.type.capacity
	return consumer.stock_in.get(item, 0) < consumer.get_stock_limit(item)


func _accept(consumer: Building, feeder: Building, item: StringName, entry_move: int) -> void:
	match consumer.type.kind:
		BuildingType.Kind.CONVEYOR, BuildingType.Kind.GATE:
			consumer.segment.push_back(item, entry_move)
		BuildingType.Kind.JUNCTION:
			var side: int = JunctionRules.choose_exit(consumer, item, catalog)
			consumer.next_exit = (consumer.type.output_sides.find(side) + 1) % consumer.type.output_sides.size()
			consumer.item_sides.append(Vector2i(consumer.get_side_of(feeder.cell), side))
			consumer.segment.push_back(item, entry_move)
		BuildingType.Kind.DELIVERY:
			_deliver(consumer, item)
		BuildingType.Kind.SITE:
			consumer.needs[item] -= 1
			item_used.emit(consumer, item)
		BuildingType.Kind.MACHINE, BuildingType.Kind.DOCK:
			consumer.stock_in[item] = consumer.stock_in.get(item, 0) + 1


func _deliver(point: Building, item: StringName) -> void:
	credits += accounts.sell(point, item)
	delivered[item] = delivered.get(item, 0) + 1
	Events.delivery_completed.emit(point.id, item, 1)
	item_delivered.emit(item)
	if point.type.price_share >= 1.0:
		goods_delivered.emit(1)
	else:
		shared[item] = shared.get(item, 0) + 1
		goods_shared.emit(1)


func _work(machine: Building, tick_duration: float) -> void:
	if machine.is_broken() or machine.network_speed <= 0.0:
		return
	if _is_striking(machine):
		_update_state(machine)
		return
	if not machine.working:
		machine.working = _start_recipe(machine)
	if machine.working:
		_advance_recipe(machine, tick_duration)
	_update_state(machine)


func _advance_recipe(machine: Building, tick_duration: float) -> void:
	var recipe_ticks: float = machine.type.recipe_seconds / tick_duration
	var vein_share: float = zone.vein_left_share if is_vein_empty(machine.cell) else 1.0
	machine.progress += get_operator_speed(machine) * tuning * machine.network_speed * vein_share
	if machine.progress < recipe_ticks:
		return
	machine.progress -= recipe_ticks
	for item: StringName in machine.type.outputs:
		machine.stock_out[item] = machine.stock_out.get(item, 0) + machine.type.outputs[item]
		produced[item] = produced.get(item, 0) + machine.type.outputs[item]
		if zone.veins.has(machine.cell):
			_dig(machine.cell, machine.type.outputs[item])
	machine.working = _start_recipe(machine)
	if not machine.working:
		machine.progress = 0.0


func _dig(cell: Vector2i, amount: int) -> void:
	var was_empty: bool = is_vein_empty(cell)
	dug[cell] = mini(dug.get(cell, 0) + amount, zone.vein_amount)
	if is_vein_empty(cell) and not was_empty:
		Events.deposit_depleted.emit(cell)


func _start_recipe(machine: Building) -> bool:
	for item: StringName in machine.type.outputs:
		if machine.stock_out.get(item, 0) >= machine.type.outputs[item] * Building.STOCK_RECIPES:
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
	elif machine.working and not _is_striking(machine):
		state = Building.RUNNING if machine.network_speed >= 1.0 else Building.SLOWED
	_set_state(machine, state)


func _is_striking(machine: Building) -> bool:
	return is_on_strike and machine.operator == Building.HUMAN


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
