class_name MovingParts
extends RefCounted
## Pièces mobiles d'un modèle, posées à un instant donné. Partagé par l'usine et le couloir de l'écran titre.

var _motion: MachineMotion
var _turning: Node3D
var _turning_rest: Vector3
var _sliding: Node3D
var _sliding_rest: Vector3


## `motion` : null pour un modèle immobile.
func _init(model: Node3D, motion: MachineMotion) -> void:
	_motion = motion
	_turning = model.get_node_or_null(NodePath(ModelLibrary.MOVING))
	_sliding = model.get_node_or_null(NodePath(ModelLibrary.SLIDING))
	if _turning != null:
		_turning_rest = _turning.position
	if _sliding != null:
		_sliding_rest = _sliding.position


## `phase` : secondes de fonctionnement.
func show_phase(phase: float) -> void:
	if _motion == null:
		return
	if _turning != null:
		_motion.apply(_turning, _turning_rest, phase)
	if _sliding != null:
		_sliding.position = _sliding_rest + _motion.get_offset(phase)
