class_name TransportSystem
extends SimulationSystem
## Lignes de camions : ils chargent à un quai, suivent la route la plus courte, déchargent à l'autre et reviennent.
##
## Une ligne est une boucle : deux camions n'y sont jamais plus proches que `gap`. Un seul tient donc au quai, et les
## autres attendent derrière. Deux lignes qui partagent une route ne se gênent pas encore.

const DEFAULT_PATH: String = "res://data/transport.json"
const DOCK: StringName = &"dock"
const NO_CELL: Vector2i = Vector2i(-1, -1)
## Distance à laquelle un camion s'arrête devant un barrage, en cellules.
const BLOCK_GAP: float = 1.6
const SCHEMA: Dictionary = {
	"truck": {"cost": TYPE_FLOAT, "capacity": TYPE_FLOAT, "cells_per_second": TYPE_FLOAT, "gap": TYPE_FLOAT, "self_driving_cost": TYPE_FLOAT},
	"dock_seconds": TYPE_FLOAT,
	"patience_seconds": TYPE_FLOAT,
	"max_trucks_per_line": TYPE_FLOAT,
	"shortest_road": TYPE_FLOAT,
}
const SAVE_SCHEMA: Dictionary = {
	"next_line": TYPE_FLOAT,
	"next_truck": TYPE_FLOAT,
	"lines": {JsonFile.ANY: {
		"id": TYPE_FLOAT, "from": TYPE_FLOAT, "to": TYPE_FLOAT,
		"trucks": {JsonFile.ANY: {
			"id": TYPE_FLOAT, "state": TYPE_STRING, "position": TYPE_FLOAT, "docked_seconds": TYPE_FLOAT,
			"cargo": {JsonFile.ANY: TYPE_FLOAT},
		}},
	}},
}
## Contenu d'une sauvegarde faite avant l'arrivée des camions.
const EMPTY_SAVE: Dictionary = {"next_line": 1.0, "next_truck": 1.0, "lines": []}

## Réponses de `check_line`.
const VALID: StringName = &"valid"
const NOT_A_DOCK: StringName = &"not_a_dock"
const DOCK_BUSY: StringName = &"dock_busy"
const NO_ROUTE: StringName = &"no_route"
const TOO_CLOSE: StringName = &"too_close"
const TOO_EXPENSIVE: StringName = &"too_expensive"

var lines: Array[TransportLine] = []
## Objets déchargés depuis le début.
var hauled: int = 0
## Camions sabotés depuis le début.
var breakdowns: int = 0
## Cellule de route fermée par un barrage, ou NO_CELL.
var blocked_cell: Vector2i = NO_CELL
var truck_cost: int
## Prix pour confier un camion à l'IA.
var self_driving_cost: int
var truck_capacity: int
var max_trucks: int
var errors: Array[String] = []

var _factory: FactorySystem
var _speed: float
var _gap: float
## Durée d'un chargement ou d'un déchargement.
var dock_seconds: float
var _patience: float
var _shortest_road: int
var _next_line: int = 1
var _next_truck: int = 1


func _init(factory: FactorySystem) -> void:
	_factory = factory
	var values: Dictionary = JsonFile.load_dictionary(DEFAULT_PATH, SCHEMA, errors)
	if not errors.is_empty():
		return
	truck_cost = int(values["truck"]["cost"])
	self_driving_cost = int(values["truck"]["self_driving_cost"])
	truck_capacity = int(values["truck"]["capacity"])
	_speed = values["truck"]["cells_per_second"]
	_gap = values["truck"]["gap"]
	dock_seconds = values["dock_seconds"]
	_patience = values["patience_seconds"]
	max_trucks = int(values["max_trucks_per_line"])
	_shortest_road = int(values["shortest_road"])
	if _speed <= 0.0 or truck_capacity < 1 or max_trucks * _gap > 2.0 * _shortest_road:
		errors.append("transport.json : camions trop nombreux pour la plus courte des routes, ou immobiles")
	_factory.building_dropped.connect(_on_building_dropped)


func step(_tick: int, tick_duration: float) -> void:
	for line: TransportLine in lines:
		for truck: Truck in line.trucks:
			truck.last_position = truck.position
			_advance(line, truck, tick_duration)
			var is_still: bool = truck.is_on_road() and truck.position == truck.last_position
			truck.still_seconds = truck.still_seconds + tick_duration if is_still else 0.0


# --- Lignes ---

func get_line_of(dock: Building) -> TransportLine:
	for line: TransportLine in lines:
		if line.from == dock or line.to == dock:
			return line
	return null


