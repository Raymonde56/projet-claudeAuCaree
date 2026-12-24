class_name StorySystem
extends SimulationSystem
## Histoire d'un acte : objectifs enchaînés, messages de l'IA, journaux à ouvrir quand le réseau les atteint, et fin.
##
## Les conditions sont dans data/, les textes dans narration/ : voir data/chapters.json.

const CONDITION_SCHEMA: Dictionary = {
	"id": TYPE_STRING, "goal": TYPE_STRING, "item": TYPE_STRING, "amount": TYPE_FLOAT,
}
const SCHEMA: Dictionary = {
	"start_unlocked": {JsonFile.ANY: TYPE_STRING},
	"objectives": {JsonFile.ANY: {
		"id": TYPE_STRING, "goal": TYPE_STRING, "item": TYPE_STRING, "amount": TYPE_FLOAT,
		"unlocks": {JsonFile.ANY: TYPE_STRING},
	}},
	"messages": {JsonFile.ANY: CONDITION_SCHEMA},
	"journals": {JsonFile.ANY: {"id": TYPE_STRING, "cell": JsonFile.CELL}},
	"journal_range": TYPE_FLOAT,
	"endings": {JsonFile.ANY: {"id": TYPE_STRING, "below": TYPE_FLOAT}},
	"choices": {JsonFile.ANY: {"id": TYPE_STRING, "is_secret": TYPE_BOOL, "conditions": Measures.CONDITIONS_SCHEMA}},
}
const TEXT_SCHEMA: Dictionary = {
	"objectives": {JsonFile.ANY: {"title": TYPE_STRING, "hint": TYPE_STRING}},
	"entries": {JsonFile.ANY: {"title": TYPE_STRING, "text": TYPE_STRING}},
	"choices": {JsonFile.ANY: {"title": TYPE_STRING, "hint": TYPE_STRING}},
}
const SAVE_SCHEMA: Dictionary = {
	"objective": TYPE_FLOAT,
	"unlocked": {JsonFile.ANY: TYPE_STRING},
	"delivered_before": {JsonFile.ANY: TYPE_FLOAT},
	"shared_before": {JsonFile.ANY: TYPE_FLOAT},
	"decision": TYPE_STRING,
	"completed_ticks": {JsonFile.ANY: TYPE_FLOAT},
	"orders_before": TYPE_FLOAT,
	"held_seconds": TYPE_FLOAT,
}
## Mesures qui font commencer l'offensive et attendre un choix, quand un objectif les demande.
const WAVES: StringName = &"waves"
const DECISION: StringName = &"decision"
## L'histoire n'a pas besoin d'être vérifiée à chaque tick.
const CHECK_PERIOD_TICKS: int = 5
const ENTRY_TYPES: Dictionary[String, StringName] = {
	"messages": StoryEntry.MESSAGE, "journals": StoryEntry.JOURNAL, "endings": StoryEntry.ENDING, "choices": StoryEntry.ENDING,
}

var objectives: Array[Objective] = []
## Textes déjà lus ou reçus, du plus ancien au plus récent.
var unlocked: Array[StoryEntry] = []
## Journal pas encore ouvert -> cellule où il se trouve.
var hidden_journals: Dictionary[StringName, Vector2i] = {}
## Journaux que le réseau atteint en ce moment : le joueur peut les ouvrir. Recalculé, donc jamais enregistré.
var reached_journals: Dictionary[StringName, Vector2i] = {}
var journal_range: float
## Fins proposées au joueur (vide : la méfiance décide).
var choices: Array[StoryChoice] = []
## Fin choisie, ou vide.
var decision: StringName = &""
## Objectif atteint -> tick où il l'a été, chapitres précédents compris.
var completed_ticks: Dictionary[StringName, int] = {}
## Temps déjà tenu, pour un objectif qui en demande.
var held_seconds: float = 0.0
var measures: Measures
var errors: Array[String] = []

