class_name Building
extends RefCounted
## État d'un bâtiment posé. Lecture seule en dehors de FactorySystem.

const DIRECTIONS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const HUMAN: StringName = &"human"
const ROBOT: StringName = &"robot"
const IDLE: StringName = &"idle"
const RUNNING: StringName = &"running"
const SLOWED: StringName = &"slowed"
const UNLINKED: StringName = &"unlinked"
## Épave laissée par un saboteur (machine ou générateur) : elle ne fait plus rien avant d'être réparée.
const BROKEN: StringName = &"broken"
## États d'une porte : elle laisse passer tout droit, ne prend plus rien, ou dévie vers sa droite.
const OPEN: StringName = &"open"
const CLOSED: StringName = &"closed"
const DIVERTED: StringName = &"diverted"
## Côtés d'un bâtiment, en quarts de tour depuis son avant.
const FRONT: int = 0
const RIGHT: int = 1
const BACK: int = 2
const LEFT: int = 3
## Une machine garde d'avance de quoi lancer ce nombre de recettes, et stocke autant de produits finis.
const STOCK_RECIPES: int = 2
const STATES: Array[StringName] = [IDLE, RUNNING, SLOWED, UNLINKED, BROKEN, OPEN, CLOSED, DIVERTED]

var id: int
var type: BuildingType
var cell: Vector2i
## Quarts de tour : 0 = est, 1 = sud, 2 = ouest, 3 = nord.
var rotation_steps: int
var operator: StringName = HUMAN
var state: StringName = IDLE
## Une recette est en cours (elle peut attendre, si la machine n'est pas reliée).
var working: bool = false
## Part de sa vitesse que le réseau accorde à la machine : 0 = arrêt, 1 = pleine vitesse.
var network_speed: float = 1.0
var stock_in: Dictionary[StringName, int] = {}
var stock_out: Dictionary[StringName, int] = {}
## Chantier : ressource -> quantité encore attendue. Tenu par WorksSystem, qui l'enregistre aussi.
var needs: Dictionary[StringName, int] = {}
## Avancement de la recette en cours, en ticks de travail d'un humain.
var progress: float = 0.0
## Bâtiments dont la sortie donne sur celui-ci.
var feeders: Array[Building] = []
var next_feeder: int = 0
## Côté de sortie -> bâtiment qui reçoit les items.
var exits: Dictionary[int, Building] = {}
## Ce tapis bute sur un tapis déjà alimenté : il lui faut un fusionneur.
var is_refused: bool = false
## Segment qui contient ce convoyeur (null pour les autres bâtiments).
var segment: ConveyorSegment
## Porte : signal reçu, et sortie actuelle (vrai = à droite). La sortie suit le signal avec un léger retard.
var signal_active: bool = false
var diverted: bool = false
## Porte : un bâtiment peut recevoir les items à sa droite.
var has_side_exit: bool = false
## Aiguillage : (côté d'entrée, côté de sortie) de chaque item, dans l'ordre de `segment.items`.
var item_sides: Array[Vector2i] = []
## Aiguillage : rang de la prochaine sortie à servir.
var next_exit: int = 0
## Trieur : côté -> ressource, JunctionRules.REST ou JunctionRules.CLOSED.
var sort_rules: Dictionary[int, StringName] = {}
## Trieur : côté qui le coince depuis un moment, ou JunctionRules.NO_SIDE.
var jammed_side: int = JunctionRules.NO_SIDE
## Côté qui coince en ce moment, et depuis combien de ticks.
var jam_candidate: int = JunctionRules.NO_SIDE
var jam_ticks: int = 0


func get_direction() -> Vector2i:
	return DIRECTIONS[rotation_steps]


## Direction de sortie des items : celle du bâtiment, sauf pour une porte qui dévie.
func get_exit_direction() -> Vector2i:
	return get_side_direction() if diverted else get_direction()


func get_side_direction() -> Vector2i:
	return get_direction_of(RIGHT)


## Direction, sur la carte, d'un côté du bâtiment.
func get_direction_of(side: int) -> Vector2i:
	return DIRECTIONS[(rotation_steps + side) % DIRECTIONS.size()]


