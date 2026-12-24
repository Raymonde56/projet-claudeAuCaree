class_name CorridorArm
extends Node3D
## Bras d'un poste du couloir : il passe d'une pièce à l'autre et pose sa pointe sur chacune.
## Tous les bras lisent la même horloge : ils bougent ensemble.

## Mesures des pièces de assets/modeles/source/couloir.py.
const SHOULDER: float = 0.62
const HALF_LENGTH: float = 1.05
const TOOL_LENGTH: float = 0.46
const BASE: Vector3 = Vector3(5.6, 0.98, 0.0)
const PART_RADIUS: float = 1.3
const PART_ANGLE: float = PI / 3.0
## Dessus de la pièce, compté depuis la base du bras.
const PART_TOP: float = 0.185
const LIFT: float = 0.42
const CYCLE_SECONDS: float = 6.0
## Dans un demi-cycle : le bras tourne, descend, travaille, remonte.
const TURN_END: float = 0.42
const DOWN_END: float = 0.58
const WORK_END: float = 0.84

var _upper: Node3D
var _fore: Node3D
var _tool: Node3D


func _init(turret: Node3D, upper: Node3D, fore: Node3D, tool: Node3D) -> void:
	position = BASE
	_upper = upper
	_fore = fore
	_tool = tool
	add_child(turret)
	turret.add_child(upper)
	upper.position.y = SHOULDER
	upper.add_child(fore)
	fore.position.y = HALF_LENGTH
	fore.add_child(tool)
	tool.position.y = HALF_LENGTH


func show_time(time: float) -> void:
	var half: float = time / CYCLE_SECONDS * 2.0
	var at: float = fposmod(half, 1.0)
	var to: float = PART_ANGLE if posmod(floori(half), 2) == 0 else -PART_ANGLE
	rotation.y = lerpf(-to, to, _ease(at / TURN_END))
	var down: float = _ease((at - TURN_END) / (DOWN_END - TURN_END)) - _ease((at - WORK_END) / (1.0 - WORK_END))
	_reach(PART_RADIUS, PART_TOP + TOOL_LENGTH + LIFT * (1.0 - down))


## Hauteur de la pointe au-dessus de la base du bras.
func get_tip_height() -> float:
	var elbow: float = SHOULDER + HALF_LENGTH * cos(_upper.rotation.z)
	return elbow + HALF_LENGTH * cos(_upper.rotation.z + _fore.rotation.z) - TOOL_LENGTH


# Deux moitiés égales : le coude est au-dessus du milieu. L'outil reste vertical.
func _reach(radius: float, height: float) -> void:
	var rise: float = height - SHOULDER
	var distance: float = minf(Vector2(radius, rise).length(), HALF_LENGTH * 1.999)
	var bend: float = acos(distance / (2.0 * HALF_LENGTH))
	var direction: float = atan2(radius, rise)
	_upper.rotation.z = direction - bend
	_fore.rotation.z = 2.0 * bend
	_tool.rotation.z = -_upper.rotation.z - _fore.rotation.z


static func _ease(at: float) -> float:
	var t: float = clampf(at, 0.0, 1.0)
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