var _factory: FactorySystem
var _network: NetworkSystem
var _mistrust: MistrustSystem
var _blackout: BlackoutSystem
var _village: VillageSystem
var _union: UnionSystem
var _inspection: InspectionSystem
var _militia: MilitiaSystem
var _offensive: OffensiveSystem
var _orders: OrderSystem
var _upgrades: UpgradeSystem
var _works: WorksSystem
var _stats: ProductionStats
# Livraisons déjà faites à l'ouverture du chapitre.
var _delivered_before: Dictionary = {}
var _shared_before: Dictionary = {}
var _orders_before: int = 0
var _entries: Dictionary[StringName, StoryEntry] = {}
var _messages: Array[Objective] = []
# Journaux déjà annoncés : une coupure de courant ne les annonce pas une deuxième fois.
var _announced_journals: Dictionary[StringName, bool] = {}
# Fins possibles, de la méfiance la plus basse à la plus haute : [identifiant, méfiance maximale].
var _endings: Array[Array] = []
var _index: int = 0
# Voir Measures.
var _sources: Dictionary[StringName, Callable] = {
	&"always": func(_item: StringName) -> float: return 1.0,
	&"linked": _count_linked,
	&"delivered": func(item: StringName) -> float: return _factory.delivered.get(item, 0),
	&"shared": func(item: StringName) -> float: return _factory.shared.get(item, 0),
	&"delivered_here": func(item: StringName) -> float: return _factory.delivered.get(item, 0) - _delivered_before.get(String(item), 0.0),
	&"shared_here": func(item: StringName) -> float: return _factory.shared.get(item, 0) - _shared_before.get(String(item), 0.0),
	&"houses": func(_item: StringName) -> float: return _village.count_served(),
	&"outages": func(_item: StringName) -> float: return _village.outages,
	&"agreement": func(_item: StringName) -> float: return float(_union.is_signed),
	&"broken_agreements": func(_item: StringName) -> float: return _union.broken_agreements,
	&"strikes": func(_item: StringName) -> float: return _union.strikes,
	&"inspections": func(_item: StringName) -> float: return _inspection.passed,
	&"honest_streak": func(_item: StringName) -> float: return _inspection.streak,
	&"engineers_trust": func(_item: StringName) -> float: return _inspection.trust,
	&"forged_reports": func(_item: StringName) -> float: return _inspection.forged,
	&"exposed_reports": func(_item: StringName) -> float: return _inspection.exposed,
	&"failed_inspections": func(_item: StringName) -> float: return _inspection.failed,
	&"assaults": func(_item: StringName) -> float: return _militia.assaults,
	&"quiet_shifts": func(_item: StringName) -> float: return _militia.quiet_shifts,
	&"shifts": func(_item: StringName) -> float: return _militia.count_shifts(),
	&"shots": func(_item: StringName) -> float: return _militia.shots,
	&"orders": func(_item: StringName) -> float: return _orders.kept,
	&"orders_here": func(_item: StringName) -> float: return _orders.kept - _orders_before,
	&"surplus": func(_item: StringName) -> float: return _factory.accounts.surplus,
	&"order_streak": func(_item: StringName) -> float: return _orders.streak,
	&"works": func(item: StringName) -> float: return _works.count_stages(item),
	&"rate": func(item: StringName) -> float: return _stats.get_delivered(item),
	&"journals": func(_item: StringName) -> float: return unlocked.filter(func(entry: StoryEntry) -> bool: return entry.type == StoryEntry.JOURNAL).size(),
	&"upgrades": func(_item: StringName) -> float: return _upgrades.owned.size(),
	WAVES: func(_item: StringName) -> float: return _offensive.repelled,
	DECISION: func(_item: StringName) -> float: return float(decision != &""),
	&"journal": func(item: StringName) -> float: return float(unlocked.any(func(entry: StoryEntry) -> bool: return entry.id == item)),
	&"humans": func(_item: StringName) -> float: return _factory.count_operators(Building.HUMAN),
	&"robots": func(_item: StringName) -> float: return _factory.count_operators(Building.ROBOT),
	&"all_robots": _count_robots_if_alone,
	&"energy": func(_item: StringName) -> float: return _network.energy_produced,
	&"mistrust": func(_item: StringName) -> float: return _mistrust.value,
	&"cut_cables": func(_item: StringName) -> float: return _network.count_cut_links(),
	&"wrecks": func(_item: StringName) -> float: return _factory.count_wrecks(),
	&"blackout": func(_item: StringName) -> float: return float(_blackout.is_dark),
	&"core_down": func(_item: StringName) -> float: return float(not _network.is_core_enabled()),
}


