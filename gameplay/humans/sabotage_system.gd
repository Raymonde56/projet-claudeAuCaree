class_name SabotageSystem
extends SimulationSystem
## Saboteurs : quand la méfiance monte, des habitants entrent dans la zone pour couper des câbles.
##
## Un projecteur relié au noyau fait fuir ceux qu'il éclaire, mais ils racontent ce qu'ils ont vu.

signal saboteur_spotted

const DEFAULT_PATH: String = "res://data/sabotage.json"
const SCHEMA: Dictionary = {
	"waves": {JsonFile.ANY: {"mistrust": TYPE_FLOAT, "saboteurs": TYPE_FLOAT}},
	"slowest_interval_seconds": TYPE_FLOAT,
	"fastest_interval_seconds": TYPE_FLOAT,
	"walk_cells_per_second": TYPE_FLOAT,
	"flee_cells_per_second": TYPE_FLOAT,
	"cut_seconds": TYPE_FLOAT,
	"light_range": TYPE_FLOAT,
}
const ACTION: StringName = &"sabotage"
const FLOODLIGHT: StringName = &"floodlight"
## Un saboteur contourne les bâtiments, et ne les enjambe que s'il est cerné.
const BUILDING_WEIGHT: float = 30.0
const CONVEYOR_WEIGHT: float = 2.0
## Essais pour entrer par une cellule libre et sombre.
const ENTRY_TRIES: int = 12

var saboteurs: Array[Saboteur] = []
var light_range: float
var errors: Array[String] = []

var _factory: FactorySystem
var _network: NetworkSystem
var _mistrust: MistrustSystem
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _grid: AStarGrid2D = AStarGrid2D.new()
var _grid_changed: bool = false
var _border: Array[Vector2i] = []
var _floodlights: Array[Building] = []
# Méfiance -> nombre de saboteurs.
var _waves: Dictionary[float, int] = {}
var _slowest_interval: float
var _fastest_interval: float
var _walk_speed: float
var _flee_speed: float
var _cut_seconds: float
# Avancement vers la prochaine arrivée, de 0 à 1.
var _progress: float = 0.0
var _next_id: int = 1


func _init(factory: FactorySystem, network: NetworkSystem, mistrust: MistrustSystem,
		random_seed: int, path: String = DEFAULT_PATH) -> void:
	_factory = factory
	_network = network
	_mistrust = mistrust
	_random.seed = random_seed
	var values: Dictionary = JsonFile.load_dictionary(path, SCHEMA, errors)
	if not errors.is_empty():
		return
	_read(values)
	_build_grid()
	factory.building_added.connect(_on_building_added)
	factory.building_dropped.connect(_on_building_dropped)
	for building: Building in factory.buildings.values():
		_on_building_added(building)


func step(_tick: int, tick_duration: float) -> void:
	_plan_wave(tick_duration)
	if _grid_changed:
		_grid_changed = false
		_update_paths()
	for saboteur: Saboteur in saboteurs.duplicate():
		saboteur.remember_position()
		_act(saboteur, tick_duration)


## Fait entrer un saboteur par le bord de la zone. Renvoie null s'il n'a aucun câble à couper.
func send_saboteur() -> Saboteur:
	var target: NetworkLink = _choose_target()
	if target == null:
		return null
	var saboteur: Saboteur = Saboteur.new(_next_id, _choose_entry())
	_next_id += 1
	saboteur.target = target
	saboteur.path = _find_path(saboteur, _get_cut_cell(target))
	saboteurs.append(saboteur)
	Events.human_action_started.emit(ACTION, Vector2i(saboteur.position))
	Events.human_state_changed.emit(saboteur.id, saboteur.state)
	return saboteur


## Un projecteur n'éclaire que s'il est relié au noyau.
func is_lit(point: Vector2) -> bool:
	for floodlight: Building in _floodlights:
		if _network.is_online(floodlight) and point.distance_to(floodlight.cell) <= light_range:
			return true
	return false


## Nombre de saboteurs envoyés à la fois avec la méfiance actuelle.
func get_wave_size() -> int:
	var size: int = 0
	for threshold: float in _waves:
		if _mistrust.value >= threshold:
			size = maxi(size, _waves[threshold])
	return size


# --- Arrivées ---

func _plan_wave(tick_duration: float) -> void:
	var size: int = get_wave_size()
	if size == 0:
		return
	_progress += tick_duration / _get_interval()
	if _progress < 1.0:
		return
	_progress = 0.0
	for i: int in size:
		send_saboteur()


func _get_interval() -> float:
	var first_threshold: float = _waves.keys().min()
	return remap(_mistrust.value, first_threshold, MistrustSystem.MAXIMUM, _slowest_interval, _fastest_interval)


# Câble intact, pris au hasard parmi ceux que personne d'autre ne vise.
func _choose_target() -> NetworkLink:
	var choices: Array[NetworkLink] = []
	for link: NetworkLink in _network.links.values():
		if link.state != NetworkLink.CUT and not _is_targeted(link):
			choices.append(link)
	return null if choices.is_empty() else choices[_random.randi_range(0, choices.size() - 1)]


