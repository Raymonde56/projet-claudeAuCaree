class_name CablePath
extends RefCounted
## Tracé d'un câble entre deux bornes. Même calcul que cable_curve.gdshaderinc : le cuivre, le flux, les étincelles
## et la pince d'un saboteur se retrouvent au même endroit.
##
## `u` est l'avancée le long du modèle, de 0 (départ) à 1 (arrivée). Un câble qui enjambe un bâtiment passe par deux
## appuis, à u = 0,25 et u = 0,75.

const SAG_RATIO: float = 0.045
const SAG_MAX: float = 0.22
const CUT_GAP: float = 0.9
const CUT_DROP: float = 0.38
## Un câble rompu au-dessus d'un bâtiment ne retombe pas dedans.
const RAISED_CUT_DROP: float = 0.06
const FIRST_SUPPORT: float = 0.25
const LAST_SUPPORT: float = 0.75
const MIDDLE: float = 0.5

var start: Vector3
var span: Vector3
## Place des deux appuis, en part de la longueur, et leur hauteur. Hauteur nulle : le câble va droit d'une borne à l'autre.
var shape: Vector3 = Vector3(FIRST_SUPPORT, LAST_SUPPORT, 0.0)


func _init(from: Vector3, to: Vector3) -> void:
	start = from
	span = to - from


## Le même câble, parcouru dans l'autre sens.
func reversed() -> CablePath:
	var path: CablePath = CablePath.new(start + span, start)
	path.shape = Vector3(1.0 - shape.y, 1.0 - shape.x, shape.z)
	return path


func is_raised() -> bool:
	return shape.z > 0.0


## Point du câble intact.
func get_point(u: float) -> Vector3:
	var t: float = get_progress(u)
	var point: Vector3 = start + span * t
	if not is_raised():
		point.y -= _get_sag(1.0) * 4.0 * t * (1.0 - t)
		return point
	var k: float = u / FIRST_SUPPORT
	var heights: Vector2 = Vector2(start.y, shape.z)
	var share: float = shape.x
	if u > LAST_SUPPORT:
		k = (u - LAST_SUPPORT) / (1.0 - LAST_SUPPORT)
		heights = Vector2(shape.z, start.y + span.y)
		share = 1.0 - shape.y
	elif u > FIRST_SUPPORT:
		k = (u - FIRST_SUPPORT) / (LAST_SUPPORT - FIRST_SUPPORT)
		heights = Vector2(shape.z, shape.z)
		share = shape.y - shape.x
	point.y = lerpf(heights.x, heights.y, k) - _get_sag(share) * 4.0 * k * (1.0 - k)
	return point


## Part de la distance parcourue à l'avancée `u`.
func get_progress(u: float) -> float:
	if u < FIRST_SUPPORT:
		return shape.x * u / FIRST_SUPPORT
	if u < LAST_SUPPORT:
		return remap(u, FIRST_SUPPORT, LAST_SUPPORT, shape.x, shape.y)
	return remap(u, LAST_SUPPORT, 1.0, shape.y, 1.0)


## Les deux bouts d'un câble rompu : celui du départ, puis celui de l'arrivée.
func get_cut_ends() -> Array[Vector3]:
	var middle: Vector3 = start + span * get_progress(MIDDLE)
	if is_raised():
		middle.y = shape.z
	middle.y -= RAISED_CUT_DROP if is_raised() else CUT_DROP
	var half_gap: Vector3 = span.normalized() * CUT_GAP / 2.0
	return [middle - half_gap, middle + half_gap]


## Flèche d'une portée qui couvre cette part de la longueur.
func _get_sag(share: float) -> float:
	return minf(SAG_RATIO * span.length() * share, SAG_MAX)