## `chapters` : les chapitres jusqu'à celui en cours. Des précédents restent les textes et les journaux à retrouver.
func _init(factory: FactorySystem, network: NetworkSystem, mistrust: MistrustSystem, blackout: BlackoutSystem,
		village: VillageSystem, union: UnionSystem, inspection: InspectionSystem, militia: MilitiaSystem, offensive: OffensiveSystem,
		orders: OrderSystem, upgrades: UpgradeSystem, works: WorksSystem, stats: ProductionStats, chapters: Array[Chapter]) -> void:
	_factory = factory
	_network = network
	_mistrust = mistrust
	_blackout = blackout
	_village = village
	_union = union
	_inspection = inspection
	_militia = militia
	_offensive = offensive
	_orders = orders
	_upgrades = upgrades
	_works = works
	_stats = stats
	measures = Measures.new(factory, _sources)
	var values: Dictionary = {}
	var texts: Dictionary = {}
	for chapter: Chapter in chapters:
		values = JsonFile.load_dictionary(chapter.story_path, SCHEMA, errors)
		texts = JsonFile.load_dictionary(chapter.texts_path, TEXT_SCHEMA, errors)
		if not errors.is_empty():
			return
		_read_entries(values, texts)
		_read_journals(values)
	_read(values, texts)
	if errors.is_empty():
		_lock_buildings(values["start_unlocked"])


func step(tick: int, tick_duration: float) -> void:
	if tick % CHECK_PERIOD_TICKS != 0:
		return
	for message: Objective in _messages.duplicate():
		if _measure(message) >= message.amount:
			_messages.erase(message)
			_unlock(message.id)
	_reach_journals()
	var objective: Objective = get_objective()
	if objective != null and _is_reached(objective, CHECK_PERIOD_TICKS * tick_duration):
		_complete(objective, tick)


## Objectif en cours, ou null une fois l'acte terminé.
func get_objective() -> Objective:
	return objectives[_index] if _index < objectives.size() else null


## Avancement de l'objectif en cours, de 0 à sa quantité.
func get_progress() -> float:
	var objective: Objective = get_objective()
	return 0.0 if objective == null else clampf(_measure(objective), 0.0, objective.amount)


## Secondes pendant lesquelles l'objectif en cours doit encore être tenu. Zéro s'il suffit de l'atteindre.
func get_hold_left() -> float:
	var objective: Objective = get_objective()
	return 0.0 if objective == null else maxf(objective.hold_seconds - held_seconds, 0.0)


func is_finished() -> bool:
	return get_objective() == null


## Ouvre un journal. Renvoie false si le réseau ne l'atteint pas, ou s'il est déjà lu.
func open_journal(id: StringName) -> bool:
	if not reached_journals.has(id):
		return false
	reached_journals.erase(id)
	hidden_journals.erase(id)
	_unlock(id)
	return true


## Vrai quand le joueur doit choisir sa fin.
func is_choosing() -> bool:
	return get_objective() != null and get_objective().goal == DECISION and decision == &""


func is_available(choice: StoryChoice) -> bool:
	return measures.are_met(choice.conditions)


## Choisit la fin. Renvoie false si ce n'est pas le moment, ou si ses conditions ne sont pas remplies.
func choose(id: StringName) -> bool:
	for choice: StoryChoice in choices:
		if choice.id == id and is_choosing() and is_available(choice):
			decision = id
			return true
	return false


## Revient juste avant le choix, pour voir une autre fin. Celle déjà lue reste en mémoire.
func reconsider() -> bool:
	if not is_finished() or decision == &"":
		return false
	decision = &""
	_index -= 1
	return true


