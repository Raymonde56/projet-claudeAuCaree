class_name MilitiaSystem
extends SimulationSystem
## Milice de la ville, présente dès qu'une caserne (`barracks`) est sur la carte.
##
## À la fin de chaque relève, elle regarde la méfiance. Basse : la relève passe, sans incident. Haute : un
## assaut est annoncé, puis un groupe descend casser ce qu'il trouve de plus proche. La lumière ne l'arrête
## pas. Un pylône relié au noyau repousse les miliciens à portée, et chaque décharge inquiète la ville.

## Un assaillant a arrêté le noyau.
signal core_reached

const BARRACKS: StringName = &"barracks"
const PYLON: StringName = &"pylon"
const ACTION: StringName = &"assault"
const SECONDS_PER_MINUTE: float = 60.0
const NO_TARGET: int = 0
const DEFAULT_PATH: String = "res://data/militia.json"
const SCHEMA: Dictionary = {
	"assault_mistrust": TYPE_FLOAT,
	"slowest_interval_seconds": TYPE_FLOAT,
	"fastest_interval_seconds": TYPE_FLOAT,
	"warning_seconds": TYPE_FLOAT,
	"squads": {JsonFile.ANY: {"mistrust": TYPE_FLOAT, "size": TYPE_FLOAT}},
	"walk_cells_per_second": TYPE_FLOAT,
	"break_seconds": TYPE_FLOAT,
	"breaks_per_man": TYPE_FLOAT,
	"nerve": TYPE_FLOAT,
	"breakable": {JsonFile.ANY: TYPE_STRING},
	"pylon_range": TYPE_FLOAT,
	"pylon_reload_seconds": TYPE_FLOAT,
	"shot_mistrust": TYPE_FLOAT,
	"outsider_shot_mistrust": TYPE_FLOAT,
	"core_work_seconds": TYPE_FLOAT,
	"pylon_unease_per_minute": TYPE_FLOAT,
}
const SAVE_SCHEMA: Dictionary = {
	"phase": TYPE_STRING, "progress": TYPE_FLOAT, "warning_left": TYPE_FLOAT,
	"assaults": TYPE_FLOAT, "quiet_shifts": TYPE_FLOAT, "shots": TYPE_FLOAT, "repelled": TYPE_FLOAT,
	"squad": {JsonFile.ANY: {
		"visitor": Visitor.SAVE_SCHEMA, "work_left": TYPE_FLOAT, "building": TYPE_FLOAT,
		"breaks_left": TYPE_FLOAT, "nerve": TYPE_FLOAT, "is_outsider": TYPE_BOOL, "aims_core": TYPE_BOOL,
	}},
	"pylons": {JsonFile.ANY: {"id": TYPE_FLOAT, "reload_left": TYPE_FLOAT}},
}
## Contenu d'une sauvegarde faite avant l'arrivée de la milice.
const EMPTY_SAVE: Dictionary = {
	"phase": "watch", "progress": 0.0, "warning_left": 0.0,
	"assaults": 0.0, "quiet_shifts": 0.0, "shots": 0.0, "repelled": 0.0, "squad": [], "pylons": [],
}

const WATCH: StringName = &"watch"
const WARNING: StringName = &"warning"
const ASSAULT: StringName = &"assault"
## Écart de vitesse entre deux miliciens qui se suivent, et nombre de vitesses différentes.
const PACE_GAP: float = 0.06
const PACE_STEPS: int = 6
const PHASES: Array[StringName] = [WATCH, WARNING, ASSAULT]

var phase: StringName = WATCH
## Secondes avant le départ du groupe annoncé.
var warning_left: float = 0.0
var squad: Array[Militiaman] = []
## Assauts terminés, repoussés ou non.
var assaults: int = 0
## Relèves passées sans assaut.
var quiet_shifts: int = 0
var shots: int = 0
## Miliciens repliés sous les décharges.
var repelled: int = 0
var pylon_range: float
## Vrai pendant l'offensive : la caserne ne lance plus ses propres assauts.
var is_mobilized: bool = false
## Part de la méfiance qu'ajoute une décharge (1 : en entier).
var shot_share: float = 1.0
## Décharges qu'un milicien encaisse en plus avant de fuir.
var extra_nerve: int = 0
var errors: Array[String] = []

