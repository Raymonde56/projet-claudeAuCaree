class_name CorridorMachine
extends Node3D
## Un bâtiment du jeu, agrandi pour le couloir. Même modèle et même mouvement que dans l'usine (ModelLibrary, MachineModel).

const EMBER_LIGHT: Dictionary[StringName, Vector3] = {&"smelter": Vector3(0.1, 1.15, 0.0)}
const EMBER_ENERGY: float = 1.6
const EMBER_RANGE: float = 4.0

var meshes: Array[MeshInstance3D] = []

var _moving: Node3D
var _rest: Vector3
var _motion: MachineMotion


## `is_running` : la pièce mobile tourne et les braises sont chaudes.
func _init(type_id: StringName, material: Material, control: float, is_running: bool) -> void:
	var model: Node3D = ModelLibrary.instantiate(type_id)
	add_child(model)
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node
		mesh.material_override = material
		mesh.set_instance_shader_parameter(&"control", control)
		mesh.set_instance_shader_parameter(&"heat", float(is_running))
		mesh.set_instance_shader_parameter(&"is_moving", float(mesh.name == ModelLibrary.MOVING))
		meshes.append(mesh)
	if not is_running:
		return
	_moving = model.get_node_or_null(NodePath(ModelLibrary.MOVING))
	_motion = MachineModel.get_motion(type_id)
	if _moving != null:
		_rest = _moving.position
	if EMBER_LIGHT.has(type_id):
		var light: OmniLight3D = OmniLight3D.new()
		light.position = EMBER_LIGHT[type_id]
		light.light_color = FactoryMaterials.EMBER_GLOW
		light.light_energy = EMBER_ENERGY
		light.omni_range = EMBER_RANGE
		light.light_specular = 0.0
		add_child(light)


func set_light(parameter: StringName, level: float) -> void:
	for mesh: MeshInstance3D in meshes:
		mesh.set_instance_shader_parameter(parameter, level)


func show_time(time: float) -> void:
	if _moving != null and _motion != null:
		_motion.apply(_moving, _rest, time)
