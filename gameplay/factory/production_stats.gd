class_name ProductionStats
extends SimulationSystem
## Mesures de l'usine : débits sur la dernière minute, occupation des machines et raison de leurs attentes.

## Raisons d'attente renvoyées par `find_cause()`.
const NONE: StringName = &"none"
const TOO_FEW_MAKERS: StringName = &"too_few_makers"
const BADLY_ROUTED: StringName = &"badly_routed"
const FULL_OUTPUT: StringName = &"full_output"
const UNLINKED: StringName = &"unlinked"
const STOPPED: StringName = &"stopped"

const SAVE_SCHEMA: Dictionary = {"samples": {JsonFile.ANY: {
	"delivered": FactorySystem.AMOUNTS, "produced": FactorySystem.AMOUNTS,
}}}
## Contenu d'une sauvegarde faite avant l'arrivée des mesures.
const EMPTY_SAVE: Dictionary = {"samples": []}

const SAMPLE_TICKS: int = 50
## Un relevé toutes les 5 secondes pendant une minute.
const SAMPLE_COUNT: int = 12
const USAGE_TICKS: int = 10
## Poids de la dernière seconde dans l'occupation : elle suit les changements en une dizaine de secondes.
const USAGE_WEIGHT: float = 0.12
const SETTLED_READINGS: int = 30
## Part du temps à partir de laquelle une attente mérite d'être signalée.
const NOTABLE_SHARE: float = 0.15
## Occupation à partir de laquelle des machines n'ont plus de marge.
const BUSY_SHARE: float = 0.9


## Part du temps passée dans chaque situation, pour une machine ou la moyenne d'un type.
class Usage extends RefCounted:
	var busy: float = 0.0
	var blocked: float = 0.0
	var unlinked: float = 0.0
	## Détruite ou en grève.
	var stopped: float = 0.0
	## Ressource manquante -> part du temps.
	var missing: Dictionary[StringName, float] = {}
	## Relevés pris en compte, un par seconde.
	var readings: int = 0

	## Vrai quand les mesures ne dépendent presque plus de leur valeur de départ.
	func is_settled() -> bool:
		return readings >= SETTLED_READINGS


var _factory: FactorySystem
# Totaux relevés pendant la dernière minute, du plus ancien au plus récent.
var _samples: Array[Dictionary] = []
var _usages: Dictionary[int, Usage] = {}


func _init(factory: FactorySystem) -> void:
	_factory = factory
	factory.building_dropped.connect(func(building: Building) -> void: _usages.erase(building.id))
	_add_sample()


func step(tick: int, _tick_duration: float) -> void:
	if tick % USAGE_TICKS == 0:
		for building: Building in _factory.buildings.values():
			if building.is_machine():
				_watch(building)
	if tick % SAMPLE_TICKS == 0:
		_add_sample()


## Quantité livrée pendant la dernière minute.
func get_delivered(item: StringName) -> int:
	return _factory.delivered.get(item, 0) - int(_samples[0]["delivered"].get(item, 0))


## Quantité produite pendant la dernière minute.
func get_produced(item: StringName) -> int:
	return _factory.produced.get(item, 0) - int(_samples[0]["produced"].get(item, 0))


func count_machines(type_id: StringName) -> int:
	return _get_machines(type_id).size()


## Occupation d'une machine, ou null si elle vient d'être posée.
func get_machine_usage(machine: Building) -> Usage:
	return _usages.get(machine.id)


## Occupation moyenne des machines d'un type.
func get_usage(type_id: StringName) -> Usage:
	var total: Usage = Usage.new()
	var machines: Array = _get_machines(type_id)
	for machine: Building in machines:
		var usage: Usage = _usages.get(machine.id, total)
		var share: float = 1.0 / machines.size()
		total.busy += usage.busy * share
		total.blocked += usage.blocked * share
		total.unlinked += usage.unlinked * share
		total.stopped += usage.stopped * share
		for item: StringName in usage.missing:
			total.missing[item] = total.missing.get(item, 0.0) + usage.missing[item] * share
	return total


## Occupation moyenne de toutes les machines, de 0 à 1. Nulle s'il n'y en a pas.
func get_busy_share() -> float:
	var total: float = 0.0
	for usage: Usage in _usages.values():
		total += usage.busy
	return total / maxi(_usages.size(), 1)


## Principale raison d'attente des machines d'un type : [raison, ressource manquante ou vide].
func find_cause(type_id: StringName) -> Array[StringName]:
	var usage: Usage = get_usage(type_id)
	var cause: Array[StringName] = [NONE, &""]
	var worst: float = NOTABLE_SHARE
	var shares: Dictionary[StringName, float] = {STOPPED: usage.stopped, UNLINKED: usage.unlinked, FULL_OUTPUT: usage.blocked}
	for reason: StringName in shares:
		if shares[reason] > worst:
			worst = shares[reason]
			cause = [reason, &""]
	for item: StringName in usage.missing:
		if usage.missing[item] > worst:
			worst = usage.missing[item]
			cause = [TOO_FEW_MAKERS if _is_at_full_speed(item) else BADLY_ROUTED, item]
	return cause


# Vrai si toutes les machines qui fabriquent cette ressource sont déjà occupées, ou s'il n'y en a pas.
func _is_at_full_speed(item: StringName) -> bool:
	for type: BuildingType in _factory.catalog.types.values():
		if type.outputs.has(item) and count_machines(type.id) > 0 and get_usage(type.id).busy < BUSY_SHARE:
			return false
	return true


func _get_machines(type_id: StringName) -> Array:
	return _factory.buildings.values().filter(func(building: Building) -> bool: return building.type.id == type_id)


func _watch(machine: Building) -> void:
	if not _usages.has(machine.id):
		_usages[machine.id] = Usage.new()
	var usage: Usage = _usages[machine.id]
	var is_stopped: bool = machine.is_broken() or (_factory.is_on_strike and machine.operator == Building.HUMAN)
	var is_unlinked: bool = not is_stopped and machine.state == Building.UNLINKED
	var is_busy: bool = not is_stopped and not is_unlinked and machine.working
	var lacks: StringName = &"" if is_stopped or is_unlinked or is_busy else _find_missing(machine)
	usage.readings += 1
	usage.stopped = _blend(usage.stopped, is_stopped)
	usage.unlinked = _blend(usage.unlinked, is_unlinked)
	usage.busy = _blend(usage.busy, is_busy)
	usage.blocked = _blend(usage.blocked, not is_stopped and not is_unlinked and not is_busy and lacks == &"")
	for item: StringName in machine.type.inputs:
		usage.missing[item] = _blend(usage.missing.get(item, 0.0), item == lacks)


func _blend(share: float, is_true: bool) -> float:
	return lerpf(share, float(is_true), USAGE_WEIGHT)


func _find_missing(machine: Building) -> StringName:
	for item: StringName in machine.type.inputs:
		if machine.stock_in.get(item, 0) < machine.type.inputs[item]:
			return item
	return &""


func _add_sample() -> void:
	_samples.append({"delivered": _factory.delivered.duplicate(), "produced": _factory.produced.duplicate()})
	if _samples.size() > SAMPLE_COUNT:
		_samples.pop_front()


# --- Sauvegarde ---

func save_state() -> Dictionary:
	return {"samples": _samples.duplicate(true)}


## L'occupation n'est pas enregistrée : elle se retrouve en quelques secondes.
func load_state(values: Dictionary) -> void:
	if values["samples"].is_empty():
		return
	_samples.clear()
	for sample: Dictionary in values["samples"].slice(-SAMPLE_COUNT):
		_samples.append(sample)
