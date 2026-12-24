class_name NetworkSystem
extends SimulationSystem
## Réseau de contrôle de l'IA : un graphe de câbles qui part du noyau.
##
## Une machine reliée au noyau tourne à la vitesse permise par l'énergie disponible. Un câble
## coupé l'arrête jusqu'à la réparation. Un quartier éteint ou un noyau arrêté la laisse au ralenti.

## Règles d'un type de bâtiment dans le réseau.
class NodeRules extends RefCounted:
	## Longueur maximale des câbles qui en partent, en cellules (0 : simple extrémité).
	var cable_range: float
	var max_links: int
	## Énergie produite si positive, consommée si négative.
	var energy: int


const DEFAULT_PATH: String = "res://data/network.json"
const CORE: StringName = &"core"
const MAST: StringName = &"mast"
const NODE_SCHEMA: Dictionary = {"range": TYPE_FLOAT, "max_links": TYPE_FLOAT, "energy": TYPE_FLOAT}
const SCHEMA: Dictionary = {
	"cut_speed": TYPE_FLOAT,
	"dark_speed": TYPE_FLOAT,
	"repair_cost": TYPE_FLOAT,
	"robot_energy": TYPE_FLOAT,
	"mast_span": TYPE_FLOAT,
	"nodes": {JsonFile.ANY: NODE_SCHEMA},
}

