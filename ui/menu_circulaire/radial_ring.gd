class_name RadialRing
extends RefCounted
## Géométrie d'un second anneau : un arc de cases centré sur la case qui l'ouvre.
## La première case est toujours du côté où commence la lecture : en haut à gauche comme à droite.

const MAX_SLOTS: int = 8
## Largeur d'une case, en radians.
const STEP: float = 0.33
const NONE: int = RadialLayout.NONE

var count: int
## Milieu de l'arc, en radians depuis le haut, sens horaire.
var center: float

## -1 dans la moitié gauche, où le sens horaire monte.
var way: float


func _init(direction: Vector2, slot_count: int) -> void:
	count = slot_count
	center = direction.angle() + PI / 2.0
	way = -1.0 if direction.x < 0.0 else 1.0


## Case visée par ce décalage depuis le centre du menu, NONE à côté de l'arc.
func get_slot(offset: Vector2) -> int:
	var place: float = angle_difference(center, offset.angle() + PI / 2.0) / STEP * way + (count - 1) / 2.0
	var slot: int = roundi(place)
	return slot if slot >= 0 and slot < count else NONE


func get_direction(slot: int) -> Vector2:
	return Vector2.from_angle(center - PI / 2.0 + (slot - (count - 1) / 2.0) * STEP * way)


## Points du bord extérieur, d'un bout à l'autre de l'arc.
func get_outline(radius: float) -> PackedVector2Array:
	var points: PackedVector2Array = []
	for i: int in count * 2 + 1:
		points.append(Vector2.from_angle(center - PI / 2.0 + (i - count) * STEP / 2.0) * radius)
	return points
