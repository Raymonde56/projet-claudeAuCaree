class_name MachineModel
extends Node3D
## Un bâtiment à l'écran : modèle, pièce mobile, lampes. Reçoit un MachineLook, ne lit pas la simulation.

const WRECK_TILT: float = 0.09
const WRECK_HEIGHT: float = 0.78
## Rapidité avec laquelle la pièce mobile prend ou perd sa vitesse.
const SPIN_UP: float = 2.5
const LAMP_EASE: float = 10.0
const HEAT_EASE: float = 2.0
const NEGLIGIBLE: float = 0.004

const EMBER_LIGHT: Dictionary[StringName, float] = {&"smelter": 1.5, &"glass_furnace": 1.2}
const EMBER_PLACE: Vector3 = Vector3(0.1, 0.45, 0.0)
const EMBER_RANGE: float = 1.7
## Bâtiments qui éclairent le sol autour d'eux : [hauteur, portée, énergie].
const LAMP_LIGHTS: Dictionary[StringName, Array] = {
	&"relay": [1.15, 2.8, 0.55],
	&"core": [1.7, 4.5, 1.1],
	&"floodlight": [1.7, 4.0, 1.0],
}
const LIGHT_FADE_START: float = 45.0

## Mouvements propres à chaque type.
static var _motions: Dictionary[StringName, MachineMotion] = {}

var phase: float = 0.0
var lamp_level: float = 1.0
## Lampes éteintes par l'état du bâtiment (maison en panne, pylône désarmé), en plus de `lamp_level`.
var is_dark: bool = false

var _type_id: StringName
var _model: Node3D
var _parts: MovingParts
var _meshes: Array[MeshInstance3D] = []
var _ember_light: OmniLight3D
var _lamp_light: OmniLight3D
var _speed: float = 0.0
var _power: float = 0.0
var _heat: float = 0.0
var _wreck: float = 0.0
var _sent: Dictionary[StringName, float] = {}


func _init(type_id: StringName, material: Material) -> void:
	_type_id = type_id
	_model = ModelLibrary.instantiate(type_id)
	add_child(_model)
	for mesh: Node in _model.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_override = material
		_meshes.append(mesh)
	_parts = MovingParts.new(_model, get_motion(type_id))
	if EMBER_LIGHT.has(type_id):
		_ember_light = _make_light(EMBER_PLACE, FactoryMaterials.EMBER_GLOW, EMBER_RANGE)
	if LAMP_LIGHTS.has(type_id):
		_lamp_light = _make_light(Vector3.UP * LAMP_LIGHTS[type_id][0], FactoryMaterials.AI_SIGNAL, LAMP_LIGHTS[type_id][1])


## Pièce à part du modèle, comme le drapeau du syndicat, ou null.
func get_part(part: StringName) -> MeshInstance3D:
	return _model.get_node_or_null(NodePath(part))


## `sim_delta` : secondes de jeu écoulées (0 en pause). `delta` : secondes réelles. `control` : emprise de l'IA.
func show_look(look: MachineLook, sim_delta: float, delta: float, control: float) -> void:
	_speed = lerpf(look.speed, _speed, exp(-SPIN_UP * sim_delta))
	phase += _speed * sim_delta
	if _wreck < 0.5:
		_parts.show_phase(phase)
	var lamps: float = 0.0 if is_dark else lamp_level
	_power = lerpf(look.power * lamps, _power, exp(-LAMP_EASE * delta))
	_heat = lerpf(look.heat, _heat, exp(-HEAT_EASE * delta))
	_set_wreck(look.wreck)
	_send(&"power", _power)
	_send(&"heat", _heat)
	_send(&"old_lamp", look.old_lamp * lamps)
	_send(&"wreck", _wreck)
	if _ember_light != null:
		_ember_light.light_energy = EMBER_LIGHT[_type_id] * _heat
		_ember_light.visible = _heat > NEGLIGIBLE
	if _lamp_light != null:
		var warm: float = look.old_lamp * lamps * (1.0 - control)
		var cold: float = _power * control
		_lamp_light.light_color = FactoryMaterials.SODIUM_LAMP.lerp(FactoryMaterials.AI_SIGNAL, cold / maxf(cold + warm, NEGLIGIBLE))
		_lamp_light.light_energy = LAMP_LIGHTS[_type_id][2] * maxf(cold, warm)
		_lamp_light.visible = _lamp_light.light_energy > NEGLIGIBLE


