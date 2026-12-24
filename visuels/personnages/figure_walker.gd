class_name FigureWalker
extends RefCounted
## Un personnage qui se déplace : la foulée suit la distance parcourue, les virages s'adoucissent.

const TURN_EASE: float = 9.0
## En dessous, il ne change pas d'orientation.
const STILL: float = 0.0005
## La foulée d'un personnage qui apparaît se règle sur cette taille au moins.
const MIN_SIZE: float = 0.3

var crowd: FigureCrowd
var slot: int
var size: float
## Position au sol, en cellules.
var point: Vector2
var heading: float
var height: float = 0.0

var _distance: float = 0.0


func _init(new_crowd: FigureCrowd, new_slot: int, new_size: float, start: Vector2, new_heading: float) -> void:
	crowd = new_crowd
	slot = new_slot
	size = new_size
	point = start
	heading = new_heading
	_apply()


## `ground` : hauteur du sol à cet endroit. `delta` : secondes de jeu.
func move_to(new_point: Vector2, ground: float, delta: float) -> void:
	var step: Vector2 = new_point - point
	point = new_point
	if step.length() > STILL:
		face(step, delta)
	height = ground
	var clip: FigureClips.Clip = crowd.get_clip(slot)
	if FigureClips.is_gait(clip):
		_distance = fposmod(_distance + step.length() / (FigureClips.get_stride(clip) * maxf(size, MIN_SIZE)), 1.0)
		crowd.set_phase(slot, _distance)
	_apply()


func face(direction: Vector2, delta: float) -> void:
	heading = lerp_angle(get_heading(direction), heading, exp(-TURN_EASE * delta))


## Impose l'orientation, pour qui est attelé à une charrette.
func turn_to(new_heading: float) -> void:
	heading = new_heading
	_apply()


## Angle autour de la verticale pour regarder dans cette direction de la grille.
static func get_heading(direction: Vector2) -> float:
	return atan2(-direction.y, direction.x)


func _apply() -> void:
	crowd.place(slot, Transform3D(Basis(Vector3.UP, heading).scaled(Vector3.ONE * size), Vector3(point.x, height, point.y)))
