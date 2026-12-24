class_name MachineMotion
extends Resource
## Mouvement de la pièce mobile d'un modèle, à pleine vitesse.

## Tours par seconde de jeu, autour de chaque axe.
@export var spin: Vector3 = Vector3.ZERO
## Déplacement de part et d'autre de la position de repos, en mètres.
@export var travel: Vector3 = Vector3.ZERO
## Allers-retours par seconde de jeu.
@export var strokes: float = 0.0


## Pose de la pièce à `phase` secondes de fonctionnement.
func apply(part: Node3D, rest: Vector3, phase: float) -> void:
	part.rotation = Vector3(fposmod(phase * spin.x, 1.0), fposmod(phase * spin.y, 1.0), fposmod(phase * spin.z, 1.0)) * TAU
	part.position = rest + get_offset(phase)


func get_offset(phase: float) -> Vector3:
	return travel * sin(phase * strokes * TAU)
