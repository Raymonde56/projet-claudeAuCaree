class_name RadialCell
extends RefCounted
## Une plaque de la roue : ses quatre bords, et la place de l'icône et des textes empilés dedans.

## Vide entre deux plaques, partout le même : entre secteurs, entre rangs, autour du moyeu.
const GAP: float = 6.0
## Du bas de l'icône, ou d'une ligne, au haut de la ligne suivante.
const LINE_GAP: float = 6.0

var direction: Vector2
var half_angle: float
var inner: float
var outer: float


func _init(toward: Vector2, angle: float, inner_radius: float, outer_radius: float) -> void:
	direction = toward
	half_angle = angle / 2.0
	inner = inner_radius
	outer = outer_radius


## Distance d'un point au bord le plus proche, négative dehors. Même calcul que le shader.
func get_margin(point: Vector2) -> float:
	var radius: float = point.length()
	var to_side: float = radius * sin(half_angle - absf(direction.angle_to(point))) - GAP / 2.0
	return minf(minf(radius - inner, outer - radius), to_side)


## Empile une icône carrée puis des lignes, centrées ensemble à `radius` du centre de la roue.
func stack(radius: float, icon_side: float, lines: Array[Vector2]) -> Array[Rect2]:
	var height: float = icon_side
	for line: Vector2 in lines:
		height += LINE_GAP + line.y
	var center: Vector2 = direction * radius
	var top: float = center.y - height / 2.0
	var places: Array[Rect2] = [Rect2(center.x - icon_side / 2.0, top, icon_side, icon_side)]
	top += icon_side
	for line: Vector2 in lines:
		top += LINE_GAP
		places.append(Rect2(center.x - line.x / 2.0, top, line.x, line.y))
		top += line.y
	return places
