class_name ConveyorPath
extends RefCounted
## Tracé d'un item dans une cellule de convoyeur, virages arrondis compris.
##
## Repère local de la cellule : +X vers la sortie, +Z à droite de la sortie, origine au centre.
## `turn` : 0 = tout droit, 1 = le convoyeur tourne à droite, -1 = à gauche.
## conveyor_path.gdshaderinc fait le même calcul sur la carte graphique : modifier les deux ensemble.

const HALF_CELL: float = 0.5


## Virage entre deux orientations en quarts de tour (0 = est, sens horaire).
static func get_turn(entry_steps: int, exit_steps: int) -> int:
	match posmod(exit_steps - entry_steps, 4):
		1:
			return 1
		3:
			return -1
	return 0


## Point (x, z) et cap (radians, de +X vers +Z) à `progress`, de 0 (entrée) à 1 (sortie).
static func sample(progress: float, turn: int) -> Vector3:
	if turn == 0:
		return Vector3(progress - HALF_CELL, 0.0, 0.0)
	var angle: float = progress * PI / 2.0
	return Vector3(
			HALF_CELL * (1.0 - cos(angle)),
			HALF_CELL * turn * (1.0 - sin(angle)),
			-turn * (PI / 2.0 - angle))


## Comme `sample`, mais une avancée négative est encore dans la cellule précédente.
static func sample_path(progress: float, path: Vector2i) -> Vector3:
	if progress >= 0.0:
		return sample(progress, path.x)
	var entry: Vector3 = sample(0.0, path.x)
	var previous: Vector3 = sample(progress + 1.0, path.y)
	var offset: Vector2 = Vector2(previous.x - HALF_CELL, previous.y).rotated(entry.z)
	return Vector3(entry.x + offset.x, entry.y + offset.y, entry.z + previous.z)
