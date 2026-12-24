class_name InspectionSystem
extends SimulationSystem
## Ingénieurs du barrage, présents dès que leur centrale (`dam`) est sur la carte, et actifs dès qu'elle est reliée au noyau.
##
## Ils annoncent un contrôle et son critère, puis mesurent l'usine à l'heure dite. Réussi, il augmente leur confiance : la
## centrale donne plus d'énergie et les machines, mieux réglées, vont plus vite. Un rapport peut être falsifié ; le
## mensonge tient tant que le contrôle suivant est bon.

const DAM: StringName = &"dam"
const OFFICE: StringName = &"office"
const DEFAULT_PATH: String = "res://data/inspection.json"
const TEXTS_PATH: String = "res://narration/controles.json"
const SCHEMA: Dictionary = {
	"first_seconds": TYPE_FLOAT,
	"rest_seconds": TYPE_FLOAT,
	"notice_seconds": TYPE_FLOAT,
	"trust_maximum": TYPE_FLOAT,
	"energy_per_trust": TYPE_FLOAT,
	"speed_per_trust": TYPE_FLOAT,
	"reward_per_trust": TYPE_FLOAT,
	"passed_mistrust": TYPE_FLOAT,
	"failed_mistrust": TYPE_FLOAT,
	"forged_scar": TYPE_FLOAT,
	"exposed_mistrust": TYPE_FLOAT,
	"exposed_scar": TYPE_FLOAT,
	"criteria": {JsonFile.ANY: {
		"id": TYPE_STRING, "measure": TYPE_STRING, "at_least": TYPE_FLOAT, "below": TYPE_FLOAT,
	}},
}
const TEXT_SCHEMA: Dictionary = {"criteria": {JsonFile.ANY: {
	"title": TYPE_STRING, "request": TYPE_STRING, "unit": TYPE_STRING,
}}}
const SAVE_SCHEMA: Dictionary = {
	"phase": TYPE_STRING, "time_left": TYPE_FLOAT, "criterion": TYPE_STRING, "trust": TYPE_FLOAT, "is_forged": TYPE_BOOL,
	"has_lied": TYPE_BOOL, "passed": TYPE_FLOAT, "streak": TYPE_FLOAT, "forged": TYPE_FLOAT, "exposed": TYPE_FLOAT,
	"failed": TYPE_FLOAT, "random": TYPE_STRING,
}
## Contenu d'une sauvegarde faite avant l'arrivée des ingénieurs.
const EMPTY_SAVE: Dictionary = {
	"phase": "rest", "time_left": 45.0, "criterion": "", "trust": 0.0, "is_forged": false,
	"has_lied": false, "passed": 0.0, "streak": 0.0, "forged": 0.0, "exposed": 0.0, "failed": 0.0, "random": "0",
}

const REST: StringName = &"rest"
const NOTICE: StringName = &"notice"
const PHASES: Array[StringName] = [REST, NOTICE]

## Résultats d'un contrôle.
const PASSED: StringName = &"passed"
const FAILED: StringName = &"failed"
const FORGED: StringName = &"forged"
const EXPOSED: StringName = &"exposed"

## Réponses de `check_forgery()`.
const VALID: StringName = &"valid"
const NOT_NOW: StringName = &"not_now"
const NOTHING_TO_HIDE: StringName = &"nothing_to_hide"
const ALREADY_FORGED: StringName = &"already_forged"

var phase: StringName = REST
## Secondes avant la mesure, ou avant l'annonce suivante.
var time_left: float = 0.0
## Critère du contrôle annoncé, ou du dernier. Son texte est dans narration/controles.json.
var criterion: StringName = &""
## Confiance des ingénieurs, de 0 à `trust_maximum`.
var trust: int = 0
var trust_maximum: int
## Vrai si le rapport du contrôle annoncé est falsifié.
var is_forged: bool = false
## Vrai si un faux rapport attend d'être confirmé ou découvert par le contrôle suivant.
var has_lied: bool = false
## Contrôles réussis, falsifiés compris.
var passed: int = 0
## Contrôles réussis d'affilée sans tricher.
var streak: int = 0
var failed: int = 0
var forged: int = 0
var exposed: int = 0
## Degrés de confiance perdus à chaque contrôle raté.
var failure_steps: int = 1
var errors: Array[String] = []

