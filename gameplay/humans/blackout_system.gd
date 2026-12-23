class_name BlackoutSystem
extends SimulationSystem
## Coupures de courant : quand la méfiance est haute, les habitants isolent un quartier du réseau.
##
## La coupure est annoncée quelques secondes avant. Un générateur en état et câblé dans le quartier le
## garde alimenté : le poser pendant l'alerte, ou même pendant la coupure, suffit.

const DEFAULT_PATH: String = "res://data/blackout.json"
const SCHEMA: Dictionary = {
	"mistrust": TYPE_FLOAT,
	"slowest_interval_seconds": TYPE_FLOAT,
	"fastest_interval_seconds": TYPE_FLOAT,
	"warning_seconds": TYPE_FLOAT,
	"duration_seconds": TYPE_FLOAT,
}
const SAVE_SCHEMA: Dictionary = {
	"phase": TYPE_FLOAT, "district": TYPE_STRING, "time_left": TYPE_FLOAT, "progress": TYPE_FLOAT, "random": TYPE_STRING,
	"dark": TYPE_BOOL,
}
const ACTION: StringName = &"blackout"
const GENERATOR: StringName = &"generator"

enum Phase { CALM, WARNING, BLACKOUT }

var phase: Phase = Phase.CALM
## Quartier menacé ou coupé (null au calme).
var district: District
## Secondes avant la coupure, puis avant le retour du courant.
var time_left: float = 0.0
## Vrai si le quartier est vraiment dans le noir, faux si un générateur l'alimente.
var is_dark: bool = false
var errors: Array[String] = []

var _factory: FactorySystem
var _network: NetworkSystem
var _mistrust: MistrustSystem
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _threshold: float
var _slowest_interval: float
var _fastest_interval: float
var _warning_seconds: float
var _duration: float
# Avancement vers la prochaine coupure, de 0 à 1.
var _progress: float = 0.0


func _init(factory: FactorySystem, network: NetworkSystem, mistrust: MistrustSystem,
		random_seed: int, path: String = DEFAULT_PATH) -> void:
	_factory = factory
	_network = network
	_mistrust = mistrust
	_random.seed = random_seed
	var values: Dictionary = JsonFile.load_dictionary(path, SCHEMA, errors)
	if not errors.is_empty():
		return
	_threshold = values["mistrust"]
	_slowest_interval = values["slowest_interval_seconds"]
	_fastest_interval = values["fastest_interval_seconds"]
	_warning_seconds = values["warning_seconds"]
	_duration = values["duration_seconds"]
	for key: String in ["slowest_interval_seconds", "fastest_interval_seconds", "warning_seconds", "duration_seconds"]:
		if values[key] <= 0.0:
			errors.append("blackout.json > %s doit être positif" % key)


func step(_tick: int, tick_duration: float) -> void:
	if phase == Phase.CALM:
		_plan(tick_duration)
		return
	time_left -= tick_duration
	if time_left <= 0.0:
		_advance_phase()
	_update_power()


## Annonce une coupure. Renvoie false s'il y en a déjà une, ou si aucun quartier n'a de bâtiment relié.
func start_blackout() -> bool:
	if phase != Phase.CALM:
		return false
	var choices: Array[District] = _factory.zone.districts.filter(_is_worth_cutting)
	if choices.is_empty():
		return false
	district = choices[_random.randi_range(0, choices.size() - 1)]
	phase = Phase.WARNING
	time_left = _warning_seconds
	Events.human_action_started.emit(ACTION, district.area.get_center())
	return true


## Vrai si un générateur en état, relié au noyau par des câbles intacts, se trouve dans le quartier.
func has_backup(checked: District) -> bool:
	for building: Building in _factory.buildings.values():
		if building.type.id == GENERATOR and not building.is_broken() and checked.contains(building.cell) and _network.is_cabled(building):
			return true
	return false


func _plan(tick_duration: float) -> void:
	if _mistrust.value < _threshold:
		return
	_progress += tick_duration / remap(
			_mistrust.value, _threshold, MistrustSystem.MAXIMUM, _slowest_interval, _fastest_interval)
	if _progress >= 1.0:
		_progress = 0.0
		start_blackout()


func _advance_phase() -> void:
	if phase == Phase.WARNING:
		phase = Phase.BLACKOUT
		time_left = _duration
	else:
		phase = Phase.CALM


# Le générateur de secours peut arriver ou être détruit à tout moment.
func _update_power() -> void:
	var dark: bool = phase == Phase.BLACKOUT and not has_backup(district)
	if dark != is_dark:
		is_dark = dark
		_network.set_dark_area(district.area if dark else Rect2i())
		Events.zone_power_changed.emit(district.id, not dark)
	if phase == Phase.CALM:
		district = null
		time_left = 0.0


func _is_worth_cutting(candidate: District) -> bool:
	return _factory.buildings.values().any(func(building: Building) -> bool:
		return building.type.id != NetworkSystem.CORE and candidate.contains(building.cell) and _network.is_online(building))


# --- Sauvegarde ---

func save_state() -> Dictionary:
	return {
		"phase": phase, "district": district.id if district != null else &"",
		"time_left": time_left, "progress": _progress, "random": str(_random.state),
		"dark": is_dark,
	}


func load_state(values: Dictionary) -> void:
	_progress = clampf(values["progress"], 0.0, 1.0)
	_random.state = String(values["random"]).to_int()
	for candidate: District in _factory.zone.districts:
		if candidate.id == StringName(values["district"]):
			district = candidate
	# Un quartier disparu des réglages : la coupure est simplement oubliée.
	if district == null:
		return
	phase = Phase.BLACKOUT if int(values["phase"]) == Phase.BLACKOUT else Phase.WARNING
	time_left = clampf(values["time_left"], 0.0, maxf(_warning_seconds, _duration))
	is_dark = values["dark"]
	_network.set_dark_area(district.area if is_dark else Rect2i())
