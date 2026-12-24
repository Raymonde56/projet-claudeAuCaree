class_name RadialRing
extends RefCounted
## Géométrie d'un second anneau : un arc de colonnes centré sur la case qui l'ouvre.
## Une colonne est une pièce, ses rangs sont ses tailles : la double près du centre, la triple derrière.
## La première colonne est toujours en haut de l'arc, à gauche comme à droite.

const MAX_COLUMNS: int = 8
const MAX_ROWS: int = 2
## Largeur d'une colonne, en radians.
const STEP: float = 0.33
const INNER: float = 316.0
const ROW_DEPTH: float = 126.0
const NONE: Vector2i = Vector2i(-1, -1)

## Nombre de rangs de chaque colonne.
var rows: Array[int] = []
## Milieu de l'arc, en radians depuis le haut, sens horaire.
var center: float
## -1 dans la moitié gauche, où le sens horaire monte.
var way: float


func _init(direction: Vector2, column_rows: Array[int]) -> void:
	rows = column_rows
	center = direction.angle() + PI / 2.0
	way = -1.0 if direction.x < 0.0 else 1.0


## (colonne, rang) visés par ce décalage depuis le centre du menu, NONE à côté de l'arc.
func get_slot(offset: Vector2) -> Vector2i:
	var place: float = angle_difference(center, offset.angle() + PI / 2.0) / STEP * way + (rows.size() - 1) / 2.0
	var column: int = roundi(place)
	if column < 0 or column >= rows.size():
		return NONE
	return Vector2i(column, clampi(floori((offset.length() - INNER) / ROW_DEPTH), 0, rows[column] - 1))


## Milieu d'une case, depuis le centre du menu.
func get_point(slot: Vector2i) -> Vector2:
	return _get_direction(slot.x) * (INNER + ROW_DEPTH * (slot.y + 0.5))


## Points du bord extérieur, d'un bout à l'autre de l'arc.
func get_outline() -> PackedVector2Array:
	var points: PackedVector2Array = []
	for i: int in rows.size() * 2 + 1:
		points.append(_get_direction(i / 2.0 - 0.5) * (INNER + ROW_DEPTH * rows.max()))
	return points


static func get_index(slot: Vector2i) -> int:
	return slot.x * MAX_ROWS + slot.y


func _get_direction(column: float) -> Vector2:
	return Vector2.from_angle(center - PI / 2.0 + (column - (rows.size() - 1) / 2.0) * STEP * way)
