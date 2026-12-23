class_name SabotageSystem
extends SimulationSystem
## Saboteurs : quand la méfiance monte, des habitants entrent dans la zone pour couper des câbles,
## puis pour détruire des machines.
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
	"break_mistrust": TYPE_FLOAT,
	"break_share": TYPE_FLOAT,
	"break_seconds": TYPE_FLOAT,
	"breakable": {JsonFile.ANY: TYPE_STRING},
	"light_range": TYPE_FLOAT,
}
const CUT_ACTION: StringName = &"sabotage"
const BREAK_ACTION: StringName = &"destruction"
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
# À partir de cette méfiance, une part des saboteurs vise une machine.
var _break_mistrust: float
var _break_share: float
var _break_seconds: float
var _breakable: Array[StringName] = []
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
	if not errors.is_empty():
		return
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


## Fait entrer un saboteur par le bord de la zone. Il vise une machine si demandé et s'il en reste
## une debout, sinon un câble. Renvoie null s'il n'a rien à saboter.
func send_saboteur(wants_machine: bool = false) -> Saboteur:
	var saboteur: Saboteur = Saboteur.new(_next_id, _choose_entry())
	if not _choose_target(saboteur, wants_machine):
		return null
	_next_id += 1
	saboteurs.append(saboteur)
	var action: StringName = CUT_ACTION if saboteur.building == null else BREAK_ACTION
	Events.human_action_started.emit(action, Vector2i(saboteur.position))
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
		send_saboteur(_mistrust.value >= _break_mistrust and _random.randf() < _break_share)


func _get_interval() -> float:
	var first_threshold: float = _waves.keys().min()
	return remap(_mistrust.value, first_threshold, MistrustSystem.MAXIMUM, _slowest_interval, _fastest_interval)


func _choose_target(saboteur: Saboteur, wants_machine: bool) -> bool:
	saboteur.building = _choose_building() if wants_machine else null
	saboteur.link = _choose_link() if saboteur.building == null else null
	if not _has_target(saboteur):
		return false
	saboteur.path = _find_path(saboteur, _get_free_cell_near(_get_target_point(saboteur)))
	return true


# Machine debout, prise au hasard parmi celles que personne d'autre ne vise.
func _choose_building() -> Building:
	var choices: Array[Building] = []
	for building: Building in _factory.buildings.values():
		if building.type.id in _breakable and not building.is_broken() and not _is_targeted(building):
			choices.append(building)
	return null if choices.is_empty() else choices[_random.randi_range(0, choices.size() - 1)]


# Câble intact, pris au hasard parmi ceux que personne d'autre ne vise.
func _choose_link() -> NetworkLink:
	var choices: Array[NetworkLink] = []
	for link: NetworkLink in _network.links.values():
		if link.state != NetworkLink.CUT and not _is_targeted(link):
			choices.append(link)
	return null if choices.is_empty() else choices[_random.randi_range(0, choices.size() - 1)]


func _is_targeted(target: RefCounted) -> bool:
	return saboteurs.any(func(other: Saboteur) -> bool: return other.link == target or other.building == target)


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
	elif not _has_target(saboteur):
		_change_target(saboteur)
	elif saboteur.state != Saboteur.APPROACHING:
		_sabotage(saboteur, tick_duration)
	elif saboteur.walk(_walk_speed * tick_duration):
		var cuts: bool = saboteur.building == null
		saboteur.work_left = _cut_seconds if cuts else _break_seconds
		_set_state(saboteur, Saboteur.CUTTING if cuts else Saboteur.BREAKING)


func _sabotage(saboteur: Saboteur, tick_duration: float) -> void:
	saboteur.work_left -= tick_duration
	if saboteur.work_left > 0.0:
		return
	if saboteur.building != null:
		_factory.break_building(saboteur.building.id)
	else:
		_network.cut_link(saboteur.link.id)
	_flee(saboteur)


# Le joueur a retiré ce qu'il visait, ou quelqu'un l'a déjà saboté.
func _change_target(saboteur: Saboteur) -> void:
	if _choose_target(saboteur, saboteur.building != null):
		_set_state(saboteur, Saboteur.APPROACHING)
	else:
		_flee(saboteur)


func _flee(saboteur: Saboteur) -> void:
	saboteur.link = null
	saboteur.building = null
	saboteur.path = _find_path(saboteur, _get_nearest(_border, saboteur.position))
	_set_state(saboteur, Saboteur.FLEEING)


func _has_target(saboteur: Saboteur) -> bool:
	if saboteur.building != null:
		return _factory.buildings.has(saboteur.building.id) and not saboteur.building.is_broken()
	var link: NetworkLink = saboteur.link
	return link != null and _network.links.has(link.id) and link.state != NetworkLink.CUT


func _set_state(saboteur: Saboteur, state: StringName) -> void:
	if saboteur.state != state:
		saboteur.state = state
		Events.human_state_changed.emit(saboteur.id, state)


# --- Trajets ---

# Machine visée, ou milieu du câble visé.
func _get_target_point(saboteur: Saboteur) -> Vector2:
	if saboteur.building != null:
		return Vector2(saboteur.building.cell)
	return Vector2(saboteur.link.from.cell + saboteur.link.to.cell) / 2.0


func _get_free_cell_near(point: Vector2) -> Vector2i:
	var center: Vector2i = Vector2i(point.round())
	var free: Array[Vector2i] = []
	for y: int in range(-1, 2):
		for x: int in range(-1, 2):
			var cell: Vector2i = center + Vector2i(x, y)
			if _factory.zone.contains(cell) and _factory.get_building_at(cell) == null:
				free.append(cell)
	return center if free.is_empty() else _get_nearest(free, point)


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
	_break_mistrust = values["break_mistrust"]
	_break_share = values["break_share"]
	_break_seconds = values["break_seconds"]
	if _break_share < 0.0 or _break_share > 1.0:
		errors.append("sabotage.json > break_share doit être entre 0 et 1")
	for key: String in values:
		if values[key] is float and values[key] < 0.0:
			errors.append("sabotage.json > %s ne peut pas être négatif" % key)
	for type_id: String in values["breakable"]:
		var type: BuildingType = _factory.catalog.types.get(StringName(type_id))
		if type == null or type.id == NetworkSystem.CORE or not type.kind in [BuildingType.Kind.MACHINE, BuildingType.Kind.NETWORK]:
			errors.append("sabotage.json > breakable : « %s » ne peut pas être détruit" % type_id)
		_breakable.append(StringName(type_id))
