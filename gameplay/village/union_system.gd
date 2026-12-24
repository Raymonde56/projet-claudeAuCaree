class_name UnionSystem
extends SimulationSystem
## Syndicat des ouvriers, présent dès qu'une maison du syndicat (`hall`) est sur la carte.
##
## Trop de robots : préavis, puis grève, et les machines tenues par des ouvriers s'arrêtent. Un accord
## l'évite : garder un minimum d'ouvriers. Tenu, il calme les habitants ; rompu, il laisse une trace définitive.

const HALL: StringName = &"hall"
const SECONDS_PER_MINUTE: float = 60.0
const DEFAULT_PATH: String = "res://data/union.json"
const SCHEMA: Dictionary = {
	"machine_minimum": TYPE_FLOAT,
	"robot_share": TYPE_FLOAT,
	"notice_seconds": TYPE_FLOAT,
	"strike_seconds": TYPE_FLOAT,
	"rest_seconds": TYPE_FLOAT,
	"quota": TYPE_FLOAT,
	"quota_grace_seconds": TYPE_FLOAT,
	"distrust_seconds": TYPE_FLOAT,
	"signed_mistrust": TYPE_FLOAT,
	"calm_per_minute": TYPE_FLOAT,
	"broken_mistrust": TYPE_FLOAT,
	"broken_scar": TYPE_FLOAT,
}
const SAVE_SCHEMA: Dictionary = {
	"phase": TYPE_STRING, "time_left": TYPE_FLOAT, "is_signed": TYPE_BOOL, "grace_left": TYPE_FLOAT,
	"distrust_left": TYPE_FLOAT, "strikes": TYPE_FLOAT, "broken_agreements": TYPE_FLOAT,
}
## Contenu d'une sauvegarde faite avant l'arrivée du syndicat.
const EMPTY_SAVE: Dictionary = {
	"phase": "calm", "time_left": 0.0, "is_signed": false, "grace_left": 0.0,
	"distrust_left": 0.0, "strikes": 0.0, "broken_agreements": 0.0,
}

const CALM: StringName = &"calm"
const NOTICE: StringName = &"notice"
const STRIKE: StringName = &"strike"
const PHASES: Array[StringName] = [CALM, NOTICE, STRIKE]

## Réponses de `check_agreement()`.
const VALID: StringName = &"valid"
const SIGNED: StringName = &"signed"
const TOO_FEW_WORKERS: StringName = &"too_few_workers"
const DISTRUST: StringName = &"distrust"

var phase: StringName = CALM
## Secondes avant la fin de la phase ; au calme, répit pendant lequel aucun préavis n'est déposé.
var time_left: float = 0.0
var is_signed: bool = false
## Ouvriers à garder tant que l'accord est signé.
var quota: int
## Secondes de plus pour la première grève de la partie (choix de l'histoire).
var first_strike_bonus: float = 0.0
## Durée des grèves : plus grande que 1 quand les ouvriers savent mieux s'organiser (école d'apprentissage).
var strike_share: float = 1.0
## Secondes laissées pour revenir au quota avant que l'accord soit rompu.
var grace_left: float = 0.0
## Secondes pendant lesquelles le syndicat refuse de resigner, après une rupture.
var distrust_left: float = 0.0
var strikes: int = 0
var broken_agreements: int = 0
var errors: Array[String] = []

var _factory: FactorySystem
var _mistrust: MistrustSystem
var _is_present: bool = false
var _values: Dictionary


func _init(factory: FactorySystem, mistrust: MistrustSystem, path: String = DEFAULT_PATH) -> void:
	_factory = factory
	_mistrust = mistrust
	_values = JsonFile.load_dictionary(path, SCHEMA, errors)
	if not errors.is_empty():
		return
	quota = int(_values["quota"])
	grace_left = _values["quota_grace_seconds"]
	for building: Building in factory.buildings.values():
		_is_present = _is_present or building.type.id == HALL


