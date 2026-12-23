class_name LogicSource
extends RefCounted
## Compteur ou minuterie. Lecture seule en dehors de LogicSystem.

const COUNTER: StringName = &"counter"
const TIMER: StringName = &"timer"

var building: Building
## Signal envoyé aux portes reliées.
var active: bool = false
## Valeurs que le joueur peut choisir : seuils en items, ou durées en secondes.
var settings: Array[int] = []
var setting_index: int = 0
## Minuterie : temps écoulé depuis le dernier changement, en secondes.
var elapsed: float = 0.0


func get_setting() -> int:
	return settings[setting_index]


func is_counter() -> bool:
	return building.type.id == COUNTER


## Cellule surveillée par un compteur.
func get_watched_cell() -> Vector2i:
	return building.cell + building.get_direction()
