class_name Visitor
extends RefCounted
## Un habitant entré dans la zone à pied. Lecture seule en dehors des systèmes de gameplay/humans/.

const APPROACHING: StringName = &"approaching"
## Sorti de la zone : il n'existe plus dans la simulation.
const GONE: StringName = &"gone"

const SAVE_SCHEMA: Dictionary = {
	"id": TYPE_FLOAT, "state": TYPE_STRING, "position": JsonFile.CELL, "path": {JsonFile.ANY: JsonFile.CELL},
}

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


func save_state() -> Dictionary:
	return {
		"id": id, "state": state, "position": [position.x, position.y],
		"path": path.map(func(cell: Vector2i) -> Array: return [cell.x, cell.y]),
	}


## `area` : cellules de la zone. Renvoie false si le trajet en sort.
func load_state(values: Dictionary, area: Rect2i) -> bool:
	state = StringName(values["state"])
	position = Vector2(values["position"][0], values["position"][1])
	_previous_position = position
	for cell: Array in values["path"]:
		path.append(JsonFile.to_cell(cell))
	return area.has_point(Vector2i(position.round())) and path.all(area.has_point)
