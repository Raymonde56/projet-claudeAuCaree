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
## Avancement de la recette en cours, en ticks de travail d'un humain.
var progress: float = 0.0
## Bâtiments dont la sortie donne sur celui-ci.
var feeders: Array[Building] = []
var next_feeder: int = 0
## Segment qui contient ce convoyeur (null pour les autres bâtiments).
var segment: ConveyorSegment
## Porte : signal reçu, et sortie actuelle (vrai = à droite). La sortie suit le signal avec un léger retard.
var signal_active: bool = false
var diverted: bool = false
## Porte : un bâtiment peut recevoir les items à sa droite.
var has_side_exit: bool = false


func get_direction() -> Vector2i:
	return DIRECTIONS[rotation_steps]


## Direction de sortie des items : celle du bâtiment, sauf pour une porte qui dévie.
func get_exit_direction() -> Vector2i:
	return get_side_direction() if diverted else get_direction()


func get_side_direction() -> Vector2i:
	return DIRECTIONS[(rotation_steps + 1) % DIRECTIONS.size()]


func is_broken() -> bool:
	return state == BROKEN


func is_machine() -> bool:
	return type.kind == BuildingType.Kind.MACHINE


## Vrai aussi pour une porte, qui transporte des items sur sa cellule.
func is_conveyor() -> bool:
	return type.kind == BuildingType.Kind.CONVEYOR or is_gate()


func is_gate() -> bool:
	return type.kind == BuildingType.Kind.GATE


func save_state() -> Dictionary:
	return {
		"id": id, "type": type.id, "cell": [cell.x, cell.y], "rotation": rotation_steps,
		"operator": operator, "state": state, "working": working, "progress": progress,
		"network_speed": network_speed, "stock_in": stock_in, "stock_out": stock_out,
		"next_feeder": next_feeder, "signal_active": signal_active, "diverted": diverted,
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
	return _load_stock(values["stock_in"], stock_in, catalog) and _load_stock(values["stock_out"], stock_out, catalog)


func _load_stock(values: Dictionary, stock: Dictionary[StringName, int], catalog: FactoryCatalog) -> bool:
	for item: String in values:
		if not catalog.prices.has(StringName(item)):
			return false
		stock[StringName(item)] = maxi(int(values[item]), 0)
	return true
