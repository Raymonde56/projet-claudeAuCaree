class_name InfiltrationSystem
extends SimulationSystem
## Infiltration : quand la méfiance est haute, un technicien marche jusqu'au noyau pour le désactiver.
##
## Il a une autorisation : la lumière ne le fait pas fuir, mais il travaille moins vite sous un
## projecteur. Le joueur peut l'éconduire, ce que les habitants prennent mal.

signal technician_dismissed

const DEFAULT_PATH: String = "res://data/infiltration.json"
const SCHEMA: Dictionary = {
	"mistrust": TYPE_FLOAT,
	"slowest_interval_seconds": TYPE_FLOAT,
	"fastest_interval_seconds": TYPE_FLOAT,
	"walk_cells_per_second": TYPE_FLOAT,
	"work_seconds": TYPE_FLOAT,
	"lit_work_speed": TYPE_FLOAT,
	"core_down_seconds": TYPE_FLOAT,
}
const SAVE_SCHEMA: Dictionary = {
	"progress": TYPE_FLOAT,
	"random": TYPE_STRING,
	"core_down_left": TYPE_FLOAT,
	"technicians": {JsonFile.ANY: {"visitor": Visitor.SAVE_SCHEMA, "work_left": TYPE_FLOAT}},
}
const ACTION: StringName = &"infiltration"

## Technicien présent dans la zone (null : aucun). Il n'en vient qu'un à la fois.
var technician: Technician
## Secondes avant que le noyau redémarre (0 : il fonctionne).
var core_down_left: float = 0.0
var errors: Array[String] = []

var _network: NetworkSystem
var _mistrust: MistrustSystem
var _sabotage: SabotageSystem
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _paths_revision: int = 0
var _threshold: float
var _slowest_interval: float
var _fastest_interval: float
var _walk_speed: float
var _work_seconds: float
var _lit_work_speed: float
var _core_down_seconds: float
# Avancement vers la prochaine arrivée, de 0 à 1.
var _progress: float = 0.0


func _init(network: NetworkSystem, mistrust: MistrustSystem, sabotage: SabotageSystem,
		random_seed: int, path: String = DEFAULT_PATH) -> void:
	_network = network
	_mistrust = mistrust
	_sabotage = sabotage
	_random.seed = random_seed
	var values: Dictionary = JsonFile.load_dictionary(path, SCHEMA, errors)
	if errors.is_empty():
		_read(values)


func step(_tick: int, tick_duration: float) -> void:
	_restart_core(tick_duration)
	_plan(tick_duration)
	if technician == null:
		return
	_update_path()
	technician.remember_position()
	_act(tick_duration)


## Fait entrer un technicien par le bord de la zone. Renvoie false s'il y en a déjà un, ou si le noyau
## est arrêté ou absent.
func send_technician() -> bool:
	var core: Building = _network.get_core()
	if technician != null or core == null or is_core_down():
		return false
	var paths: VisitorPaths = _sabotage.paths
	technician = Technician.new(paths.take_id(), paths.find_entry(_random, _sabotage.is_lit))
	technician.work_left = _work_seconds
	technician.path = paths.find_path(technician.position, paths.get_free_cell_near(core.cell))
	Events.human_action_started.emit(ACTION, Vector2i(technician.position))
	Events.human_state_changed.emit(technician.id, technician.state)
	return true


## Le joueur renvoie le technicien. Renvoie false s'il n'y en a pas, ou s'il repart déjà.
func dismiss_technician() -> bool:
	if technician == null or technician.state == Technician.LEAVING:
		return false
	_leave()
	technician_dismissed.emit()
	return true


func is_core_down() -> bool:
	return core_down_left > 0.0


## Part du travail déjà faite par le technicien, de 0 à 1.
func get_work_progress() -> float:
	return 0.0 if technician == null else clampf(1.0 - technician.work_left / _work_seconds, 0.0, 1.0)


func _plan(tick_duration: float) -> void:
	if _mistrust.value < _threshold or technician != null or is_core_down():
		return
	_progress += tick_duration / remap(
			_mistrust.value, _threshold, MistrustSystem.MAXIMUM, _slowest_interval, _fastest_interval)
	if _progress >= 1.0:
		_progress = 0.0
		send_technician()


func _act(tick_duration: float) -> void:
	match technician.state:
		Technician.APPROACHING:
			if technician.walk(_walk_speed * tick_duration):
				technician.set_state(Technician.DISABLING)
		Technician.DISABLING:
			_work(tick_duration)
		Technician.LEAVING:
			if technician.walk(_walk_speed * tick_duration):
				technician.set_state(Technician.GONE)
				technician = null


func _update_path() -> void:
	if _paths_revision != _sabotage.paths.revision:
		_paths_revision = _sabotage.paths.revision
		_sabotage.paths.update_path(technician)


func _work(tick_duration: float) -> void:
	var speed: float = _lit_work_speed if _sabotage.is_lit(technician.position) else 1.0
	technician.work_left -= tick_duration * speed
	if technician.work_left > 0.0:
		return
	stop_core()
	_leave()


## Arrête le noyau pour un temps.
func stop_core() -> void:
	core_down_left = _core_down_seconds
	_network.set_core_enabled(false)


func _leave() -> void:
	technician.path = _sabotage.paths.find_path_out(technician.position)
	technician.set_state(Technician.LEAVING)


func _restart_core(tick_duration: float) -> void:
	if not is_core_down():
		return
	core_down_left = maxf(core_down_left - tick_duration, 0.0)
	if not is_core_down():
		_network.set_core_enabled(true)


func _read(values: Dictionary) -> void:
	_threshold = values["mistrust"]
	_slowest_interval = values["slowest_interval_seconds"]
	_fastest_interval = values["fastest_interval_seconds"]
	_walk_speed = values["walk_cells_per_second"]
	_work_seconds = values["work_seconds"]
	_lit_work_speed = values["lit_work_speed"]
	_core_down_seconds = values["core_down_seconds"]
	for key: String in values:
		if key != "mistrust" and values[key] <= 0.0:
			errors.append("infiltration.json > %s doit être positif" % key)


# --- Sauvegarde ---

func save_state() -> Dictionary:
	var saved: Array[Dictionary] = []
	if technician != null:
		_update_path()
		saved.append({"visitor": technician.save_state(), "work_left": technician.work_left})
	return {"progress": _progress, "random": str(_random.state), "core_down_left": core_down_left, "technicians": saved}


func load_state(values: Dictionary, load_errors: Array[String]) -> void:
	_progress = clampf(values["progress"], 0.0, 1.0)
	_random.state = String(values["random"]).to_int()
	_paths_revision = _sabotage.paths.revision
	core_down_left = clampf(values["core_down_left"], 0.0, _core_down_seconds)
	_network.set_core_enabled(not is_core_down())
	for entry: Dictionary in values["technicians"]:
		technician = Technician.new(int(entry["visitor"]["id"]), Vector2i.ZERO)
		technician.work_left = entry["work_left"]
		if not technician.load_state(entry["visitor"], _sabotage.paths.get_area()) or not technician.state in Technician.STATES:
			load_errors.append("technicien impossible")
			return