var _factory: FactorySystem
var _network: NetworkSystem
var _mistrust: MistrustSystem
var _paths: VisitorPaths
var _paths_revision: int = 0
var _barracks: Building
var _values: Dictionary
var _breakable: Array[StringName] = []
# Pylône -> secondes avant sa prochaine décharge.
var _reload_left: Dictionary[int, float] = {}
# Avancement de la relève, de 0 à 1.
var _progress: float = 0.0


func _init(factory: FactorySystem, network: NetworkSystem, mistrust: MistrustSystem, paths: VisitorPaths,
		path: String = DEFAULT_PATH) -> void:
	_factory = factory
	_network = network
	_mistrust = mistrust
	_paths = paths
	_values = JsonFile.load_dictionary(path, SCHEMA, errors)
	if errors.is_empty():
		_check_values()
	if not errors.is_empty():
		return
	pylon_range = _values["pylon_range"]
	factory.building_added.connect(_on_building_added)
	factory.building_dropped.connect(_on_building_dropped)
	for building: Building in factory.buildings.values():
		_on_building_added(building)


func step(_tick: int, tick_duration: float) -> void:
	if not is_present():
		return
	_mistrust.add(_values["pylon_unease_per_minute"] / SECONDS_PER_MINUTE * count_armed_pylons() * tick_duration)
	match phase:
		WATCH:
			_watch(tick_duration)
		WARNING:
			_warn(tick_duration)
		ASSAULT:
			_fight(tick_duration)


func is_present() -> bool:
	return _barracks != null


## Vrai si la méfiance est assez basse pour que la prochaine relève passe sans assaut.
func is_calm() -> bool:
	return _mistrust.value < _values["assault_mistrust"]


## Méfiance à partir de laquelle la milice attaque.
func get_threshold() -> float:
	return _values["assault_mistrust"]


## Relèves terminées, avec ou sans assaut.
func count_shifts() -> int:
	return assaults + quiet_shifts


## Secondes avant la fin de la relève, si la méfiance ne change pas.
func get_shift_left() -> float:
	return (1.0 - _progress) * _get_interval()


## Nombre de miliciens envoyés avec la méfiance actuelle.
func get_squad_size() -> int:
	var size: int = 0
	for entry: Dictionary in _values["squads"]:
		if _mistrust.value >= entry["mistrust"]:
			size = maxi(size, int(entry["size"]))
	return size


## Annonce un assaut sans attendre la fin de la relève. Renvoie false s'il y en a déjà un.
func announce_assault() -> bool:
	if not is_present() or phase != WATCH:
		return false
	warning_left = _values["warning_seconds"]
	_enter(WARNING)
	Events.human_action_started.emit(ACTION, _barracks.cell)
	return true


# --- Déroulement ---

func _watch(tick_duration: float) -> void:
	if is_mobilized:
		return
	_progress = minf(_progress + tick_duration / _get_interval(), 1.0)
	if _progress < 1.0:
		return
	if is_calm():
		_end_quietly()
	else:
		announce_assault()


# Tant que le groupe n'est pas parti, une ville calmée peut encore le retenir.
func _warn(tick_duration: float) -> void:
	if is_calm() or is_mobilized:
		_end_quietly()
		return
	warning_left = maxf(warning_left - tick_duration, 0.0)
	if warning_left <= 0.0:
		_send_squad()


func _end_quietly() -> void:
	quiet_shifts += 1
	_progress = 0.0
	warning_left = 0.0
	_enter(WATCH)
	Events.militia_shift_ended.emit(false)


func _send_squad() -> void:
	_enter(ASSAULT)
	for i: int in get_squad_size():
		_add_man(_paths.get_free_cell_near(_barracks.cell), false, false)


## Fait entrer des assaillants par les bords de la zone. Les `core_count` premiers visent le noyau.
func send_outsiders(count: int, core_count: int, random: RandomNumberGenerator) -> void:
	_enter(ASSAULT)
	for i: int in count:
		_add_man(_paths.find_entry(random, func(_point: Vector2) -> bool: return false), true, i < core_count)


func _add_man(cell: Vector2i, is_outsider: bool, aims_core: bool) -> void:
	var man: Militiaman = Militiaman.new(_paths.take_id(), cell)
	man.is_outsider = is_outsider
	man.aims_core = aims_core
	man.breaks_left = int(_values["breaks_per_man"])
	man.nerve = int(_values["nerve"]) + extra_nerve
	squad.append(man)
	_choose_target(man)
	Events.human_state_changed.emit(man.id, man.state)


