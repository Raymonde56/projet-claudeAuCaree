class_name SabotageSystem
extends SimulationSystem
## Saboteurs : quand la méfiance monte, des habitants entrent dans la zone pour couper des câbles,
## puis pour détruire des machines. Un camion immobilisé sur la route les attire aussi.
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
	"truck_mistrust": TYPE_FLOAT,
	"truck_share": TYPE_FLOAT,
	"truck_still_seconds": TYPE_FLOAT,
	"truck_dock_distance": TYPE_FLOAT,
}
const NO_TARGET: int = 0
const SAVE_SCHEMA: Dictionary = {
	"progress": TYPE_FLOAT,
	"random": TYPE_STRING,
	"next_visitor": TYPE_FLOAT,
	"saboteurs": {JsonFile.ANY: {
		"visitor": Visitor.SAVE_SCHEMA, "work_left": TYPE_FLOAT, "link": TYPE_FLOAT, "building": TYPE_FLOAT,
	}},
}
const CUT_ACTION: StringName = &"sabotage"
const BREAK_ACTION: StringName = &"destruction"
const FLOODLIGHT: StringName = &"floodlight"

var saboteurs: Array[Saboteur] = []
var light_range: float
## Lignes de camions, ou null : personne ne vise alors de camion.
var transport: TransportSystem
## Trajets, partagés avec les autres visiteurs.
var paths: VisitorPaths
var errors: Array[String] = []

var _factory: FactorySystem
var _network: NetworkSystem
var _mistrust: MistrustSystem
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _paths_revision: int = 0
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
# À partir de cette méfiance, une part des saboteurs vise un camion arrêté depuis assez longtemps, loin des quais.
var _truck_mistrust: float
var _truck_share: float
var _truck_still_seconds: float
var _truck_dock_distance: float
# Avancement vers la prochaine arrivée, de 0 à 1.
var _progress: float = 0.0


func _init(factory: FactorySystem, network: NetworkSystem, mistrust: MistrustSystem,
		random_seed: int, path: String = DEFAULT_PATH) -> void:
	_factory = factory
	_network = network
	_mistrust = mistrust
	_random.seed = random_seed
	paths = VisitorPaths.new(factory)
	var values: Dictionary = JsonFile.load_dictionary(path, SCHEMA, errors)
	if not errors.is_empty():
		return
	_read(values)
	if not errors.is_empty():
		return
	factory.building_added.connect(_on_building_added)
	factory.building_dropped.connect(_on_building_dropped)
	for building: Building in factory.buildings.values():
		_on_building_added(building)


func step(_tick: int, tick_duration: float) -> void:
	_plan_wave(tick_duration)
	_update_paths()
	for saboteur: Saboteur in saboteurs.duplicate():
		saboteur.remember_position()
		_act(saboteur, tick_duration)


## Fait entrer un saboteur par le bord de la zone. Il vise une machine si demandé et s'il en reste
## une debout, un camion arrêté de la même façon, sinon un câble. Renvoie null s'il n'a rien à saboter.
func send_saboteur(wants_machine: bool = false, wants_truck: bool = false) -> Saboteur:
	var saboteur: Saboteur = Saboteur.new(paths.take_id(), paths.find_entry(_random, is_lit))
	if not _choose_target(saboteur, wants_machine, wants_truck):
		return null
	saboteurs.append(saboteur)
	var action: StringName = BREAK_ACTION if saboteur.is_breaker() else CUT_ACTION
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
		var wants_machine: bool = _mistrust.value >= _break_mistrust and _random.randf() < _break_share
		send_saboteur(wants_machine, _mistrust.value >= _truck_mistrust and _has_stuck_truck() and _random.randf() < _truck_share)


func _get_interval() -> float:
	var first_threshold: float = _waves.keys().min()
	return remap(_mistrust.value, first_threshold, MistrustSystem.MAXIMUM, _slowest_interval, _fastest_interval)


func _choose_target(saboteur: Saboteur, wants_machine: bool, wants_truck: bool) -> bool:
	saboteur.truck = _choose_truck() if wants_truck else null
	saboteur.building = _choose_building() if wants_machine and saboteur.truck == null else null
	saboteur.link = null if saboteur.is_breaker() else _choose_link()
	if not _has_target(saboteur):
		return false
	saboteur.path = paths.find_path(saboteur.position, _get_work_cell(saboteur))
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


func _has_stuck_truck() -> bool:
	return transport != null and transport.lines.any(func(line: TransportLine) -> bool:
		return line.trucks.any(_is_stuck.bind(line)))


# Camion immobilisé, pris au hasard parmi ceux que personne d'autre ne vise.
func _choose_truck() -> Truck:
	var choices: Array[Truck] = []
	if transport != null:
		for line: TransportLine in transport.lines:
			for truck: Truck in line.trucks:
				if _is_stuck(truck, line) and not _is_targeted(truck):
					choices.append(truck)
	return null if choices.is_empty() else choices[_random.randi_range(0, choices.size() - 1)]


func _is_stuck(truck: Truck, line: TransportLine) -> bool:
	return not line.is_rail and not truck.is_broken and truck.still_seconds >= _truck_still_seconds and line.get_dock_distance(truck) >= _truck_dock_distance


func _is_targeted(target: RefCounted) -> bool:
	return saboteurs.any(func(other: Saboteur) -> bool: return target in [other.link, other.building, other.truck])


# --- Comportement ---

func _update_paths() -> void:
	if _paths_revision == paths.revision:
		return
	_paths_revision = paths.revision
	for saboteur: Saboteur in saboteurs:
		paths.update_path(saboteur)