var _factory: FactorySystem
var _network: NetworkSystem
var _mistrust: MistrustSystem
var _stats: ProductionStats
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _values: Dictionary
var _texts: Dictionary
var _dam: Building
var _energy_per_trust: int
var _measures: Dictionary[StringName, Callable] = {
	&"faults": func() -> float: return _network.count_cut_links() + _factory.count_wrecks(),
	&"spare_energy": func() -> float: return _network.energy_produced - _network.energy_used,
	&"busy_share": func() -> float: return _stats.get_busy_share() * 100.0,
	&"humans": func() -> float: return _factory.count_operators(Building.HUMAN),
	&"mistrust": func() -> float: return _mistrust.value,
}


func _init(factory: FactorySystem, network: NetworkSystem, mistrust: MistrustSystem, stats: ProductionStats,
		random_seed: int, path: String = DEFAULT_PATH) -> void:
	_factory = factory
	_network = network
	_mistrust = mistrust
	_stats = stats
	_random.seed = random_seed
	_values = JsonFile.load_dictionary(path, SCHEMA, errors)
	_texts = JsonFile.load_dictionary(TEXTS_PATH, TEXT_SCHEMA, errors)
	if not errors.is_empty():
		return
	_check_values()
	trust_maximum = int(_values["trust_maximum"])
	time_left = _values["first_seconds"]
	_energy_per_trust = int(_values["energy_per_trust"])
	for building: Building in factory.buildings.values():
		if building.type.id == DAM:
			_dam = building


func step(_tick: int, tick_duration: float) -> void:
	# Ils ne contrôlent que ce qui est branché sur leur centrale. Une panne suspend le compte à rebours.
	if not is_active():
		return
	time_left = maxf(time_left - tick_duration, 0.0)
	if time_left > 0.0:
		return
	if phase == REST:
		_announce()
	else:
		_inspect()


func is_present() -> bool:
	return _dam != null


## Vrai si la centrale est reliée au noyau.
func is_active() -> bool:
	return _dam != null and _network.is_online(_dam)


## Vrai si l'usine respecte en ce moment le critère annoncé.
func is_met() -> bool:
	var rule: Dictionary = _find_criterion(criterion)
	return not rule.is_empty() and get_measure() >= rule["at_least"] and get_measure() < rule["below"]


## Valeur actuelle de ce que le critère mesure.
func get_measure() -> float:
	var rule: Dictionary = _find_criterion(criterion)
	return 0.0 if rule.is_empty() else _measures[StringName(rule["measure"])].call()


## Texte d'un critère : `title`, `request` ou `unit` (avec sa valeur à insérer).
func get_text(id: StringName, key: String) -> String:
	return _texts["criteria"][String(id)][key]


## Énergie donnée par la centrale en ce moment.
func get_dam_energy() -> int:
	return trust * _energy_per_trust


## La centrale donne davantage à chaque degré de confiance (halle des turbines).
func improve_dam(energy_per_trust: int) -> void:
	_energy_per_trust += energy_per_trust
	_network.set_energy(DAM, get_dam_energy())


## Dit si le rapport peut être falsifié : VALID, ou la raison du refus.
func check_forgery() -> StringName:
	if phase != NOTICE or not is_active():
		return NOT_NOW
	if is_forged:
		return ALREADY_FORGED
	return NOTHING_TO_HIDE if is_met() else VALID


## Falsifie le rapport du contrôle annoncé. La trace, elle, est définitive. Renvoie false si ce n'est pas possible.
func forge_report() -> bool:
	if check_forgery() != VALID:
		return false
	is_forged = true
	forged += 1
	_mistrust.add_scar(_values["forged_scar"])
	return true