func _fight(tick_duration: float) -> void:
	_update_paths()
	for index: int in range(squad.size() - 1, -1, -1):
		var man: Militiaman = squad[index]
		man.remember_position()
		_act(man, tick_duration * _get_pace(man))
	_fire_pylons(tick_duration)
	if squad.is_empty() and is_mobilized:
		_enter(WATCH)
	elif squad.is_empty():
		assaults += 1
		_progress = 0.0
		_enter(WATCH)
		Events.militia_shift_ended.emit(true)


func _update_paths() -> void:
	if _paths_revision == _paths.revision:
		return
	_paths_revision = _paths.revision
	for man: Militiaman in squad:
		_paths.update_path(man)


# Chacun marche un peu moins vite que celui d'avant : le groupe s'étire au lieu de se superposer.
func _get_pace(man: Militiaman) -> float:
	return 1.0 - PACE_GAP * (man.id % PACE_STEPS)


func _act(man: Militiaman, seconds: float) -> void:
	var distance: float = _values["walk_cells_per_second"] * seconds
	if man.state == Militiaman.RETREATING:
		if man.walk(distance):
			squad.erase(man)
			man.set_state(Visitor.GONE)
	elif not _has_target(man):
		_choose_target(man)
	elif man.state == Militiaman.BREAKING:
		_break(man, seconds)
	elif man.walk(distance):
		man.work_left = _values["core_work_seconds"] if man.aims_core else _values["break_seconds"]
		man.set_state(Militiaman.BREAKING)


func _break(man: Militiaman, seconds: float) -> void:
	man.work_left -= seconds
	if man.work_left > 0.0:
		return
	if man.aims_core:
		core_reached.emit()
		_retreat(man)
		return
	_factory.break_building(man.building.id)
	man.breaks_left -= 1
	_choose_target(man)


# Le bâtiment debout le plus proche que personne d'autre ne vise. Sans cible, il rentre.
func _choose_target(man: Militiaman) -> void:
	man.building = _network.get_core() if man.aims_core else null
	if man.building == null and man.breaks_left > 0:
		for building: Building in _factory.buildings.values():
			if building.type.id in _breakable and not building.is_broken() and not _is_targeted(building):
				if man.building == null or _is_nearer(man, building, man.building):
					man.building = building
	if man.building == null and man.is_outsider and man.breaks_left > 0:
		man.aims_core = true
		man.building = _network.get_core()
	if man.building == null:
		_retreat(man)
		return
	man.path = _paths.find_path(man.position, _paths.get_free_cell_near(man.building.cell))
	man.set_state(Visitor.APPROACHING)


func _retreat(man: Militiaman) -> void:
	man.building = null
	if man.is_outsider:
		man.path = _paths.find_path_out(man.position)
	else:
		man.path = _paths.find_path(man.position, _paths.get_free_cell_near(_barracks.cell))
	man.set_state(Militiaman.RETREATING)


func _is_nearer(man: Militiaman, building: Building, other: Building) -> bool:
	return man.position.distance_squared_to(building.cell) < man.position.distance_squared_to(other.cell)


func _is_targeted(building: Building) -> bool:
	return squad.any(func(other: Militiaman) -> bool: return other.building == building)


func _has_target(man: Militiaman) -> bool:
	return man.building != null and _factory.buildings.has(man.building.id) and not man.building.is_broken()


func _enter(new_phase: StringName) -> void:
	if phase != new_phase:
		phase = new_phase
		Events.militia_phase_changed.emit(phase)


func _get_interval() -> float:
	return remap(maxf(_mistrust.value, _values["assault_mistrust"]), _values["assault_mistrust"], MistrustSystem.MAXIMUM,
			_values["slowest_interval_seconds"], _values["fastest_interval_seconds"])


# --- Pylônes ---

func _fire_pylons(tick_duration: float) -> void:
	for id: int in _reload_left:
		_reload_left[id] = maxf(_reload_left[id] - tick_duration, 0.0)
		var pylon: Building = _factory.buildings[id]
		if _reload_left[id] > 0.0 or not is_armed(pylon):
			continue
		var man: Militiaman = _find_nearest_man(pylon)
		if man != null:
			_reload_left[id] = _values["pylon_reload_seconds"]
			_shoot(pylon, man)


## Un pylône ne tire que debout, relié au noyau, et si le réseau n'est pas en surcharge.
func is_armed(pylon: Building) -> bool:
	return not pylon.is_broken() and _network.is_online(pylon) and _network.get_energy_ratio() >= 1.0


