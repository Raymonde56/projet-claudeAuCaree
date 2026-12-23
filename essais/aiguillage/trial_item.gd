class_name TrialItem
extends RefCounted
## Un objet en route dans une pièce de la version test.

var resource: StringName
## De 0 (entrée de la cellule) à 1 (sortie).
var progress: float = 0.0
## Sens de marche à la sortie, en quarts de tour.
var exit_steps: int = 0
var turn: int = 0
var is_moving: bool = true


func _init(item_resource: StringName) -> void:
	resource = item_resource