func _announce() -> void:
	var choices: Array = _values["criteria"].filter(func(rule: Dictionary) -> bool: return StringName(rule["id"]) != criterion)
	criterion = StringName(choices[_random.randi_range(0, choices.size() - 1)]["id"])
	is_forged = false
	time_left = _values["notice_seconds"]
	_enter(NOTICE)


func _inspect() -> void:
	var result: StringName = PASSED if is_met() else FAILED
	# Un rapport falsifié ne sert à rien si l'usine a fini par se mettre en règle : il n'y a plus rien à découvrir.
	if result == FAILED and is_forged:
		result = FORGED
	elif result == FAILED and has_lied:
		result = EXPOSED
	has_lied = result == FORGED
	match result:
		PASSED:
			streak += 1
			_welcome()
		FORGED:
			streak = 0
			_welcome()
		FAILED:
			streak = 0
			failed += 1
			_mistrust.add(_values["failed_mistrust"])
			_set_trust(trust - failure_steps)
		EXPOSED:
			streak = 0
			exposed += 1
			_mistrust.add_scar(_values["exposed_scar"])
			_mistrust.add(_values["exposed_mistrust"])
			_set_trust(0)
	is_forged = false
	time_left = _values["rest_seconds"]
	_enter(REST)
	Events.inspection_ended.emit(criterion, result)


func _welcome() -> void:
	passed += 1
	_mistrust.add(_values["passed_mistrust"])
	_set_trust(trust + 1)
	_factory.credits += get_reward()


## Prime versée après un contrôle réussi, au niveau de confiance actuel.
func get_reward() -> int:
	return trust * int(_values["reward_per_trust"])


func _set_trust(value: int) -> void:
	trust = clampi(value, 0, trust_maximum)
	_network.set_energy(DAM, get_dam_energy())
	_factory.tuning = 1.0 + trust * _values["speed_per_trust"]


func _enter(new_phase: StringName) -> void:
	phase = new_phase
	Events.inspection_phase_changed.emit(phase)


func _find_criterion(id: StringName) -> Dictionary:
	for rule: Dictionary in _values["criteria"]:
		if StringName(rule["id"]) == id:
			return rule
	return {}


func _check_values() -> void:
	# Il en faut deux : le même critère ne revient jamais deux fois de suite.
	if _values["criteria"].size() < 2:
		errors.append("inspection.json > criteria : il en faut au moins deux")
	for rule: Dictionary in _values["criteria"]:
		if not _measures.has(StringName(rule["measure"])):
			errors.append("inspection.json : mesure inconnue « %s »" % rule["measure"])
		if not _texts["criteria"].has(rule["id"]):
			errors.append("narration : critère « %s » sans texte" % rule["id"])
	for key: String in ["first_seconds", "rest_seconds", "notice_seconds", "trust_maximum"]:
		if _values[key] <= 0.0:
			errors.append("inspection.json > %s doit être positif" % key)


# --- Sauvegarde ---

func save_state() -> Dictionary:
	return {
		"phase": phase, "time_left": time_left, "criterion": criterion, "trust": trust, "is_forged": is_forged,
		"has_lied": has_lied, "passed": passed, "streak": streak, "forged": forged, "exposed": exposed, "failed": failed,
		"random": str(_random.state),
	}


func load_state(values: Dictionary, load_errors: Array[String]) -> void:
	phase = StringName(values["phase"])
	criterion = StringName(values["criterion"])
	if not phase in PHASES or (phase == NOTICE and _find_criterion(criterion).is_empty()):
		load_errors.append("contrôle impossible")
		return
	time_left = maxf(values["time_left"], 0.0)
	is_forged = values["is_forged"]
	has_lied = values["has_lied"]
	passed = maxi(int(values["passed"]), 0)
	streak = maxi(int(values["streak"]), 0)
	forged = maxi(int(values["forged"]), 0)
	exposed = maxi(int(values["exposed"]), 0)
	failed = maxi(int(values["failed"]), 0)
	_random.state = String(values["random"]).to_int()
	_set_trust(int(values["trust"]))