func _is_targeted(link: NetworkLink) -> bool:
	return saboteurs.any(func(other: Saboteur) -> bool: return other.target == link)


func _choose_entry() -> Vector2i:
	var cell: Vector2i = _border[0]
	for i: int in ENTRY_TRIES:
		cell = _border[_random.randi_range(0, _border.size() - 1)]
		if _factory.get_building_at(cell) == null and not is_lit(cell):
			break
	return cell


# --- Comportement ---

func _act(saboteur: Saboteur, tick_duration: float) -> void:
	if saboteur.state == Saboteur.FLEEING:
		if saboteur.walk(_flee_speed * tick_duration):
			saboteurs.erase(saboteur)
			_set_state(saboteur, Saboteur.GONE)
		return
	if is_lit(saboteur.position):
		_flee(saboteur)
		saboteur_spotted.emit()
	elif not _is_cuttable(saboteur.target):
		_change_target(saboteur)
	elif saboteur.state == Saboteur.CUTTING:
		_cut(saboteur, tick_duration)
	elif saboteur.walk(_walk_speed * tick_duration):
		saboteur.cut_left = _cut_seconds
		_set_state(saboteur, Saboteur.CUTTING)


func _cut(saboteur: Saboteur, tick_duration: float) -> void:
	saboteur.cut_left -= tick_duration
	if saboteur.cut_left <= 0.0:
		_network.cut_link(saboteur.target.id)
		_flee(saboteur)


# Le joueur a retiré le câble visé, ou il est déjà coupé.
func _change_target(saboteur: Saboteur) -> void:
	saboteur.target = _choose_target()
	if saboteur.target == null:
		_flee(saboteur)
		return
	saboteur.path = _find_path(saboteur, _get_cut_cell(saboteur.target))
	_set_state(saboteur, Saboteur.APPROACHING)


func _flee(saboteur: Saboteur) -> void:
	saboteur.target = null
	saboteur.path = _find_path(saboteur, _get_nearest(_border, saboteur.position))
	_set_state(saboteur, Saboteur.FLEEING)


func _is_cuttable(link: NetworkLink) -> bool:
	return _network.links.has(link.id) and link.state != NetworkLink.CUT


func _set_state(saboteur: Saboteur, state: StringName) -> void:
	if saboteur.state != state:
		saboteur.state = state
		Events.human_state_changed.emit(saboteur.id, state)


# --- Trajets ---

# Cellule libre la plus proche du milieu du câble.
func _get_cut_cell(link: NetworkLink) -> Vector2i:
	var middle: Vector2 = Vector2(link.from.cell + link.to.cell) / 2.0
	var center: Vector2i = Vector2i(middle.round())
	var free: Array[Vector2i] = []
	for y: int in range(-1, 2):
		for x: int in range(-1, 2):
			var cell: Vector2i = center + Vector2i(x, y)
			if _factory.zone.contains(cell) and _factory.get_building_at(cell) == null:
				free.append(cell)
	return center if free.is_empty() else _get_nearest(free, middle)


func _get_nearest(cells: Array[Vector2i], point: Vector2) -> Vector2i:
	var best: Vector2i = cells[0]
	for cell: Vector2i in cells:
		if point.distance_squared_to(cell) < point.distance_squared_to(best):
			best = cell
	return best


func _find_path(saboteur: Saboteur, destination: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = _grid.get_id_path(Vector2i(saboteur.position.round()), destination)
	# La première cellule est celle où il se trouve : y revenir le ferait reculer.
	if path.size() > 1:
		path.pop_front()
	return path


func _update_paths() -> void:
	for saboteur: Saboteur in saboteurs:
		if not saboteur.path.is_empty():
			saboteur.path = _find_path(saboteur, saboteur.path.back())


func _build_grid() -> void:
	var size: Vector2i = _factory.zone.size
	_grid.region = Rect2i(Vector2i.ZERO, size)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ALWAYS
	_grid.update()
	for y: int in size.y:
		for x: int in size.x:
			if x == 0 or y == 0 or x == size.x - 1 or y == size.y - 1:
				_border.append(Vector2i(x, y))


func _on_building_added(building: Building) -> void:
	_grid.set_point_weight_scale(building.cell, CONVEYOR_WEIGHT if building.is_conveyor() else BUILDING_WEIGHT)
	_grid_changed = true
	if building.type.id == FLOODLIGHT:
		_floodlights.append(building)


func _on_building_dropped(building: Building) -> void:
	_grid.set_point_weight_scale(building.cell, 1.0)
	_grid_changed = true
	_floodlights.erase(building)


func _read(values: Dictionary) -> void:
	for wave: Dictionary in values["waves"]:
		_waves[wave["mistrust"]] = int(wave["saboteurs"])
	_slowest_interval = values["slowest_interval_seconds"]
	_fastest_interval = values["fastest_interval_seconds"]
	_walk_speed = values["walk_cells_per_second"]
	_flee_speed = values["flee_cells_per_second"]
	_cut_seconds = values["cut_seconds"]
	light_range = values["light_range"]
