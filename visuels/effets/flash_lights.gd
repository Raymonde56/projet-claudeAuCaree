class_name FlashLights
extends Node3D
## Quelques lampes réutilisées pour les éclairs. Au-delà, le plus ancien éclair est remplacé.

const COUNT: int = 4
const COLOR: Color = Color(1.0, 0.82, 0.55)

var _feel: EffectsFeel
var _lights: Array[OmniLight3D] = []
var _ages: PackedFloat32Array = []
var _strengths: PackedFloat32Array = []
var _next: int = 0


func _init(feel: EffectsFeel) -> void:
	_feel = feel
	for i: int in COUNT:
		var light: OmniLight3D = OmniLight3D.new()
		light.light_color = COLOR
		light.omni_range = feel.flash_range
		light.visible = false
		_lights.append(light)
		_ages.append(0.0)
		_strengths.append(0.0)
		add_child(light)


func flash(origin: Vector3, strength: float = 1.0) -> void:
	_lights[_next].position = origin
	_ages[_next] = 0.0
	_strengths[_next] = strength
	_lights[_next].visible = true
	_lights[_next].light_energy = _feel.flash_energy * strength
	_next = (_next + 1) % COUNT


func refresh(delta: float) -> void:
	for i: int in COUNT:
		if not _lights[i].visible:
			continue
		_ages[i] += delta
		var left: float = 1.0 - _ages[i] / _feel.flash_seconds
		_lights[i].visible = left > 0.0
		_lights[i].light_energy = _feel.flash_energy * _strengths[i] * maxf(left, 0.0) ** 2.0
