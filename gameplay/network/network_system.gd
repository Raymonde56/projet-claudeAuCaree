class_name NetworkSystem
extends SimulationSystem
## Réseau de contrôle de l'IA : un graphe de câbles qui part du noyau.
##
## Une machine reliée au noyau tourne à la vitesse permise par l'énergie disponible. Isolée par une
## coupure, elle ralentit sans s'arrêter. Jamais reliée, elle ne fonctionne pas.

## Règles d'un type de bâtiment dans le réseau.
class NodeRules extends RefCounted:
	## Longueur maximale des câbles qui en partent, en cellules (0 : simple extrémité).
	var cable_range: float
	var max_links: int
	## Énergie produite si positive, consommée si négative.
	var energy: int


const DEFAULT_PATH: String = "res://data/network.json"
const CORE: StringName = &"core"
const NODE_SCHEMA: Dictionary = {"range": TYPE_FLOAT, "max_links": TYPE_FLOAT, "energy": TYPE_FLOAT}
const SCHEMA: Dictionary = {
	"cut_speed": TYPE_FLOAT,
	"repair_cost": TYPE_FLOAT,
	"robot_energy": TYPE_FLOAT,
	"nodes": {JsonFile.ANY: NODE_SCHEMA},
}

## Résultats de check_link().
const VALID: StringName = &"valid"
const NOT_A_NODE: StringName = &"not_a_node"
const NO_RELAY: StringName = &"no_relay"
const TOO_FAR: StringName = &"too_far"
const FULL: StringName = &"full"
const ALREADY_LINKED: StringName = &"already_linked"

var links: Dictionary[int, NetworkLink] = {}
## Énergie produite et consommée par la partie du réseau reliée au noyau.
var energy_produced: int = 0
var energy_used: int = 0
var repair_cost: int = 0
var errors: Array[String] = []

var _factory: FactorySystem
var _rules: Dictionary[StringName, NodeRules] = {}
var _cut_speed: float
var _robot_energy: int
var _links_by_building: Dictionary[int, Array] = {}
# Bâtiments actuellement reliés au noyau, et ceux qui l'ont déjà été (ensembles).
var _online: Dictionary[int, bool] = {}
var _was_online: Dictionary[int, bool] = {}
var _next_id: int = 1
var _changed: bool = true


func _init(factory: FactorySystem, path: String = DEFAULT_PATH) -> void:
	_factory = factory
	var values: Dictionary = JsonFile.load_dictionary(path, SCHEMA, errors)
	if not errors.is_empty():
		return
	_read(values)
	factory.building_added.connect(_on_building_added)
	factory.building_dropped.connect(_on_building_dropped)
	factory.worker_replaced.connect(_mark_changed)
	factory.worker_rehired.connect(_mark_changed)
	for building: Building in factory.buildings.values():
		_on_building_added(building)


func step(_tick: int, _tick_duration: float) -> void:
	update_network()


## Recalcule le réseau s'il a changé. Appelé à chaque tick, et par le rendu quand le jeu est en pause.
func update_network() -> void:
	if not _changed:
		return
	_changed = false
	_find_online()
	_measure_energy()
	_apply_states()


# --- Lecture ---

func is_node(type_id: StringName) -> bool:
	return _rules.has(type_id)


func get_range(type_id: StringName) -> float:
	return _rules[type_id].cable_range if is_node(type_id) else 0.0


func is_online(building: Building) -> bool:
	return _online.has(building.id)


func get_links(building: Building) -> Array[NetworkLink]:
	var result: Array[NetworkLink] = []
	result.assign(_links_by_building.get(building.id, []))
	return result


## Vitesse permise par l'énergie disponible (0 à 1).
func get_energy_ratio() -> float:
	return 1.0 if energy_used <= energy_produced else float(energy_produced) / energy_used


## Bâtiment auquel un nouveau bâtiment se brancherait ici : le plus proche du réseau actif,
## sinon le plus proche tout court. Null si rien n'est à portée.
func find_link_target(type_id: StringName, cell: Vector2i) -> Building:
	if not is_node(type_id):
		return null
	var best: Building = null
	for candidate: Building in _factory.buildings.values():
		if candidate.cell == cell or _check_types(type_id, cell, candidate) != VALID or _is_full(candidate):
			continue
		if best == null or _is_better_target(candidate, best, cell):
			best = candidate
	return best


## Dit si l'on peut tirer un câble entre deux bâtiments : VALID, ou la raison du refus.
func check_link(from: Building, to: Building) -> StringName:
	if from == to or not is_node(from.type.id) or not is_node(to.type.id):
		return NOT_A_NODE
	if find_link(from, to) != null:
		return ALREADY_LINKED
	var state: StringName = _check_types(from.type.id, from.cell, to)
	if state != VALID:
		return state
	return FULL if _is_full(from) or _is_full(to) else VALID


func find_link(from: Building, to: Building) -> NetworkLink:
	for link: NetworkLink in get_links(from):
		if link.get_other(from) == to:
			return link
	return null


# --- Câblage ---