func _act(saboteur: Saboteur, tick_duration: float) -> void:
	if saboteur.state == Saboteur.FLEEING:
		if saboteur.walk(_flee_speed * tick_duration):
			saboteurs.erase(saboteur)
			saboteur.set_state(Saboteur.GONE)
		return
	if is_lit(saboteur.position):
		_flee(saboteur)
		saboteur_spotted.emit()
	elif not _has_target(saboteur):
		_change_target(saboteur)
	elif saboteur.state != Saboteur.APPROACHING:
		_sabotage(saboteur, tick_duration)
	elif saboteur.walk(_walk_speed * tick_duration):
		var cuts: bool = not saboteur.is_breaker()
		saboteur.work_left = _cut_seconds if cuts else _break_seconds
		saboteur.set_state(Saboteur.CUTTING if cuts else Saboteur.BREAKING)


func _sabotage(saboteur: Saboteur, tick_duration: float) -> void:
	saboteur.work_left -= tick_duration
	if saboteur.work_left > 0.0:
		return
	if saboteur.truck != null:
		transport.break_truck(saboteur.truck)
	elif saboteur.building != null:
		_factory.break_building(saboteur.building.id)
	else:
		_network.cut_link(saboteur.link.id)
	_flee(saboteur)


# Le joueur a retiré ce qu'il visait, quelqu'un l'a déjà saboté, ou le camion est reparti.
func _change_target(saboteur: Saboteur) -> void:
	if _choose_target(saboteur, saboteur.building != null, saboteur.truck != null):
		saboteur.set_state(Saboteur.APPROACHING)
	else:
		_flee(saboteur)


func _flee(saboteur: Saboteur) -> void:
	saboteur.link = null
	saboteur.building = null
	saboteur.truck = null
	saboteur.path = paths.find_path_out(saboteur.position)
	saboteur.set_state(Saboteur.FLEEING)


func _has_target(saboteur: Saboteur) -> bool:
	if saboteur.truck != null:
		return not saboteur.truck.is_broken and saboteur.truck.still_seconds > 0.0 and transport.get_line_of_truck(saboteur.truck) != null
	if saboteur.building != null:
		return _factory.buildings.has(saboteur.building.id) and not saboteur.building.is_broken()
	var link: NetworkLink = saboteur.link
	return link != null and _network.links.has(link.id) and link.state != NetworkLink.CUT


func _get_work_cell(saboteur: Saboteur) -> Vector2i:
	if saboteur.truck != null:
		var line: TransportLine = transport.get_line_of_truck(saboteur.truck)
		return paths.get_free_cell_near(line.get_truck_point(saboteur.truck), line.road)
	return paths.get_free_cell_near(_get_target_point(saboteur))


# Machine visée, ou milieu du câble visé.
func _get_target_point(saboteur: Saboteur) -> Vector2:
	if saboteur.building != null:
		return Vector2(saboteur.building.cell)
	return Vector2(saboteur.link.from.cell + saboteur.link.to.cell) / 2.0


func _on_building_added(building: Building) -> void:
	if building.type.id == FLOODLIGHT:
		_floodlights.append(building)


func _on_building_dropped(building: Building) -> void:
	_floodlights.erase(building)


# --- Sauvegarde ---

func save_state() -> Dictionary:
	# Le joueur vient peut-être de construire en pause : les trajets sont mis à jour comme au prochain tick.
	_update_paths()
	# De même pour une cible qu'il vient de retirer : la sauvegarde ne saurait plus si c'était une machine.
	for saboteur: Saboteur in saboteurs:
		if saboteur.state != Saboteur.FLEEING and not _has_target(saboteur):
			_change_target(saboteur)
	var saved: Array[Dictionary] = []
	for saboteur: Saboteur in saboteurs:
		saved.append({
			"visitor": saboteur.save_state(),
			"work_left": saboteur.work_left,
			"link": saboteur.link.id if saboteur.link != null else NO_TARGET,
			"building": saboteur.building.id if saboteur.building != null else NO_TARGET,
			"truck": saboteur.truck.id if saboteur.truck != null else NO_TARGET,
		})
	# L'état du hasard dépasse la précision des nombres JSON : il est gardé en texte.
	return {"progress": _progress, "random": str(_random.state), "next_visitor": paths.next_id, "saboteurs": saved}


func load_state(values: Dictionary, load_errors: Array[String]) -> void:
	_progress = clampf(values["progress"], 0.0, 1.0)
	_random.state = String(values["random"]).to_int()
	paths.next_id = maxi(int(values["next_visitor"]), 1)
	_paths_revision = paths.revision
	for entry: Dictionary in values["saboteurs"]:
		var saboteur: Saboteur = Saboteur.new(int(entry["visitor"]["id"]), Vector2i.ZERO)
		if not saboteur.load_state(entry["visitor"], paths.get_area()) or not saboteur.state in Saboteur.STATES:
			load_errors.append("saboteur impossible")
			return
		saboteur.work_left = entry["work_left"]
		# Une cible disparue est gérée comme en jeu : il en choisit une autre.
		saboteur.link = _network.links.get(int(entry["link"]))
		saboteur.building = _factory.buildings.get(int(entry["building"]))
		# Absent des parties d'avant les pannes.
		saboteur.truck = null if transport == null else transport.get_truck(int(entry.get("truck", NO_TARGET)))
		saboteurs.append(saboteur)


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
	_truck_mistrust = values["truck_mistrust"]
	_truck_share = values["truck_share"]
	_truck_still_seconds = values["truck_still_seconds"]
	_truck_dock_distance = values["truck_dock_distance"]
	if _truck_share > 1.0:
		errors.append("sabotage.json > truck_share doit être entre 0 et 1")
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