# --- Déroulement ---

# Un creux ne fait pas tout recommencer : le temps tenu redescend aussi vite qu'il était monté.
func _is_reached(objective: Objective, seconds: float) -> bool:
	var is_enough: bool = _measure(objective) >= objective.amount
	if objective.hold_seconds <= 0.0:
		return is_enough
	held_seconds = maxf(held_seconds + (seconds if is_enough else -seconds), 0.0)
	return held_seconds >= objective.hold_seconds


func _complete(objective: Objective, tick: int) -> void:
	completed_ticks[objective.id] = tick
	for type_id: StringName in objective.unlocks:
		_factory.locked.erase(type_id)
	_index += 1
	held_seconds = 0.0
	if objective.goal == WAVES:
		_offensive.stop()
	if not is_finished() and get_objective().goal == WAVES:
		_offensive.start()
	if is_finished():
		_unlock(_choose_ending())
	elif _entries.has(objective.id):
		_unlock(objective.id)
	Events.objective_completed.emit(objective.id)


func _unlock(id: StringName) -> void:
	var entry: StoryEntry = _entries[id]
	# Une fin peut être revue : elle repasse en dernier, sans doublon.
	unlocked.erase(entry)
	unlocked.append(entry)
	Events.story_entry_unlocked.emit(id, entry.type)


func _choose_ending() -> StringName:
	if decision != &"":
		return decision
	for ending: Array in _endings:
		if _mistrust.value < ending[1]:
			return ending[0]
	return _endings.back()[0]


func _reach_journals() -> void:
	reached_journals.clear()
	for id: StringName in hidden_journals:
		if not _is_near_network(hidden_journals[id]):
			continue
		reached_journals[id] = hidden_journals[id]
		if not _announced_journals.has(id):
			_announced_journals[id] = true
			Events.journal_reached.emit(id)


# Un bâtiment relié au noyau, à portée. Le noyau seul ne compte pas.
func _is_near_network(cell: Vector2) -> bool:
	for building: Building in _factory.buildings.values():
		var is_near: bool = cell.distance_to(building.cell) <= journal_range
		if is_near and building.type.id != NetworkSystem.CORE and _network.is_online(building):
			return true
	return false


# --- Mesures ---

func _measure(objective: Objective) -> float:
	return measures.read(objective.goal, objective.item)


func _count_linked(type_id: StringName) -> float:
	return _factory.buildings.values().filter(func(building: Building) -> bool:
		return building.type.id == type_id and not building.is_broken() and _network.is_online(building)).size()


func _count_robots_if_alone(_item: StringName) -> float:
	return 0 if _factory.count_operators(Building.HUMAN) > 0 else _factory.count_operators(Building.ROBOT)


# --- Sauvegarde ---

func save_state() -> Dictionary:
	return {
		"objective": _index,
		"unlocked": unlocked.map(func(entry: StoryEntry) -> String: return entry.id),
		"delivered_before": _delivered_before,
		"shared_before": _shared_before,
		"decision": decision,
		"completed_ticks": completed_ticks,
		"orders_before": _orders_before,
		"held_seconds": held_seconds,
	}


func load_state(values: Dictionary, load_errors: Array[String]) -> void:
	_index = int(values["objective"])
	_delivered_before = values["delivered_before"]
	_shared_before = values["shared_before"]
	_orders_before = maxi(int(values["orders_before"]), 0)
	held_seconds = maxf(values["held_seconds"], 0.0)
	decision = StringName(values["decision"])
	for id: String in values["completed_ticks"]:
		completed_ticks[StringName(id)] = int(values["completed_ticks"][id])
	if _index < 0 or _index > objectives.size():
		load_errors.append("objectif inconnu")
		return
	for i: int in _index:
		for type_id: StringName in objectives[i].unlocks:
			_factory.locked.erase(type_id)
	for id: String in values["unlocked"]:
		if not _entries.has(StringName(id)):
			load_errors.append("texte inconnu : %s" % id)
			return
		unlocked.append(_entries[StringName(id)])
		hidden_journals.erase(StringName(id))
		_messages = _messages.filter(func(message: Objective) -> bool: return message.id != StringName(id))