func add_link(from: Building, to: Building) -> NetworkLink:
	if check_link(from, to) != VALID:
		return null
	var link: NetworkLink = NetworkLink.new()
	link.id = _next_id
	link.from = from
	link.to = to
	_next_id += 1
	links[link.id] = link
	for building: Building in [from, to]:
		_links_by_building.get_or_add(building.id, []).append(link)
	_mark_changed()
	Events.network_link_added.emit(link.id, from.id, to.id)
	return link


func remove_link(id: int) -> void:
	var link: NetworkLink = links.get(id)
	if link == null:
		return
	links.erase(id)
	for building: Building in [link.from, link.to]:
		_links_by_building[building.id].erase(link)
	_mark_changed()
	Events.network_link_removed.emit(id)


## Coupe un câble (sabotage). Il reste en place et peut être réparé.
func cut_link(id: int) -> void:
	var link: NetworkLink = links.get(id)
	if link != null and link.state != NetworkLink.CUT:
		_set_link_state(link, NetworkLink.CUT)
		_mark_changed()


## Répare un câble coupé. Renvoie false s'il est intact ou si les crédits manquent.
func repair_link(id: int) -> bool:
	var link: NetworkLink = links.get(id)
	if link == null or link.state != NetworkLink.CUT or not _factory.spend(repair_cost):
		return false
	_set_link_state(link, NetworkLink.SLOWED)
	_mark_changed()
	return true


func _on_building_added(building: Building) -> void:
	if not is_node(building.type.id):
		return
	var target: Building = find_link_target(building.type.id, building.cell)
	if target != null:
		add_link(building, target)
	if get_range(building.type.id) > 0.0:
		_adopt_orphans(building)
	_mark_changed()


func _on_building_dropped(building: Building) -> void:
	for link: NetworkLink in get_links(building):
		remove_link(link.id)
	_links_by_building.erase(building.id)
	_was_online.erase(building.id)


# Un nouveau relais se branche aux bâtiments à portée qui n'ont encore aucun câble.
func _adopt_orphans(relay: Building) -> void:
	for candidate: Building in _factory.buildings.values():
		if get_links(candidate).is_empty():
			add_link(relay, candidate)


func _check_types(type_id: StringName, cell: Vector2i, other: Building) -> StringName:
	if not is_node(other.type.id):
		return NOT_A_NODE
	var reach: float = maxf(get_range(type_id), get_range(other.type.id))
	if reach == 0.0:
		return NO_RELAY
	return VALID if Vector2(cell).distance_to(Vector2(other.cell)) <= reach else TOO_FAR


func _is_full(building: Building) -> bool:
	return get_links(building).size() >= _rules[building.type.id].max_links


func _is_better_target(candidate: Building, best: Building, cell: Vector2i) -> bool:
	if is_online(candidate) != is_online(best):
		return is_online(candidate)
	return candidate.cell.distance_squared_to(cell) < best.cell.distance_squared_to(cell)


func _mark_changed() -> void:
	_changed = true


# --- Calcul ---

func _find_online() -> void:
	_online.clear()
	var pending: Array[Building] = []
	for building: Building in _factory.buildings.values():
		if building.type.id == CORE:
			_online[building.id] = true
			pending.append(building)
	while not pending.is_empty():
		var building: Building = pending.pop_back()
		for link: NetworkLink in get_links(building):
			var other: Building = link.get_other(building)
			if link.state != NetworkLink.CUT and not _online.has(other.id):
				_online[other.id] = true
				pending.append(other)
	_was_online.merge(_online)


func _measure_energy() -> void:
	var produced: int = 0
	var used: int = 0
	for id: int in _online:
		var building: Building = _factory.buildings[id]
		var energy: int = _rules[building.type.id].energy
		if building.is_machine() and building.operator == Building.ROBOT:
			energy -= _robot_energy
		produced += maxi(energy, 0)
		used += maxi(-energy, 0)
	if produced != energy_produced or used != energy_used:
		energy_produced = produced
		energy_used = used
		Events.network_energy_changed.emit(produced, used)


func _apply_states() -> void:
	var ratio: float = get_energy_ratio()
	for link: NetworkLink in links.values():
		if link.state != NetworkLink.CUT:
			var active: bool = is_online(link.from) and ratio >= 1.0
			_set_link_state(link, NetworkLink.ACTIVE if active else NetworkLink.SLOWED)
	for building: Building in _factory.buildings.values():
		if is_node(building.type.id):
			_factory.set_network_speed(building, _get_speed(building, ratio))


func _get_speed(building: Building, ratio: float) -> float:
	if is_online(building):
		return ratio
	if _was_online.has(building.id) and not get_links(building).is_empty():
		return _cut_speed
	return 0.0


func _set_link_state(link: NetworkLink, state: StringName) -> void:
	if link.state != state:
		link.state = state
		Events.network_link_changed.emit(link.id, state)


func _read(values: Dictionary) -> void:
	_cut_speed = values["cut_speed"]
	repair_cost = int(values["repair_cost"])
	_robot_energy = int(values["robot_energy"])
	for type_id: String in values["nodes"]:
		var entry: Dictionary = values["nodes"][type_id]
		var rules: NodeRules = NodeRules.new()
		rules.cable_range = entry["range"]
		rules.max_links = int(entry["max_links"])
		rules.energy = int(entry["energy"])
		_rules[StringName(type_id)] = rules
