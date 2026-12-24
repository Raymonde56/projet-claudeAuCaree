class_name WalkGrid
extends AStarGrid2D
## Coût d'un pas pour quelqu'un à pied : il ne coupe pas les coins des machines, franchit un tapis tout droit
## et ne marche pas le long des tapis.

const DETOUR: float = 2.0

## Cellules occupées ; vrai pour un convoyeur.
var obstacles: Dictionary[Vector2i, bool] = {}


func _compute_cost(from: Vector2i, to: Vector2i) -> float:
	var step: Vector2i = to - from
	var cost: float = Vector2(step).length()
	if step.x != 0 and step.y != 0:
		if obstacles.has(from + Vector2i(step.x, 0)) or obstacles.has(from + Vector2i(0, step.y)):
			cost += DETOUR
		if obstacles.has(from) or obstacles.has(to):
			cost += DETOUR
	elif obstacles.get(from, false) and obstacles.get(to, false):
		cost += DETOUR
	return cost