## Côté qui touche la cellule voisine `neighbour`.
func get_side_of(neighbour: Vector2i) -> int:
	return posmod(DIRECTIONS.find(neighbour - cell) - rotation_steps, DIRECTIONS.size())


func is_broken() -> bool:
	return state == BROKEN


func is_machine() -> bool:
	return type.kind == BuildingType.Kind.MACHINE


## Vrai aussi pour une porte ou un aiguillage, qui transportent des items sur leur cellule.
func is_conveyor() -> bool:
	return is_belt() or is_gate() or is_junction()


## Tapis simple.
func is_belt() -> bool:
	return type.kind == BuildingType.Kind.CONVEYOR


## Fusionneur, répartiteur ou trieur.
func is_junction() -> bool:
	return type.kind == BuildingType.Kind.JUNCTION


func is_sorter() -> bool:
	return not type.sorted_sides.is_empty()


func is_gate() -> bool:
	return type.kind == BuildingType.Kind.GATE


## Quai de camions.
func is_dock() -> bool:
	return type.kind == BuildingType.Kind.DOCK


## Grand chantier.
func is_site() -> bool:
	return type.kind == BuildingType.Kind.SITE


func wants_side_exit() -> bool:
	return signal_active and has_side_exit


## Faux tant qu'une porte est fermée ou change de sortie.
func is_gate_ready() -> bool:
	return state != CLOSED and diverted == wants_side_exit()


## Quantité d'une ressource qu'une machine accepte de garder.
func get_stock_limit(item: StringName) -> int:
	return type.inputs.get(item, 0) * STOCK_RECIPES


## Objets gardés, entrés ou prêts à sortir.
func get_stored() -> int:
	var total: int = 0
	for stock: Dictionary[StringName, int] in [stock_in, stock_out]:
		for amount: int in stock.values():
			total += amount
	return total


## Trajet d'un item dans un aiguillage : (côté d'entrée, côté de sortie).
func get_item_sides(index: int) -> Vector2i:
	return item_sides[index]


## Items de cet aiguillage en route vers une sortie.
func count_leaving(side: int) -> int:
	var count: int = 0
	for sides: Vector2i in item_sides:
		if sides.y == side:
			count += 1
	return count


func can_sort(side: int, rule: StringName, catalog: FactoryCatalog) -> bool:
	return side in type.sorted_sides and (catalog.prices.has(rule) or rule in [JunctionRules.REST, JunctionRules.CLOSED])


func save_state() -> Dictionary:
	return {
		"id": id, "type": type.id, "cell": [cell.x, cell.y], "rotation": rotation_steps,
		"operator": operator, "state": state, "working": working, "progress": progress,
		"network_speed": network_speed, "stock_in": stock_in, "stock_out": stock_out,
		"next_feeder": next_feeder, "signal_active": signal_active, "diverted": diverted,
		"next_exit": next_exit, "sort_rules": sort_rules,
	}


## Renvoie false si l'état n'a pas de sens.
func load_state(values: Dictionary, catalog: FactoryCatalog) -> bool:
	operator = StringName(values["operator"])
	state = StringName(values["state"])
	if not catalog.operator_speeds.has(operator) or not state in STATES:
		return false
	working = values["working"]
	progress = maxf(values["progress"], 0.0)
	network_speed = clampf(values["network_speed"], 0.0, 1.0)
	next_feeder = maxi(int(values["next_feeder"]), 0)
	signal_active = values["signal_active"]
	diverted = values["diverted"]
	next_exit = maxi(int(values["next_exit"]), 0)
	for side: String in values["sort_rules"]:
		var rule: StringName = StringName(values["sort_rules"][side])
		if not can_sort(int(side), rule, catalog):
			return false
		sort_rules[int(side)] = rule
	return _load_stock(values["stock_in"], stock_in, catalog) and _load_stock(values["stock_out"], stock_out, catalog)


func _load_stock(values: Dictionary, stock: Dictionary[StringName, int], catalog: FactoryCatalog) -> bool:
	for item: String in values:
		if not catalog.prices.has(StringName(item)):
			return false
		stock[StringName(item)] = maxi(int(values[item]), 0)
	return true
