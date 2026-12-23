class_name Saboteur
extends RefCounted
## Un habitant venu couper un câble ou détruire une machine. Lecture seule en dehors de SabotageSystem.

const APPROACHING: StringName = &"approaching"
const CUTTING: StringName = &"cutting"
const BREAKING: StringName = &"breaking"
const FLEEING: StringName = &"fleeing"
## Sorti de la zone : il n'existe plus dans la simulation.
const GONE: StringName = &"gone"

var id: int
var state: StringName = APPROACHING
## Position en cellules.
var position: Vector2
## Câble visé, ou null.
var link: NetworkLink
## Machine ou générateur visé, ou null.
var building: Building
## Cellules restant à parcourir.
var path: Array[Vector2i] = []
## Secondes de travail avant que le câble ou la machine cède.
var work_left: float = 0.0

var _previous_position: Vector2


func _init(new_id: int, cell: Vector2i) -> void:
	id = new_id
	position = cell
	_previous_position = position


## Position à dessiner entre deux ticks, en cellules.
func get_position(interpolation: float = 1.0) -> Vector2:
	return _previous_position.lerp(position, interpolation)


func remember_position() -> void:
	_previous_position = position


## Avance le long du trajet. Renvoie true une fois arrivé au bout.
func walk(distance: float) -> bool:
	while not path.is_empty():
		var next: Vector2 = path[0]
		var gap: float = position.distance_to(next)
		if gap > distance:
			position = position.move_toward(next, distance)
			return false
		position = next
		distance -= gap
		path.pop_front()
	return true