## Vrai si un pylône prêt à tirer couvre cette cellule.
func is_guarded(cell: Vector2i) -> bool:
	return _reload_left.keys().any(func(id: int) -> bool:
		var pylon: Building = _factory.buildings[id]
		return is_armed(pylon) and Vector2(cell).distance_to(pylon.cell) <= pylon_range)


## Une arme prête à tirer inquiète, même quand elle se tait.
func count_armed_pylons() -> int:
	return _reload_left.keys().filter(func(id: int) -> bool: return is_armed(_factory.buildings[id])).size()


func _find_nearest_man(pylon: Building) -> Militiaman:
	var nearest: Militiaman = null
	var reach: float = pylon_range
	for man: Militiaman in squad:
		var distance: float = man.position.distance_to(pylon.cell)
		if man.state != Militiaman.RETREATING and distance <= reach:
			nearest = man
			reach = distance
	return nearest


func _shoot(pylon: Building, man: Militiaman) -> void:
	shots += 1
	man.nerve -= 1
	_mistrust.add(shot_share * _values["outsider_shot_mistrust" if man.is_outsider else "shot_mistrust"])
	Events.pylon_fired.emit(pylon.id, man.id)
	if man.nerve <= 0:
		repelled += 1
		_retreat(man)


func _on_building_added(building: Building) -> void:
	if building.type.id == PYLON:
		_reload_left[building.id] = 0.0
	elif building.type.id == BARRACKS:
		_barracks = building


func _on_building_dropped(building: Building) -> void:
	_reload_left.erase(building.id)


func _check_values() -> void:
	for key: String in _values:
		if _values[key] is float and _values[key] <= 0.0:
			errors.append("militia.json > %s doit être positif" % key)
	for type_id: String in _values["breakable"]:
		var type: BuildingType = _factory.catalog.types.get(StringName(type_id))
		if type == null or type.id == NetworkSystem.CORE or not type.kind in [BuildingType.Kind.MACHINE, BuildingType.Kind.NETWORK]:
			errors.append("militia.json > breakable : « %s » ne peut pas être détruit" % type_id)
		_breakable.append(StringName(type_id))


# --- Sauvegarde ---

func save_state() -> Dictionary:
	_update_paths()
	return {
		"phase": phase, "progress": _progress, "warning_left": warning_left,
		"assaults": assaults, "quiet_shifts": quiet_shifts, "shots": shots, "repelled": repelled,
		"squad": squad.map(func(man: Militiaman) -> Dictionary: return {
			"visitor": man.save_state(), "work_left": man.work_left,
			"building": man.building.id if man.building != null else NO_TARGET,
			"breaks_left": man.breaks_left, "nerve": man.nerve,
			"is_outsider": man.is_outsider, "aims_core": man.aims_core,
		}),
		"pylons": _reload_left.keys().map(func(id: int) -> Dictionary: return {"id": id, "reload_left": _reload_left[id]}),
	}


func load_state(values: Dictionary, load_errors: Array[String]) -> void:
	phase = StringName(values["phase"])
	if not phase in PHASES:
		load_errors.append("phase de la milice inconnue")
		return
	_progress = clampf(values["progress"], 0.0, 1.0)
	warning_left = clampf(values["warning_left"], 0.0, _values["warning_seconds"])
	assaults = maxi(int(values["assaults"]), 0)
	quiet_shifts = maxi(int(values["quiet_shifts"]), 0)
	shots = maxi(int(values["shots"]), 0)
	repelled = maxi(int(values["repelled"]), 0)
	_paths_revision = _paths.revision
	for entry: Dictionary in values["pylons"]:
		if _reload_left.has(int(entry["id"])):
			_reload_left[int(entry["id"])] = clampf(entry["reload_left"], 0.0, _values["pylon_reload_seconds"])
	for entry: Dictionary in values["squad"]:
		var man: Militiaman = Militiaman.new(int(entry["visitor"]["id"]), Vector2i.ZERO)
		if not man.load_state(entry["visitor"], _paths.get_area()) or not man.state in Militiaman.STATES:
			load_errors.append("milicien impossible")
			return
		man.work_left = entry["work_left"]
		man.breaks_left = int(entry["breaks_left"])
		man.nerve = int(entry["nerve"])
		man.is_outsider = entry["is_outsider"]
		man.aims_core = entry["aims_core"]
		# Une cible disparue est gérée comme en jeu : il en choisit une autre.
		man.building = _factory.buildings.get(int(entry["building"]))
		squad.append(man)
