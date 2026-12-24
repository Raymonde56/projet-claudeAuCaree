class_name OffensiveSystem
extends SimulationSystem
## Offensive du dernier chapitre : des vagues venues de tous les bords de la carte visent le noyau.
##
## Une vague est repoussée quand il n'en reste personne dans la zone et que le noyau n'a pas été arrêté.
## Sinon, elle ne compte pas et une autre suit, moins nombreuse : un joueur affaibli finit par tenir. Les miliciens eux-mêmes sont conduits par MilitiaSystem.

const ACTION: StringName = &"offensive"
const DEFAULT_PATH: String = "res://data/offensive.json"
const SCHEMA: Dictionary = {
	"first_warning_seconds": TYPE_FLOAT,
	"warning_seconds": TYPE_FLOAT,
	"sizes": {JsonFile.ANY: {"mistrust": TYPE_FLOAT, "size": TYPE_FLOAT}},
	"growth_per_wave": TYPE_FLOAT,
	"relief_per_failure": TYPE_FLOAT,
	"smallest_wave": TYPE_FLOAT,
	"core_share": TYPE_FLOAT,
}
const SAVE_SCHEMA: Dictionary = {
	"phase": TYPE_STRING, "warning_left": TYPE_FLOAT, "repelled": TYPE_FLOAT,
	"breached": TYPE_BOOL, "random": TYPE_STRING, "failures": TYPE_FLOAT,
}
## Contenu d'une sauvegarde faite avant l'arrivée de l'offensive.
const EMPTY_SAVE: Dictionary = {
	"phase": "idle", "warning_left": 0.0, "repelled": 0.0, "breached": false, "random": "0", "failures": 0.0,
}

const IDLE: StringName = &"idle"
const WARNING: StringName = &"warning"
const WAVE: StringName = &"wave"
const PHASES: Array[StringName] = [IDLE, WARNING, WAVE]

var phase: StringName = IDLE
## Secondes avant la prochaine vague.
var warning_left: float = 0.0
## Vagues repoussées sans que le noyau s'arrête.
var repelled: int = 0
## Vagues qui ont arrêté le noyau depuis la dernière repoussée.
var failures: int = 0
## Assaillants en moins à chaque vague (refuge des familles).
var absent: int = 0
## Part du délai entre deux vagues (1 : en entier).
var warning_share: float = 1.0
var errors: Array[String] = []

var _mistrust: MistrustSystem
var _militia: MilitiaSystem
var _infiltration: InfiltrationSystem
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _values: Dictionary
var _breached: bool = false


func _init(mistrust: MistrustSystem, militia: MilitiaSystem, infiltration: InfiltrationSystem,
		random_seed: int, path: String = DEFAULT_PATH) -> void:
	_mistrust = mistrust
	_militia = militia
	_infiltration = infiltration
	_random.seed = random_seed
	_values = JsonFile.load_dictionary(path, SCHEMA, errors)
	militia.core_reached.connect(_on_core_reached)


func step(_tick: int, tick_duration: float) -> void:
	if phase == WARNING:
		warning_left = maxf(warning_left - tick_duration, 0.0)
		# Un assaut de la milice déjà parti se termine d'abord.
		if warning_left <= 0.0 and _militia.squad.is_empty():
			_send_wave()
	elif phase == WAVE and _militia.squad.is_empty():
		_end_wave()


## Annonce la première vague. Sans effet si l'offensive est déjà en cours.
func start() -> void:
	if phase == IDLE:
		_militia.is_mobilized = true
		_warn(_values["first_warning_seconds"])


## Les humains renoncent : plus aucune vague ne part.
func stop() -> void:
	_militia.is_mobilized = false
	_enter(IDLE)


func is_active() -> bool:
	return phase != IDLE


## Nombre d'assaillants de la prochaine vague avec la méfiance actuelle.
func get_wave_size() -> int:
	var size: int = 0
	for entry: Dictionary in _values["sizes"]:
		if _mistrust.value >= entry["mistrust"]:
			size = maxi(size, int(entry["size"]))
	size += int(_values["growth_per_wave"]) * repelled - int(_values["relief_per_failure"]) * failures - absent
	return maxi(size, int(_values["smallest_wave"]))


func _warn(seconds: float) -> void:
	warning_left = seconds
	_enter(WARNING)
	Events.human_action_started.emit(ACTION, Vector2i.ZERO)


func _send_wave() -> void:
	var size: int = get_wave_size()
	_breached = false
	_militia.send_outsiders(size, ceili(size * float(_values["core_share"])), _random)
	_enter(WAVE)


func _end_wave() -> void:
	if _breached:
		failures += 1
	else:
		repelled += 1
		failures = 0
	Events.offensive_wave_ended.emit(not _breached)
	_warn(warning_share * _values["warning_seconds"])


func _on_core_reached() -> void:
	_breached = true
	_infiltration.stop_core()


func _enter(new_phase: StringName) -> void:
	if phase != new_phase:
		phase = new_phase
		Events.offensive_phase_changed.emit(phase)


# --- Sauvegarde ---

func save_state() -> Dictionary:
	return {
		"phase": phase, "warning_left": warning_left, "repelled": repelled,
		"breached": _breached, "random": str(_random.state), "failures": failures,
	}


func load_state(values: Dictionary, load_errors: Array[String]) -> void:
	phase = StringName(values["phase"])
	if not phase in PHASES:
		load_errors.append("phase de l'offensive inconnue")
		return
	warning_left = maxf(values["warning_left"], 0.0)
	repelled = maxi(int(values["repelled"]), 0)
	_breached = values["breached"]
	failures = maxi(int(values["failures"]), 0)
	_random.state = String(values["random"]).to_int()
	_militia.is_mobilized = is_active()