## Dit si une ligne peut relier ces deux quais : VALID, ou la raison du refus.
func check_line(from: Building, to: Building) -> StringName:
	if from == null or to == null or from == to or not from.is_dock() or not to.is_dock():
		return NOT_A_DOCK
	if get_line_of(from) != null or get_line_of(to) != null:
		return DOCK_BUSY
	var road: Array[Vector2i] = find_road(from, to)
	if road.is_empty():
		return NO_ROUTE
	if road.size() <= _shortest_road:
		return TOO_CLOSE
	return VALID if _factory.credits >= truck_cost else TOO_EXPENSIVE


## Ouvre une ligne avec son premier camion, ou renvoie null.
func add_line(from: Building, to: Building) -> TransportLine:
	if check_line(from, to) != VALID:
		return null
	var line: TransportLine = _make_line(_next_line, from, to)
	add_truck(line)
	Events.transport_line_changed.emit(line.id)
	return line


## Ajoute un camion à une ligne. Il entre sur la route dès que le quai de départ est libre.
func add_truck(line: TransportLine) -> Truck:
	if line.trucks.size() >= max_trucks or not _factory.spend(truck_cost):
		return null
	var truck: Truck = Truck.new()
	truck.id = _next_truck
	_next_truck += 1
	line.trucks.append(truck)
	_count_drivers()
	Events.transport_line_changed.emit(line.id)
	return truck


## Confie à l'IA un camion conduit par un humain. Renvoie false s'il n'y en a plus, ou sans argent.
func replace_driver(line: TransportLine) -> bool:
	var truck: Truck = _find_truck(line, false)
	if truck == null or not _factory.spend(self_driving_cost):
		return false
	truck.is_self_driven = true
	_count_drivers()
	_factory.worker_replaced.emit()
	Events.transport_line_changed.emit(line.id)
	return true


## Rend le volant d'un camion à un humain, sans frais. Renvoie false si l'IA n'en conduit aucun.
func rehire_driver(line: TransportLine) -> bool:
	var truck: Truck = _find_truck(line, true)
	if truck == null:
		return false
	truck.is_self_driven = false
	_count_drivers()
	_factory.worker_rehired.emit()
	Events.transport_line_changed.emit(line.id)
	return true


## Met un camion en panne (sabotage). Il garde son chargement et sa place sur la route.
func break_truck(truck: Truck) -> void:
	var line: TransportLine = get_line_of_truck(truck)
	if line == null or truck.is_broken:
		return
	truck.is_broken = true
	breakdowns += 1
	Events.truck_broken_changed.emit(line.id, truck.id, true)


## Répare un camion. Renvoie false s'il n'est pas en panne ou si les crédits manquent.
func repair_truck(truck: Truck) -> bool:
	var line: TransportLine = get_line_of_truck(truck)
	if line == null or not truck.is_broken or not _factory.spend(get_repair_cost()):
		return false
	truck.is_broken = false
	truck.still_seconds = 0.0
	Events.truck_broken_changed.emit(line.id, truck.id, false)
	return true


func get_repair_cost() -> int:
	return ceili(truck_cost * _factory.catalog.repair_share)


func get_line_of_truck(truck: Truck) -> TransportLine:
	for line: TransportLine in lines:
		if truck in line.trucks:
			return line
	return null


func get_truck(id: int) -> Truck:
	for line: TransportLine in lines:
		for truck: Truck in line.trucks:
			if truck.id == id:
				return truck
	return null


## Crédits rendus si la ligne ferme : une panne se paie, comme pour une épave démontée.
func get_refund(line: TransportLine) -> int:
	return line.trucks.size() * truck_cost - line.count_broken() * get_repair_cost()


## Ferme une ligne. Les camions sont remboursés, comme un bâtiment démonté ; leur chargement est perdu.
func remove_line(line: TransportLine) -> void:
	lines.erase(line)
	_factory.credits += get_refund(line)
	_count_drivers()
	Events.transport_line_changed.emit(line.id)


## Route la plus courte entre deux quais, ou une liste vide.
func find_road(from: Building, to: Building) -> Array[Vector2i]:
	var start: Vector2i = from.cell + from.get_direction()
	var goal: Vector2i = to.cell + to.get_direction()
	if not _factory.zone.roads.has(start) or not _factory.zone.roads.has(goal):
		return []
	# Parcours depuis l'arrivée : le chemin se lit ensuite dans le bon sens.
	var next_cells: Dictionary[Vector2i, Vector2i] = {goal: goal}
	var pending: Array[Vector2i] = [goal]
	var index: int = 0
	while index < pending.size() and not next_cells.has(start):
		var cell: Vector2i = pending[index]
		index += 1
		for direction: Vector2i in Building.DIRECTIONS:
			var other: Vector2i = cell + direction
			if _factory.zone.roads.has(other) and not next_cells.has(other):
				next_cells[other] = cell
				pending.append(other)
	var road: Array[Vector2i] = []
	if next_cells.has(start):
		road.append(start)
		while road.back() != goal:
			road.append(next_cells[road.back()])
	return road


