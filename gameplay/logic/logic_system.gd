class_name LogicSystem
extends SimulationSystem
## Logique de réseau : des compteurs et des minuteries envoient un signal aux portes.
##
## Volontairement limitée : une porte n'écoute qu'une source, et rien ne se programme.
## Une source coupée du noyau garde son dernier signal.

const DEFAULT_PATH: String = "res://data/logic.json"
const SOURCE_SCHEMA: Dictionary = {"settings": {JsonFile.ANY: TYPE_FLOAT}, "default": TYPE_FLOAT}
const SCHEMA: Dictionary = {
	"wire_range": TYPE_FLOAT,
	"sources": {"counter": SOURCE_SCHEMA, "timer": SOURCE_SCHEMA},
}
const NO_SOURCE: int = 0

## Résultats de check_wire().
const VALID: StringName = &"valid"
const NOT_A_PAIR: StringName = &"not_a_pair"
const TOO_FAR: StringName = &"too_far"

## Identifiant du bâtiment -> source.
var sources: Dictionary[int, LogicSource] = {}
## Identifiant de la porte -> identifiant de la source qu'elle écoute.
var wires: Dictionary[int, int] = {}
var wire_range: float
var errors: Array[String] = []

var _factory: FactorySystem
var _network: NetworkSystem
var _gates: Dictionary[int, Building] = {}
var _settings: Dictionary[StringName, Array] = {}
var _defaults: Dictionary[StringName, int] = {}


func _init(factory: FactorySystem, network: NetworkSystem, path: String = DEFAULT_PATH) -> void:
	_factory = factory
	_network = network
	var values: Dictionary = JsonFile.load_dictionary(path, SCHEMA, errors)
	if errors.is_empty():
		_read(values)
	if not errors.is_empty():
		return
	factory.building_added.connect(_on_building_added)
	factory.building_dropped.connect(_on_building_dropped)
	for building: Building in factory.buildings.values():
		_on_building_added(building)


func step(_tick: int, tick_duration: float) -> void:
	for source: LogicSource in sources.values():
		if _network.is_online(source.building):
			_update_source(source, tick_duration)
	for gate: Building in _gates.values():
		_factory.set_gate_signal(gate, _get_signal(gate))


# --- Lecture ---

func is_logic(building: Building) -> bool:
	return building.is_gate() or sources.has(building.id)


## Source écoutée par une porte, ou null.
func get_source(gate: Building) -> LogicSource:
	return sources.get(wires.get(gate.id, NO_SOURCE))


## Items vus par un compteur en ce moment.
func get_count(source: LogicSource) -> int:
	var watched: Building = _factory.get_building_at(source.get_watched_cell())
	return 0 if watched == null else _factory.count_items(watched)


## Dit si l'on peut relier ces deux bâtiments, dans un ordre quelconque.
func check_wire(first: Building, second: Building) -> StringName:
	var pair: Array[Building] = _get_pair(first, second)
	if pair.is_empty():
		return NOT_A_PAIR
	return VALID if _is_in_range(pair[0].cell, pair[1].cell) else TOO_FAR


# --- Réglage ---

## Relie une source et une porte. Les relier à nouveau retire le fil.
func toggle_wire(first: Building, second: Building) -> void:
	if check_wire(first, second) != VALID:
		return
	var pair: Array[Building] = _get_pair(first, second)
	var is_wired: bool = wires.get(pair[1].id, NO_SOURCE) == pair[0].id
	_set_wire(pair[1], NO_SOURCE if is_wired else pair[0].id)


## Passe un compteur ou une minuterie au réglage suivant.
func cycle_setting(building: Building) -> void:
	var source: LogicSource = sources.get(building.id)
	if source == null:
		return
	source.setting_index = (source.setting_index + 1) % source.settings.size()
	source.elapsed = 0.0
	Events.logic_setting_changed.emit(building.id, source.get_setting())


# --- Signaux ---

func _update_source(source: LogicSource, tick_duration: float) -> void:
	if source.is_counter():
		_set_active(source, get_count(source) >= source.get_setting())
		return
	source.elapsed += tick_duration
	if source.elapsed >= source.get_setting() or is_equal_approx(source.elapsed, source.get_setting()):
		source.elapsed = 0.0
		_set_active(source, not source.active)


func _set_active(source: LogicSource, active: bool) -> void:
	if source.active != active:
		source.active = active
		Events.logic_signal_changed.emit(source.building.id, active)


func _get_signal(gate: Building) -> bool:
	var source: LogicSource = get_source(gate)
	return source != null and source.active


# --- Fils ---

# Un nouveau bloc se relie tout seul : une porte à la source la plus proche, une source aux portes libres.
func _on_building_added(building: Building) -> void:
	if building.is_gate():
		_gates[building.id] = building
		var nearest: LogicSource = _find_nearest_source(building.cell)
		if nearest != null:
			_set_wire(building, nearest.building.id)
	elif _settings.has(building.type.id):
		_add_source(building)
		for gate: Building in _gates.values():
			if not wires.has(gate.id) and _is_in_range(gate.cell, building.cell):
				_set_wire(gate, building.id)


func _add_source(building: Building) -> void:
	var source: LogicSource = LogicSource.new()
	source.building = building
	source.settings.assign(_settings[building.type.id])
	source.setting_index = _defaults[building.type.id]
	sources[building.id] = source


func _on_building_dropped(building: Building) -> void:
	_gates.erase(building.id)
	wires.erase(building.id)
	if not sources.erase(building.id):
		return
	for gate_id: int in wires.keys():
		if wires[gate_id] == building.id:
			_set_wire(_gates[gate_id], NO_SOURCE)


func _set_wire(gate: Building, source_id: int) -> void:
	if source_id == NO_SOURCE:
		wires.erase(gate.id)
	else:
		wires[gate.id] = source_id
	Events.logic_wire_changed.emit(gate.id, source_id)


func _find_nearest_source(cell: Vector2i) -> LogicSource:
	var best: LogicSource = null
	for source: LogicSource in sources.values():
		if not _is_in_range(source.building.cell, cell):
			continue
		if best == null or source.building.cell.distance_squared_to(cell) < best.building.cell.distance_squared_to(cell):
			best = source
	return best


func _is_in_range(from: Vector2i, to: Vector2i) -> bool:
	return Vector2(from).distance_to(Vector2(to)) <= wire_range


# [source, porte], ou une liste vide si ce n'est pas une paire valable.
func _get_pair(first: Building, second: Building) -> Array[Building]:
	if sources.has(first.id) and second.is_gate():
		return [first, second]
	if sources.has(second.id) and first.is_gate():
		return [second, first]
	return []


func _read(values: Dictionary) -> void:
	wire_range = values["wire_range"]
	for type_id: String in values["sources"]:
		var settings: Array = values["sources"][type_id]["settings"]
		var default: int = int(values["sources"][type_id]["default"])
		if default < 0 or default >= settings.size() or settings.min() <= 0:
			errors.append("logic.json > sources > %s : réglages positifs et « default » dans la liste" % type_id)
			continue
		_settings[StringName(type_id)] = settings
		_defaults[StringName(type_id)] = default
