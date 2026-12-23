class_name RadialLayout
extends RefCounted
## Géométrie du menu circulaire : quelle case vise la souris, où dessiner chaque case.

## Zone morte du moyeu : on y revient pour ne rien choisir.
const DEAD_RADIUS: float = 46.0
const NONE: int = -1

var count: int


func _init(sector_count: int) -> void:
	count = sector_count


## Case visée par ce décalage depuis le centre. Pas de limite vers l'extérieur : un grand geste vaut un petit.
func get_sector(offset: Vector2) -> int:
	if offset.length() < DEAD_RADIUS:
		return NONE
	return posmod(roundi((offset.angle() + PI / 2.0) / _get_step()), count)


## Direction du milieu d'une case. La case 0 est en haut, puis dans le sens horaire.
func get_direction(sector: int) -> Vector2:
	return Vector2.from_angle(sector * _get_step() - PI / 2.0)


func _get_step() -> float:
	return TAU / count
