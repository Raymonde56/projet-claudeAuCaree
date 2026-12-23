class_name Visitor
extends RefCounted
## Un habitant entré dans la zone à pied. Lecture seule en dehors des systèmes de gameplay/humans/.

const APPROACHING: StringName = &"approaching"
## Sorti de la zone : il n'existe plus dans la simulation.
const GONE: StringName = &"gone"

## Unique parmi tous les visiteurs, saboteurs et techniciens confondus.
var id: int
var state: StringName = APPROACHING
## Position en cellules.
var position: Vector2
## Cellules restant à parcourir.
var path: Array[Vector2i] = []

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


func set_state(new_state: StringName) -> void:
	if state != new_state:
		state = new_state
		Events.human_state_changed.emit(id, state)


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