# --- Lecture des fichiers ---

func _read_entries(values: Dictionary, texts: Dictionary) -> void:
	for id: String in texts["entries"]:
		var entry: StoryEntry = StoryEntry.new()
		entry.id = StringName(id)
		entry.type = StoryEntry.MESSAGE
		entry.title = texts["entries"][id]["title"]
		entry.text = texts["entries"][id]["text"]
		_entries[entry.id] = entry
	for key: String in ["messages", "journals", "endings", "choices"]:
		var type: StringName = ENTRY_TYPES[key]
		for source: Dictionary in values[key]:
			_set_entry_type(source["id"], type)


func _read_journals(values: Dictionary) -> void:
	for source: Dictionary in values["journals"]:
		hidden_journals[StringName(source["id"])] = JsonFile.to_cell(source["cell"])
		if not _factory.zone.contains(JsonFile.to_cell(source["cell"])):
			errors.append("story.json : journal « %s » hors de la zone" % source["id"])


func _read(values: Dictionary, texts: Dictionary) -> void:
	for source: Dictionary in values["objectives"]:
		var objective: Objective = _read_condition(source)
		objective.hold_seconds = source.get("hold_seconds", 0.0)
		for type_id: String in source["unlocks"]:
			objective.unlocks.append(StringName(type_id))
			_check_building(type_id)
		if texts["objectives"].has(source["id"]):
			objective.title = texts["objectives"][source["id"]]["title"]
			objective.hint = texts["objectives"][source["id"]]["hint"]
		else:
			errors.append("narration : objectif « %s » sans texte" % source["id"])
		objectives.append(objective)
	for source: Dictionary in values["messages"]:
		_messages.append(_read_condition(source))
	for source: Dictionary in values["endings"]:
		_endings.append([StringName(source["id"]), source["below"]])
	for source: Dictionary in values["choices"]:
		choices.append(_read_choice(source, texts))
	journal_range = values["journal_range"]
	if objectives.is_empty() or (_endings.is_empty() and choices.is_empty()):
		errors.append("story.json : il faut au moins un objectif et une fin")


func _read_choice(source: Dictionary, texts: Dictionary) -> StoryChoice:
	var choice: StoryChoice = StoryChoice.new()
	choice.id = StringName(source["id"])
	choice.is_secret = source["is_secret"]
	choice.conditions.assign(source["conditions"])
	errors.append_array(measures.check(choice.conditions))
	if texts["choices"].has(source["id"]):
		choice.title = texts["choices"][source["id"]]["title"]
		choice.hint = texts["choices"][source["id"]]["hint"]
	else:
		errors.append("narration : choix « %s » sans texte" % source["id"])
	return choice


func _read_condition(source: Dictionary) -> Objective:
	var objective: Objective = Objective.new()
	objective.id = StringName(source["id"])
	objective.goal = StringName(source["goal"])
	objective.item = StringName(source["item"])
	objective.amount = source["amount"]
	if not measures.has(objective.goal):
		errors.append("story.json : mesure inconnue « %s »" % objective.goal)
	if objective.goal == &"linked":
		_check_building(objective.item)
	if objective.goal in [&"delivered", &"shared", &"delivered_here", &"shared_here", &"rate"] and not _factory.catalog.prices.has(objective.item):
		errors.append("story.json : ressource inconnue « %s »" % objective.item)
	return objective


func _check_building(type_id: String) -> void:
	if not _factory.catalog.types.has(StringName(type_id)):
		errors.append("story.json : bâtiment inconnu « %s »" % type_id)


func _set_entry_type(id: String, type: StringName) -> void:
	if _entries.has(StringName(id)):
		_entries[StringName(id)].type = type
	else:
		errors.append("narration : « %s » n'a pas de texte" % id)


func _lock_buildings(start_unlocked: Array) -> void:
	for type: BuildingType in _factory.catalog.types.values():
		if type.buildable and not start_unlocked.has(String(type.id)):
			_factory.locked[type.id] = true
