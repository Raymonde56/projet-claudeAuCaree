class_name RadialRing
extends RefCounted
## Géométrie d'un second anneau : un arc de colonnes centré sur la case qui l'ouvre.
## Une colonne est une pièce, ses rangs sont ses tailles : la double près du centre, la triple derrière.
## Chaque rang est centré sur l'arc : un rang plus court ne se cale pas sur un bout.
## La première colonne est toujours en haut de l'arc, à gauche comme à droite.

const MAX_COLUMNS: int = 8
const MAX_ROWS: int = 2
## Largeur d'une colonne, en radians.
const STEP: float = 0.36
const INNER: float = 338.0
## Profondeur d'une plaque ; un rang commence un écart après la fin du précédent.
const ROW_DEPTH: float = 138.0
const ROW_PITCH: float = ROW_DEPTH + RadialCell.GAP
const NONE: Vector2i = Vector2i(-1, -1)

## Nombre de rangs de chaque colonne.
var rows: Array[int] = []
## Milieu de l'arc, en radians depuis le haut, sens horaire.
var center: float
## -1 dans la moitié gauche, où le sens horaire monte.
var way: float

# Pour chaque rang, les colonnes qui y ont une case, dans l'ordre.
var _columns: Array[PackedInt32Array] = []


func _init(direction: Vector2, column_rows: Array[int]) -> void:
	rows = column_rows
	center = direction.angle() + PI / 2.0
	way = -1.0 if direction.x < 0.0 else 1.0
	for row: int in MAX_ROWS:
		var columns: PackedInt32Array = []
		for column: int in rows.size():
			if rows[column] > row:
				columns.append(column)
		_columns.append(columns)


## (colonne, rang) visés par ce décalage depuis le centre du menu, NONE à côté de l'arc.
func get_slot(offset: Vector2) -> Vector2i:
	var steps: float = angle_difference(center, offset.angle() + PI / 2.0) / STEP * way
	# À côté d'un rang court, un grand geste prend la case du rang précédent.
	for row: int in range(clampi(floori((offset.length() - INNER) / ROW_PITCH), 0, MAX_ROWS - 1), -1, -1):
		var place: int = roundi(steps + (_columns[row].size() - 1) / 2.0)
		if place >= 0 and place < _columns[row].size():
			return Vector2i(_columns[row][place], row)
	return NONE


## Milieu d'une case, depuis le centre du menu.
func get_point(slot: Vector2i) -> Vector2:
	return _get_direction(_get_steps(slot)) * (INNER + ROW_PITCH * slot.y + ROW_DEPTH / 2.0)


func get_cell(slot: Vector2i) -> RadialCell:
	var inner: float = INNER + ROW_PITCH * slot.y
	return RadialCell.new(_get_direction(_get_steps(slot)), STEP, inner, inner + ROW_DEPTH)


## Points du bord extérieur, d'un bout à l'autre de l'arc.
func get_outline() -> PackedVector2Array:
	var points: PackedVector2Array = []
	for i: int in rows.size() * 2 + 1:
		points.append(_get_direction((i - rows.size()) / 2.0) * (INNER + ROW_PITCH * rows.max()))
	return points


## Cases de chaque rang.
func get_counts() -> PackedInt32Array:
	var counts: PackedInt32Array = []
	for columns: PackedInt32Array in _columns:
		counts.append(columns.size())
	return counts


## Numéro d'une case pour le shader : son rang, puis sa place dedans. -1 pour NONE.
func get_index(slot: Vector2i) -> int:
	return -1 if slot == NONE else slot.y * MAX_COLUMNS + _columns[slot.y].find(slot.x)


# Écart au milieu de l'arc, en cases.
func _get_steps(slot: Vector2i) -> float:
	return _columns[slot.y].find(slot.x) - (_columns[slot.y].size() - 1) / 2.0


func _get_direction(steps: float) -> Vector2:
	return Vector2.from_angle(center - PI / 2.0 + steps * STEP * way)
