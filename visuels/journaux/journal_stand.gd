class_name JournalStand
extends Node3D
## Un journal qui attend : une caisse, un cahier ouvert, une vieille lanterne.
## La lanterne brûle bas tant que le réseau est loin, et éclaire le cahier dès qu'il l'atteint.

const MODEL: StringName = &"journal_stand"
const GLASS: StringName = &"Glass"
## Même place que LAMP dans assets/modeles/source/journal.py.
const LAMP: Vector3 = Vector3(0.0, 0.8, -0.02)
const LIGHT_RANGE: float = 2.6
const LIGHT_ENERGY: float = 1.5
const LIGHT_FADE_START: float = 45.0
const LOW_GLOW: float = 0.7
const FULL_GLOW: float = 2.4
const EASE: float = 3.0
## La flamme tremble : part de l'éclat, et vitesse de deux ondes qui ne retombent jamais ensemble.
const FLICKER: float = 0.12
const FLICKER_SPEEDS: Vector2 = Vector2(7.3, 11.9)

var is_reached: bool = false

var _level: float = 0.0
var _time: float
var _glass_material: StandardMaterial3D = StandardMaterial3D.new()
var _light: OmniLight3D = OmniLight3D.new()


func _init(cell: Vector2i, material: Material) -> void:
	position = Vector3(cell.x, 0.0, cell.y)
	_time = cell.x * 1.7 + cell.y
	var model: Node3D = ModelLibrary.instantiate(MODEL)
	add_child(model)
	(model.get_node(NodePath(ModelLibrary.BODY)) as MeshInstance3D).material_override = material
	(model.get_node(NodePath(GLASS)) as MeshInstance3D).material_override = _glass_material
	_glass_material.albedo_color = FactoryMaterials.SODIUM_LAMP
	_glass_material.emission_enabled = true
	_glass_material.emission = FactoryMaterials.SODIUM_LAMP
	_light.position = LAMP
	_light.light_color = FactoryMaterials.SODIUM_LAMP
	_light.omni_range = LIGHT_RANGE
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = LIGHT_FADE_START
	add_child(_light)
	refresh(0.0)


func refresh(delta: float) -> void:
	_time += delta
	_level = lerpf(float(is_reached), _level, exp(-EASE * delta))
	var flicker: float = 1.0 + FLICKER * sin(_time * FLICKER_SPEEDS.x) * sin(_time * FLICKER_SPEEDS.y)
	_glass_material.emission_energy_multiplier = lerpf(LOW_GLOW, FULL_GLOW, _level) * flicker
	_light.light_energy = LIGHT_ENERGY * _level * flicker
	_light.visible = _level > 0.01