## Objets par minute que la ligne porte au mieux, avec ses camions actuels.
func get_line_capacity(line: TransportLine) -> float:
	var lap: float = 2.0 * line.get_length() / _speed + 2.0 * dock_seconds
	# Le quai ne sert qu'un camion à la fois.
	var trips: float = minf(line.trucks.size() / lap, 1.0 / (dock_seconds + _gap / _speed))
	return trips * truck_capacity * 60.0


## Vrai si un barrage ferme la route de cette ligne.
func is_line_blocked(line: TransportLine) -> bool:
	return blocked_cell != NO_CELL and line.road.has(blocked_cell)


func count_trucks() -> int:
	var count: int = 0
	for line: TransportLine in lines:
		count += line.trucks.size()
	return count


func _make_line(id: int, from: Building, to: Building) -> TransportLine:
	var line: TransportLine = TransportLine.new()
	line.id = id
	line.from = from
	line.to = to
	line.road = find_road(from, to)
	lines.append(line)
	_next_line = maxi(_next_line, id + 1)
	return line


# Un camion à quai d'abord : pendant une grève, c'est lui qui bloque les autres.
func _find_truck(line: TransportLine, is_self_driven: bool) -> Truck:
	var found: Array[Truck] = line.trucks.filter(func(truck: Truck) -> bool: return truck.is_self_driven == is_self_driven)
	for truck: Truck in found:
		if truck.is_docked():
			return truck
	return null if found.is_empty() else found[0]


func _count_drivers() -> void:
	_factory.robot_drivers = 0
	for line: TransportLine in lines:
		_factory.robot_drivers += line.count_self_driven()
	_factory.drivers = count_trucks() - _factory.robot_drivers


# Les conducteurs sont des ouvriers : en grève, ils finissent leur trajet puis restent à quai.
func _is_striking(truck: Truck) -> bool:
	return _factory.is_on_strike and not truck.is_self_driven


func _on_building_dropped(building: Building) -> void:
	var line: TransportLine = get_line_of(building)
	if line != null:
		remove_line(line)


# --- Camions ---

func _advance(line: TransportLine, truck: Truck, tick_duration: float) -> void:
	match truck.state:
		Truck.WAITING:
			if _is_entry_free(line, truck):
				truck.docked_seconds = 0.0
				_set_state(line, truck, Truck.LOADING)
		Truck.LOADING:
			_load(line, truck, tick_duration)
		Truck.LOADED:
			_drive(line, truck, line.get_length(), Truck.UNLOADING, tick_duration)
		Truck.UNLOADING:
			_unload(line, truck, tick_duration)
		Truck.RETURNING:
			_drive(line, truck, 2.0 * line.get_length(), Truck.LOADING, tick_duration)


func _drive(line: TransportLine, truck: Truck, stop: float, at_stop: StringName, tick_duration: float) -> void:
	if truck.is_broken:
		return
	var room: float = minf(_get_distance_ahead(line, truck) - _gap, _get_distance_to_block(line, truck) - BLOCK_GAP)
	truck.position += clampf(room, 0.0, _speed * tick_duration)
	if truck.position < stop:
		return
	truck.position = fmod(stop, 2.0 * line.get_length())
	if truck.position == 0.0:
		# Même endroit, un tour plus tôt : sans cela, le rendu ferait tout le tour à l'envers.
		truck.last_position -= 2.0 * line.get_length()
	truck.docked_seconds = 0.0
	_set_state(line, truck, at_stop)


# Un camion part plein, ou à moitié vide si rien n'arrive depuis un moment.
func _load(line: TransportLine, truck: Truck, tick_duration: float) -> void:
	if _is_striking(truck) or line.from.network_speed <= 0.0 or line.from.is_broken():
		return
	truck.docked_seconds += tick_duration
	var room: int = truck_capacity - truck.count_cargo()
	for item: StringName in line.from.stock_in:
		var moved: int = mini(line.from.stock_in[item], room)
		if moved > 0:
			line.from.stock_in[item] -= moved
			truck.cargo[item] = truck.cargo.get(item, 0) + moved
			room -= moved
	var is_ready: bool = room == 0 or (room < truck_capacity and truck.docked_seconds >= _patience)
	if is_ready and truck.docked_seconds >= dock_seconds:
		_set_state(line, truck, Truck.LOADED)


