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


func get_direction() -> Vector2i:
	return DIRECTIONS[rotation_steps]


func is_machine() -> bool:
	return type.kind == BuildingType.Kind.MACHINE


func is_conveyor() -> bool:
	return type.kind == BuildingType.Kind.CONVEYOR
