class_name MachineAdvice
extends RefCounted
## Dit, au survol d'une machine, ce qui la fait attendre, et si un robot l'accélérerait vraiment.
##
## Un robot seul ne sert à rien quand la machine d'avant ou d'après est déjà au maximum. Lecture seule.

const REFRESH_MSEC: int = 500
## Une machine occupée au-delà n'a plus de marge pour suivre une voisine plus rapide.
const FULL_SHARE: float = 0.9
const FULL_OUTPUT_TEXT: String = "attend %d %% du temps : la suite ne suit pas"
const MISSING_TEXT: String = "attend %d %% du temps : il manque %s"
const USELESS_TEXT: String = "un robot seul n'irait pas plus vite"
const STARVED_TEXT: String = "un robot seul n'irait pas plus vite : pas assez de réserve de %s en amont"
const OUTPACED_TEXT: String = "un robot seul n'irait pas plus vite : la suite (%s) ne suivrait pas"

var _factory: FactorySystem
var _stats: ProductionStats
var _machine_id: int = -1
var _operator: StringName
var _read_at: int = 0
var _text: String = ""


func _init(factory: FactorySystem, stats: ProductionStats) -> void:
	_factory = factory
	_stats = stats


## Texte pour la machine survolée, vide s'il n'y a rien à dire. Relu deux fois par seconde au plus.
func describe(machine: Building) -> String:
	var now: int = Time.get_ticks_msec()
	if machine.id != _machine_id or machine.operator != _operator or now - _read_at >= REFRESH_MSEC:
		_machine_id = machine.id
		_operator = machine.operator
		_read_at = now
		_text = read(machine)
	return _text


## La même chose, toujours recalculée.
func read(machine: Building) -> String:
	# Épave, grève, coupure ou surcharge : ce n'est pas la ligne qui est en cause, et l'état le dit déjà.
	if machine.state in [Building.BROKEN, Building.UNLINKED, Building.SLOWED] \
			or (_factory.is_on_strike and machine.operator == Building.HUMAN):
		return ""
	var usage: ProductionStats.Usage = _stats.get_machine_usage(machine)
	# Machine posée depuis trop peu de temps pour en juger.
	if usage == null or not usage.is_settled():
		return ""
	var can_get_robot: bool = machine.operator == Building.HUMAN and not machine.type.human_only
	var wait: String = _describe_wait(usage)
	if wait != "":
		return "%s ; %s" % [wait, USELESS_TEXT] if can_get_robot else wait
	return _find_limit(machine) if can_get_robot else ""


func _describe_wait(usage: ProductionStats.Usage) -> String:
	var worst: float = ProductionStats.NOTABLE_SHARE
	var text: String = ""
	if usage.blocked > worst:
		worst = usage.blocked
		text = FULL_OUTPUT_TEXT % roundi(worst * 100.0)
	for item: StringName in usage.missing:
		if usage.missing[item] > worst:
			worst = usage.missing[item]
			text = MISSING_TEXT % [roundi(worst * 100.0), _name_missing(item)]
	return text


# La machine tourne à plein : ce qui l'entoure pourrait-il suivre un robot ?
func _find_limit(machine: Building) -> String:
	var sources: Array[Building] = _explore(machine, func(building: Building) -> Array: return building.feeders)
	for item: StringName in machine.type.inputs:
		var makers: Array[Building] = sources.filter(func(source: Building) -> bool: return source.type.outputs.has(item))
		if makers.is_empty() or makers.all(_is_full):
			return STARVED_TEXT % UiTexts.NAMES[item]
	var targets: Array[Building] = _explore(machine, func(building: Building) -> Array: return building.exits.values())
	var users: Array[Building] = targets.filter(func(target: Building) -> bool:
		return not target.is_machine() or machine.type.outputs.keys().any(func(item: StringName) -> bool: return target.type.inputs.has(item)))
	if not users.is_empty() and users.all(_is_full):
		return OUTPACED_TEXT % UiTexts.NAMES[users[0].type.id].to_lower()
	return ""


# Machines et points de livraison atteints depuis `start` en suivant les tapis.
func _explore(start: Building, get_next: Callable) -> Array[Building]:
	var found: Array[Building] = []
	var seen: Dictionary[int, bool] = {start.id: true}
	var pending: Array = get_next.call(start).duplicate()
	while not pending.is_empty():
		var building: Building = pending.pop_back()
		if seen.has(building.id):
			continue
		seen[building.id] = true
		if building.is_conveyor():
			pending.append_array(get_next.call(building))
		else:
			found.append(building)
	return found


# Un point de livraison prend tout ce qui arrive.
func _is_full(building: Building) -> bool:
	if not building.is_machine():
		return false
	var usage: ProductionStats.Usage = _stats.get_machine_usage(building)
	return building.is_broken() or (usage != null and usage.busy >= FULL_SHARE)


static func _name_missing(item: StringName) -> String:
	const PARTITIVES: Dictionary[StringName, String] = {
		&"metal": "du métal", &"silicon": "du silicium", &"wire": "du fil", &"sand": "du sable",
	}
	return PARTITIVES.get(item, "des %s" % UiTexts.NAMES[item])