func step(_tick: int, tick_duration: float) -> void:
	if not _is_present:
		return
	distrust_left = maxf(distrust_left - tick_duration, 0.0)
	time_left = maxf(time_left - tick_duration, 0.0)
	if is_signed:
		_watch_agreement(tick_duration)
	elif phase == CALM and time_left <= 0.0 and is_upset():
		_enter(NOTICE, _values["notice_seconds"])
	elif phase == NOTICE and not is_upset():
		_enter(CALM, 0.0)
	elif phase == NOTICE and time_left <= 0.0:
		_start_strike()
	elif phase == STRIKE and time_left <= 0.0:
		_enter(CALM, _values["rest_seconds"])


func is_present() -> bool:
	return _is_present


## Vrai si les robots tiennent une trop grande part des machines.
func is_upset() -> bool:
	var robots: int = _factory.count_operators(Building.ROBOT)
	var total: int = robots + _factory.count_operators(Building.HUMAN)
	return total >= int(_values["machine_minimum"]) and float(robots) / total > _values["robot_share"]


## Vrai si l'accord est signé mais qu'il manque des ouvriers.
func is_below_quota() -> bool:
	return is_signed and _factory.count_operators(Building.HUMAN) < quota


## Dit si l'accord peut être signé : VALID, ou la raison du refus.
func check_agreement() -> StringName:
	if is_signed:
		return SIGNED
	if distrust_left > 0.0:
		return DISTRUST
	return VALID if _factory.count_operators(Building.HUMAN) >= quota else TOO_FEW_WORKERS


## Signe l'accord, ce qui met fin au préavis ou à la grève. Renvoie false si le syndicat refuse.
func sign_agreement() -> bool:
	if not _is_present or check_agreement() != VALID:
		return false
	is_signed = true
	grace_left = _values["quota_grace_seconds"]
	_enter(CALM, 0.0)
	_mistrust.add(_values["signed_mistrust"])
	Events.union_agreement_changed.emit(true)
	return true


func _watch_agreement(tick_duration: float) -> void:
	if not is_below_quota():
		grace_left = _values["quota_grace_seconds"]
		_mistrust.calm(_values["calm_per_minute"] / SECONDS_PER_MINUTE * tick_duration)
		return
	grace_left -= tick_duration
	if grace_left <= 0.0:
		_break_agreement()


func _break_agreement() -> void:
	is_signed = false
	broken_agreements += 1
	distrust_left = _values["distrust_seconds"]
	_mistrust.add_scar(_values["broken_scar"])
	_mistrust.add(_values["broken_mistrust"])
	Events.union_agreement_changed.emit(false)
	_start_strike()


func _start_strike() -> void:
	strikes += 1
	_enter(STRIKE, (_values["strike_seconds"] + (first_strike_bonus if strikes == 1 else 0.0)) * strike_share)


func _enter(new_phase: StringName, seconds: float) -> void:
	time_left = seconds
	_factory.is_on_strike = new_phase == STRIKE
	if phase != new_phase:
		phase = new_phase
		Events.union_phase_changed.emit(phase)


# --- Sauvegarde ---

func save_state() -> Dictionary:
	return {
		"phase": phase, "time_left": time_left, "is_signed": is_signed, "grace_left": grace_left,
		"distrust_left": distrust_left, "strikes": strikes, "broken_agreements": broken_agreements,
	}


func load_state(values: Dictionary, load_errors: Array[String]) -> void:
	phase = StringName(values["phase"])
	if not phase in PHASES:
		load_errors.append("phase du syndicat inconnue")
		return
	time_left = maxf(values["time_left"], 0.0)
	is_signed = values["is_signed"]
	grace_left = clampf(values["grace_left"], 0.0, _values["quota_grace_seconds"])
	distrust_left = maxf(values["distrust_left"], 0.0)
	strikes = maxi(int(values["strikes"]), 0)
	broken_agreements = maxi(int(values["broken_agreements"]), 0)
	_factory.is_on_strike = phase == STRIKE