func _unload(line: TransportLine, truck: Truck, tick_duration: float) -> void:
	if _is_striking(truck) or line.to.network_speed <= 0.0 or line.to.is_broken():
		return
	truck.docked_seconds += tick_duration
	if truck.docked_seconds < dock_seconds:
		return
	var room: int = line.to.type.capacity - _factory.count_items(line.to)
	for item: StringName in truck.cargo:
		var moved: int = mini(truck.cargo[item], room)
		truck.cargo[item] -= moved
		line.to.stock_out[item] = line.to.stock_out.get(item, 0) + moved
		room -= moved
		hauled += moved
	if truck.count_cargo() == 0:
		truck.cargo.clear()
		_set_state(line, truck, Truck.RETURNING)


# Distance jusqu'au camion de devant, en suivant la boucle.
func _get_distance_ahead(line: TransportLine, truck: Truck) -> float:
	var lap: float = 2.0 * line.get_length()
	var nearest: float = lap
	for other: Truck in line.trucks:
		if other != truck and other.state != Truck.WAITING:
			nearest = minf(nearest, fposmod(other.position - truck.position, lap))
	return nearest


# Distance jusqu'au barrage de devant. La route est la même au retour : il s'y rencontre deux fois par tour.
func _get_distance_to_block(line: TransportLine, truck: Truck) -> float:
	var lap: float = 2.0 * line.get_length()
	var index: int = -1 if blocked_cell == NO_CELL else line.road.find(blocked_cell)
	if index < 0:
		return INF
	return minf(fposmod(index - truck.position, lap), fposmod(lap - index - truck.position, lap))


func _is_entry_free(line: TransportLine, truck: Truck) -> bool:
	var lap: float = 2.0 * line.get_length()
	for other: Truck in line.trucks:
		if other != truck and other.state != Truck.WAITING:
			var ahead: float = fposmod(other.position, lap)
			if minf(ahead, lap - ahead) < _gap:
				return false
	return true


func _set_state(line: TransportLine, truck: Truck, state: StringName) -> void:
	truck.state = state
	Events.truck_state_changed.emit(line.id, truck.id, state)


# --- Sauvegarde ---

func save_state() -> Dictionary:
	var saved: Array[Dictionary] = []
	for line: TransportLine in lines:
		saved.append({"id": line.id, "from": line.from.id, "to": line.to.id,
				"trucks": line.trucks.map(func(truck: Truck) -> Dictionary: return truck.save_state())})
	return {"next_line": _next_line, "next_truck": _next_truck, "lines": saved, "hauled": hauled, "breakdowns": breakdowns}


func load_state(values: Dictionary, load_errors: Array[String]) -> void:
	for entry: Dictionary in values["lines"]:
		var from: Building = _factory.buildings.get(int(entry["from"]))
		var to: Building = _factory.buildings.get(int(entry["to"]))
		if not check_line(from, to) in [VALID, TOO_EXPENSIVE] or entry["trucks"].size() > max_trucks:
			load_errors.append("ligne de camions impossible : %d" % int(entry["id"]))
			return
		var line: TransportLine = _make_line(int(entry["id"]), from, to)
		for truck_entry: Dictionary in entry["trucks"]:
			var truck: Truck = _load_truck(line, truck_entry)
			if truck == null:
				load_errors.append("camion impossible : %d" % int(truck_entry["id"]))
				return
			line.trucks.append(truck)
	# Absent des parties enregistrées avant ce compteur.
	hauled = maxi(int(values.get("hauled", 0)), 0)
	breakdowns = maxi(int(values.get("breakdowns", 0)), 0)
	_next_line = maxi(int(values["next_line"]), _next_line)
	_next_truck = maxi(int(values["next_truck"]), _next_truck)
	_count_drivers()


func _load_truck(line: TransportLine, values: Dictionary) -> Truck:
	var truck: Truck = Truck.new()
	truck.id = int(values["id"])
	truck.state = StringName(values["state"])
	truck.position = clampf(values["position"], 0.0, 2.0 * line.get_length())
	truck.last_position = truck.position
	truck.docked_seconds = maxf(values["docked_seconds"], 0.0)
	# Absent des parties d'avant : un humain conduit.
	truck.is_self_driven = values.get("is_self_driven", false) == true
	truck.is_broken = values.get("is_broken", false) == true and truck.is_on_road()
	truck.still_seconds = maxf(float(values.get("still_seconds", 0.0)), 0.0)
	for item: String in values["cargo"]:
		if not _factory.catalog.prices.has(StringName(item)):
			return null
		truck.cargo[StringName(item)] = maxi(int(values["cargo"][item]), 0)
	_next_truck = maxi(_next_truck, truck.id + 1)
	return truck if truck.state in Truck.STATES and truck.count_cargo() <= truck_capacity else null