static func get_motion(type_id: StringName) -> MachineMotion:
	if _motions.is_empty():
		_motions[&"extractor"] = _make_motion(Vector3(0.0, 0.9, 0.0), Vector3(0.0, 0.055, 0.0), 0.45)
		_motions[&"smelter"] = _make_motion(Vector3.ZERO, Vector3(0.0, 0.05, 0.0), 0.7)
		_motions[&"generator"] = _make_motion(Vector3(1.3, 0.0, 0.0), Vector3.ZERO, 0.0)
		_motions[&"dam"] = _make_motion(Vector3(0.0, 1.1, 0.0), Vector3.ZERO, 0.0)
		_motions[&"core"] = _make_motion(Vector3(0.0, 0.06, 0.0), Vector3(0.0, 0.05, 0.0), 0.12)
		_motions[&"timer"] = _make_motion(Vector3(0.0, -0.125, 0.0), Vector3.ZERO, 0.0)
		_motions[&"drill"] = _make_motion(Vector3(0.0, 0.8, 0.0), Vector3(0.0, 0.04, 0.0), 0.3)
		_motions[&"assembler"] = _make_motion(Vector3(0.0, 0.07, 0.0), Vector3.ZERO, 0.0)
		_motions[&"workshop"] = _make_motion(Vector3(2.2, 0.0, 0.0), Vector3.ZERO, 0.0)
		_motions[&"wire_mill"] = _make_motion(Vector3(0.0, 0.0, -0.5), Vector3.ZERO, 0.0)
		_motions[&"winder"] = _make_motion(Vector3(1.6, 0.0, 0.0), Vector3.ZERO, 0.0)
		_motions[&"arm_line"] = _make_motion(Vector3.ZERO, Vector3(0.0, 0.05, 0.0), 0.25)
		_motions[&"sand_pit"] = _make_motion(Vector3(0.0, 0.0, -0.45), Vector3.ZERO, 0.0)
		_motions[&"glass_furnace"] = _make_motion(Vector3(0.0, 0.35, 0.0), Vector3.ZERO, 0.0)
		_motions[&"delivery"] = _make_motion(Vector3.ZERO, Vector3(0.26, 0.0, 0.0), 0.11)
	return _motions.get(type_id)


static func _make_motion(spin: Vector3, travel: Vector3, strokes: float) -> MachineMotion:
	var motion: MachineMotion = MachineMotion.new()
	motion.spin = spin
	motion.travel = travel
	motion.strokes = strokes
	return motion


func _set_wreck(target: float) -> void:
	if _wreck == target:
		return
	_wreck = target
	_model.scale.y = lerpf(1.0, WRECK_HEIGHT, _wreck)
	_model.rotation.z = WRECK_TILT * _wreck


# N'écrit que ce qui a changé : la plupart des bâtiments sont stables.
func _send(parameter: StringName, value: float) -> void:
	if absf(_sent.get(parameter, 0.0) - value) < NEGLIGIBLE:
		return
	_sent[parameter] = value
	for mesh: MeshInstance3D in _meshes:
		mesh.set_instance_shader_parameter(parameter, value)


func _make_light(place: Vector3, color: Color, light_range: float) -> OmniLight3D:
	var light: OmniLight3D = OmniLight3D.new()
	light.position = place
	light.light_color = color
	light.omni_range = light_range
	light.distance_fade_enabled = true
	light.distance_fade_begin = LIGHT_FADE_START
	light.visible = false
	add_child(light)
	return light