const SAVE_SCHEMA: Dictionary = {
	"next_id": TYPE_FLOAT,
	"core_enabled": TYPE_BOOL,
	"was_online": {JsonFile.ANY: TYPE_FLOAT},
	"links": {JsonFile.ANY: {"id": TYPE_FLOAT, "from": TYPE_FLOAT, "to": TYPE_FLOAT, "state": TYPE_STRING}},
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
## Machines que des câbles coupés séparent du noyau, sans compter les épaves. Elles sont à l'arrêt.
var severed_machines: int = 0
var repair_cost: int = 0
## Longueur maximale d'un câble entre deux mâts haute tension, en cellules.
var mast_span: float
var errors: Array[String] = []

var _factory: FactorySystem
# Consommation (x) et production (y) comme si aucun câble n'était coupé ni aucun quartier éteint.
var _planned_energy: Vector2i = Vector2i.ZERO
var _rules: Dictionary[StringName, NodeRules] = {}
var _cut_speed: float
# Vitesse d'une machine encore câblée, mais privée de courant : quartier éteint ou noyau arrêté.
var _dark_speed: float
var _robot_energy: int
var _links_by_building: Dictionary[int, Array] = {}
# Bâtiments reliés au noyau -> nombre de câbles qui les en séparent.
var _online: Dictionary[int, int] = {}
# La même chose sans câble coupé ni quartier éteint : c'est la zone que le réseau attend de retrouver.
var _planned: Dictionary[int, int] = {}
# Bâtiments qu'une suite de câbles intacts relie au noyau, même si leur quartier est éteint.
var _cabled: Dictionary[int, int] = {}
# Bâtiments qui ont déjà été reliés au noyau (ensemble).
var _was_online: Dictionary[int, bool] = {}
# Faux quand un technicien a arrêté le noyau : plus rien n'est relié.
var _core_enabled: bool = true
# Quartier privé de courant (vide : aucun).
var _dark_area: Rect2i = Rect2i()
var _next_id: int = 1
var _changed: bool = true
# Bâtiments reliés par deux chemins. Calculé à la demande, vidé à chaque changement du réseau.
var _sheltered: Dictionary[int, bool] = {}


func _init(factory: FactorySystem, path: String = DEFAULT_PATH) -> void:
	_factory = factory
	var values: Dictionary = JsonFile.load_dictionary(path, SCHEMA, errors)
	if not errors.is_empty():
		return
	_read(values)
	_check_rules()
	if not errors.is_empty():
		return
	factory.building_added.connect(_on_building_added)
	factory.building_dropped.connect(_on_building_dropped)
	factory.worker_replaced.connect(_mark_changed)
	factory.worker_rehired.connect(_mark_changed)
	factory.building_condition_changed.connect(_mark_changed)
	for building: Building in factory.buildings.values():
		_on_building_added(building)


func step(_tick: int, _tick_duration: float) -> void:
	update_network()


## Recalcule le réseau s'il a changé. Appelé à chaque tick, et par le rendu quand le jeu est en pause.
func update_network() -> void:
	if not _changed:
		return
	_changed = false
	_sheltered.clear()
	_find_online()
	_measure_energy()
	_apply_states()


# --- Lecture ---

func is_node(type_id: StringName) -> bool:
	return _rules.has(type_id)


func get_range(type_id: StringName) -> float:
	return _rules[type_id].cable_range if is_node(type_id) else 0.0


## Allonge tous les câbles possibles, pour une amélioration du noyau.
func stretch_cables(factor: float) -> void:
	for rules: NodeRules in _rules.values():
		rules.cable_range *= factor
	mast_span *= factor


## Change l'énergie produite par tous les bâtiments d'un type, pour une amélioration du noyau.
func add_energy(type_id: StringName, amount: int) -> void:
	_rules[type_id].energy += amount
	_mark_changed()


## Fixe l'énergie produite par les bâtiments d'un type, pour la centrale des ingénieurs.
func set_energy(type_id: StringName, amount: int) -> void:
	if _rules[type_id].energy != amount:
		_rules[type_id].energy = amount
		_mark_changed()


func count_cut_links() -> int:
	return links.values().filter(func(link: NetworkLink) -> bool: return link.state == NetworkLink.CUT).size()


func is_online(building: Building) -> bool:
	return _online.has(building.id)


## Vitesse laissée à une machine coupée du noyau (0 à 1).
func get_cut_speed() -> float:
	return minf(_cut_speed, get_energy_ratio())


## Nombre de câbles entre un bâtiment et le noyau, ou -1 s'il n'est pas relié. Le courant va du plus
## petit au plus grand.
func get_distance_to_core(building: Building) -> int:
	return _online.get(building.id, -1)


func get_links(building: Building) -> Array[NetworkLink]:
	var result: Array[NetworkLink] = []
	result.assign(_links_by_building.get(building.id, []))
	return result


## Vrai si le dernier câble avant ce bâtiment part d'un relais que deux chemins relient au noyau : aucune coupure plus
## haut dans le réseau ne l'éteint à elle seule.
func is_sheltered(building: Building) -> bool:
	if not is_online(building):
		return false
	if _sheltered.is_empty():
		_sheltered = SecondPaths.find(self)
	return get_links(building).any(func(link: NetworkLink) -> bool:
		return link.state != NetworkLink.CUT and _sheltered.has(link.get_other(building).id))


func count_sheltered(type_id: StringName) -> int:
	return _factory.buildings.values().filter(func(building: Building) -> bool:
		return building.type.id == type_id and is_sheltered(building)).size()


## Énergie produite (positive) ou consommée (négative) par un bâtiment, son robot compris.
func get_energy(building: Building) -> int:
	if not is_node(building.type.id) or building.is_broken():
		return 0
	var energy: int = _rules[building.type.id].energy
	if building.is_machine() and building.operator == Building.ROBOT:
		energy -= _robot_energy
	return energy


## Vitesse permise par l'énergie disponible (0 à 1). Une coupure ne la fait jamais monter : sinon, dans un
## réseau en surcharge, perdre des machines ferait produire davantage.
func get_energy_ratio() -> float:
	return _to_ratio(get_energy_balance())


## Énergie consommée (x) et produite (y) qui fixent la vitesse du réseau : celles du réseau relié, ou celles
## du réseau sans ses coupures si elles sont plus tendues.
func get_energy_balance() -> Vector2i:
	var real: Vector2i = Vector2i(energy_used, energy_produced)
	return _planned_energy if _to_ratio(_planned_energy) < _to_ratio(real) else real


## Bâtiment auquel un nouveau bâtiment se brancherait ici : d'abord sur le réseau actif, puis un noyau ou
## un relais, puis le plus proche. Null si rien n'est à portée.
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


## Prive de courant les bâtiments de cette partie de la zone, sauf le noyau. Un rectangle vide rétablit tout.
func set_dark_area(area: Rect2i) -> void:
	if _dark_area != area:
		_dark_area = area
		_mark_changed()


## Arrête ou relance le noyau. Arrêté, il laisse tout le réseau au ralenti.
func set_core_enabled(enabled: bool) -> void:
	if _core_enabled != enabled:
		_core_enabled = enabled
		_mark_changed()
		Events.core_state_changed.emit(enabled)


func is_core_enabled() -> bool:
	return _core_enabled


func get_core() -> Building:
	for building: Building in _factory.buildings.values():
		if building.type.id == CORE:
			return building
	return null


## Vrai si des câbles intacts mènent au noyau, sans tenir compte du quartier éteint.
func is_cabled(building: Building) -> bool:
	return _cabled.has(building.id)


func is_dark(building: Building) -> bool:
	return building.type.id != CORE and _dark_area.has_point(building.cell)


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


## Retrait d'un câble par le joueur. Un câble coupé coûte autant à retirer qu'à réparer, sinon il
## suffirait de le remplacer. Renvoie false si les crédits manquent.
func discard_link(id: int) -> bool:
	var link: NetworkLink = links.get(id)
	if link == null or (link.state == NetworkLink.CUT and not _factory.spend(repair_cost)):
		return false
	remove_link(id)
	return true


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
	_set_link_state(link, NetworkLink.ISOLATED)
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
		# Démonter le bâtiment ne permet pas non plus d'éviter la réparation.
		if link.state == NetworkLink.CUT:
			_factory.spend(mini(repair_cost, _factory.credits))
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
	var is_span: bool = type_id == MAST and other.type.id == MAST
	var reach: float = mast_span if is_span else maxf(get_range(type_id), get_range(other.type.id))
	if reach == 0.0:
		return NO_RELAY
	return VALID if Vector2(cell).distance_to(Vector2(other.cell)) <= reach else TOO_FAR


func _is_full(building: Building) -> bool:
	return get_links(building).size() >= _rules[building.type.id].max_links


func _is_better_target(candidate: Building, best: Building, cell: Vector2i) -> bool:
	if is_online(candidate) != is_online(best):
		return is_online(candidate)
	# Un relais mène plus loin qu'une machine ou une maison, qui est au bout du réseau.
	var is_hub: bool = get_range(candidate.type.id) > 0.0
	if is_hub != (get_range(best.type.id) > 0.0):
		return is_hub
	return candidate.cell.distance_squared_to(cell) < best.cell.distance_squared_to(cell)


func _mark_changed() -> void:
	_changed = true


# --- Sauvegarde ---

func save_state() -> Dictionary:
	var saved_links: Array[Dictionary] = []
	for link: NetworkLink in links.values():
		saved_links.append({"id": link.id, "from": link.from.id, "to": link.to.id, "state": link.state})
	return {"next_id": _next_id, "core_enabled": _core_enabled, "was_online": _was_online.keys(), "links": saved_links}


## Remplace les câbles tirés automatiquement par ceux de la sauvegarde.
func load_state(values: Dictionary, load_errors: Array[String]) -> void:
	links.clear()
	_links_by_building.clear()
	for entry: Dictionary in values["links"]:
		var from: Building = _factory.buildings.get(int(entry["from"]))
		var to: Building = _factory.buildings.get(int(entry["to"]))
		_next_id = int(entry["id"])
		if from == null or to == null or links.has(_next_id) or not StringName(entry["state"]) in NetworkLink.STATES:
			load_errors.append("câble impossible")
			return
		var link: NetworkLink = add_link(from, to)
		if link == null:
			load_errors.append("câble impossible")
			return
		link.state = StringName(entry["state"])
	_next_id = maxi(int(values["next_id"]), links.keys().max() + 1 if not links.is_empty() else 1)
	_core_enabled = values["core_enabled"]
	for id: float in values["was_online"]:
		_was_online[int(id)] = true
	_mark_changed()


# --- Calcul ---

func _find_online() -> void:
	_online.clear()
	if _core_enabled:
		_online = _explore(false, false)
	_cabled = _explore(false, true)
	_planned = _explore(true, true)
	for id: int in _online:
		_was_online[id] = true


# Parcourt le réseau depuis le noyau, câble par câble.
func _explore(through_cuts: bool, through_dark: bool) -> Dictionary[int, int]:
	var distances: Dictionary[int, int] = {}
	var pending: Array[Building] = []
	for building: Building in _factory.buildings.values():
		if building.type.id == CORE:
			distances[building.id] = 0
			pending.append(building)
	var next: int = 0
	while next < pending.size():
		var building: Building = pending[next]
		next += 1
		for link: NetworkLink in get_links(building):
			var other: Building = link.get_other(building)
			var connected: bool = (through_cuts or link.state != NetworkLink.CUT) and (through_dark or not is_dark(other))
			if connected and not distances.has(other.id):
				distances[other.id] = distances[building.id] + 1
				pending.append(other)
	return distances


func _measure_energy() -> void:
	var real: Vector2i = _sum_energy(_online.keys())
	# Noyau arrêté : plus rien n'est alimenté, il n'y a pas de surcharge à signaler.
	_planned_energy = _sum_energy(_planned.keys().filter(func(id: int) -> bool: return _was_online.has(id))) if _core_enabled else Vector2i.ZERO
	if real != Vector2i(energy_used, energy_produced):
		energy_used = real.x
		energy_produced = real.y
		Events.network_energy_changed.emit(energy_produced, energy_used)


# Énergie consommée (x) et produite (y) par ces bâtiments.
func _sum_energy(ids: Array) -> Vector2i:
	var total: Vector2i = Vector2i.ZERO
	for id: int in ids:
		var energy: int = get_energy(_factory.buildings[id])
		total += Vector2i(maxi(-energy, 0), maxi(energy, 0))
	return total


func _to_ratio(energy: Vector2i) -> float:
	return 1.0 if energy.x <= energy.y else float(energy.y) / energy.x


func _apply_states() -> void:
	var ratio: float = get_energy_ratio()
	for link: NetworkLink in links.values():
		if link.state != NetworkLink.CUT:
			var state: StringName = NetworkLink.ACTIVE if ratio >= 1.0 else NetworkLink.SLOWED
			_set_link_state(link, state if is_online(link.from) and is_online(link.to) else NetworkLink.ISOLATED)
	severed_machines = 0
	for building: Building in _factory.buildings.values():
		if is_node(building.type.id):
			_factory.set_network_speed(building, _get_speed(building, ratio))
			if building.is_machine() and not building.is_broken() and _is_held(building) and not is_cabled(building):
				severed_machines += 1


func _get_speed(building: Building, ratio: float) -> float:
	if is_online(building):
		return ratio
	if not _is_held(building):
		return 0.0
	return minf(_dark_speed if is_cabled(building) else _cut_speed, ratio)


# Zone perdue sans que le joueur l'ait voulu : retirer soi-même un câble la fait oublier.
func _is_held(building: Building) -> bool:
	return not is_online(building) and _was_online.has(building.id) and _planned.has(building.id)


func _set_link_state(link: NetworkLink, state: StringName) -> void:
	if link.state != state:
		link.state = state
		Events.network_link_changed.emit(link.id, state)


func _read(values: Dictionary) -> void:
	_cut_speed = values["cut_speed"]
	_dark_speed = values["dark_speed"]
	repair_cost = int(values["repair_cost"])
	_robot_energy = int(values["robot_energy"])
	mast_span = values["mast_span"]
	for type_id: String in values["nodes"]:
		var entry: Dictionary = values["nodes"][type_id]
		var rules: NodeRules = NodeRules.new()
		rules.cable_range = entry["range"]
		rules.max_links = int(entry["max_links"])
		rules.energy = int(entry["energy"])
		_rules[StringName(type_id)] = rules


# Une machine sans règle tournerait sans réseau, et le noyau est lu à chaque calcul.
func _check_rules() -> void:
	for type: BuildingType in _factory.catalog.types.values():
		var needs_rules: bool = type.kind in [BuildingType.Kind.MACHINE, BuildingType.Kind.NETWORK]
		if needs_rules and not is_node(type.id):
			errors.append("network.json > nodes > %s est absent" % type.id)
