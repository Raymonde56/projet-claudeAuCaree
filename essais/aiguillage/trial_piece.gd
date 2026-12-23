class_name TrialPiece
extends RefCounted
## Une pièce de la version test « Aiguillage » : tapis, fusionneur, répartiteur, trieur, porte, source ou caisse.
## Les côtés sont ceux de JunctionMesh : quarts de tour depuis l'avant.

const SOURCE: StringName = &"extractor"
const BIN: StringName = &"delivery"
const CONVEYOR: StringName = &"conveyor"
## Entrées puis sorties de chaque pièce. Un tapis change d'entrée selon ses voisins.
const SHAPES: Dictionary[StringName, Array] = {
	&"conveyor": [[JunctionMesh.BACK], [JunctionMesh.FRONT]],
	&"gate": [[JunctionMesh.BACK], [JunctionMesh.FRONT]],
	&"merger_2": [[JunctionMesh.LEFT, JunctionMesh.RIGHT], [JunctionMesh.FRONT]],
	&"merger_3": [[JunctionMesh.BACK, JunctionMesh.LEFT, JunctionMesh.RIGHT], [JunctionMesh.FRONT]],
	&"splitter_2": [[JunctionMesh.BACK], [JunctionMesh.LEFT, JunctionMesh.RIGHT]],
	&"splitter_3": [[JunctionMesh.BACK], [JunctionMesh.FRONT, JunctionMesh.LEFT, JunctionMesh.RIGHT]],
	&"extractor": [[], [JunctionMesh.FRONT]],
	&"delivery": [JunctionMesh.SIDES, []],
}
const SORT_PREFIX: String = "sort_"

var id: StringName
var cell: Vector2i
var steps: int
var is_fixed: bool = false
var inputs: Array[int] = []
var outputs: Array[int] = []
## Côté trié -> ressource, SortSigns.REST ou SortSigns.CLOSED. Vide : tout passe.
var rules: Dictionary[int, StringName] = {}
## Du plus avancé au dernier entré.
var items: Array[TrialItem] = []
## Côté -> dernier passage, pour servir chacun à son tour.
var served: Dictionary[int, int] = {}
## Source : ressources sorties l'une après l'autre.
var cargo: Array[StringName] = []
var cargo_index: int = 0
var belt_offset: float = 0.0
## Virage du dernier item entré, puis du précédent : les galets passent de l'un à l'autre.
var turns: Vector2i = Vector2i.ZERO


func _init(piece_id: StringName, piece_cell: Vector2i, piece_steps: int) -> void:
	id = piece_id
	cell = piece_cell
	steps = piece_steps
	var shape: Array = SHAPES[get_shape(id)]
	inputs.assign(shape[0])
	outputs.assign(shape[1])
	if is_sorter():
		for side: int in get_sorted_sides():
			rules[side] = SortSigns.REST


## Un trieur a la forme de la pièce simple.
static func get_shape(piece_id: StringName) -> StringName:
	return StringName(String(piece_id).trim_prefix(SORT_PREFIX))


func is_sorter() -> bool:
	return String(id).begins_with(SORT_PREFIX)


func is_splitter() -> bool:
	return outputs.size() > 1


func get_sorted_sides() -> Array[int]:
	return outputs if is_splitter() else inputs


func allows(side: int, resource: StringName) -> bool:
	if not rules.has(side):
		return true
	if rules[side] == SortSigns.REST:
		return not rules.values().has(resource)
	return rules[side] == resource


func get_steps(side: int) -> int:
	return (steps + side) % 4


## Virage du tapis, d'après son entrée.
func get_belt_turn() -> int:
	return ConveyorPath.get_turn(get_steps(inputs[0] + 2), steps)
