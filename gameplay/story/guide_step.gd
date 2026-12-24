class_name GuideStep
extends RefCounted
## Prochain geste proposé par BuildGuide : quoi faire, et sur quelles cellules.

const RELAY: StringName = &"relay"
const EXTRACTOR: StringName = &"extractor"
const LINE: StringName = &"line"
const TURN: StringName = &"turn"
const MAKE_ROOM: StringName = &"make_room"
const SMELTER: StringName = &"smelter"
const ROBOT: StringName = &"robot"
## Rien à montrer dans le décor : il faut attendre des crédits.
const SAVE_UP: StringName = &"save_up"

## Clé du texte dans narration/guide.json.
var id: StringName
## Bâtiment à poser, ou vide si le geste vise une pièce déjà là.
var type_id: StringName = &""
var cells: Array[Vector2i] = []
## Sens de chaque cellule, en quarts de tour.
var turns: Array[int] = []
## Crédits qui manquent encore, pour SAVE_UP.
var price: int = 0


func _init(step_id: StringName, building_type: StringName = &"") -> void:
	id = step_id
	type_id = building_type


func add(cell: Vector2i, turn: int = 0) -> GuideStep:
	cells.append(cell)
	turns.append(turn)
	return self
