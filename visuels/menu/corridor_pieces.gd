class_name CorridorPieces
extends RefCounted
## Pièces du couloir (assets/modeles/couloir.glb) et leurs trois matières, partagées par toutes les travées.

const MODEL: PackedScene = preload("res://assets/modeles/couloir.glb")
const PIECE_SHADER: Shader = preload("res://visuels/menu/couloir.gdshader")
const GROUND_SHADER: Shader = preload("res://visuels/menu/couloir_sol.gdshader")
const GLASS_SHADER: Shader = preload("res://visuels/menu/couloir_vitre.gdshader")
const MIST: Color = Color("b9bdb8")
const GLASS: Color = Color("7fa6a1")

var ground_material: ShaderMaterial
var glass_material: ShaderMaterial

var _material: ShaderMaterial
var _meshes: Dictionary[StringName, Mesh] = {}


func _init(look: CorridorLook) -> void:
	var scene: Node = MODEL.instantiate()
	for piece: Node in scene.find_children("*", "MeshInstance3D", true, false):
		_meshes[piece.name] = (piece as MeshInstance3D).mesh
	scene.free()
	_material = FactoryMaterials.make(PIECE_SHADER)
	_material.set_shader_parameter("signal_color", FactoryMaterials.AI_SIGNAL)
	_material.set_shader_parameter("ember_color", FactoryMaterials.EMBER_GLOW)
	_material.set_shader_parameter("sodium_color", FactoryMaterials.SODIUM_LAMP)
	ground_material = FactoryMaterials.make(GROUND_SHADER)
	ground_material.set_shader_parameter("wetness", look.wetness)
	ground_material.set_shader_parameter("polish", look.polish)
	glass_material = ShaderMaterial.new()
	glass_material.shader = GLASS_SHADER
	glass_material.set_shader_parameter("sky_color", MIST)
	glass_material.set_shader_parameter("glass_color", GLASS)
	glass_material.set_shader_parameter("wear_noise", FactoryMaterials.NOISE)
	glass_material.set_shader_parameter("daylight", look.daylight)
	glass_material.set_shader_parameter("broken", look.broken_panes)
	glass_material.set_shader_parameter("dirt", look.dirt)
	glass_material.set_shader_parameter("hole_color", look.fog_color)
	for material: ShaderMaterial in [_material, ground_material, glass_material]:
		material.set_shader_parameter("mist", float(look.horizon != CorridorHorizon.Place.NONE))
		material.set_shader_parameter("mist_color", get_mist_color(look))


## La brume a la clarté du dehors, ou celle du couloir s'il n'y a pas de dehors.
static func get_mist_color(look: CorridorLook) -> Color:
	return MIST * look.glow if look.glow > 0.0 else look.fog_color


func add(parent: Node3D, piece: StringName, control: float, power: float = 0.0, is_moving: bool = false) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = piece
	instance.mesh = _meshes[piece]
	instance.material_override = _material
	instance.set_instance_shader_parameter(&"control", control)
	instance.set_instance_shader_parameter(&"power", power)
	instance.set_instance_shader_parameter(&"is_moving", float(is_moving))
	if parent != null:
		parent.add_child(instance)
	return instance


## Un bâtiment du jeu, posé par l'appelant.
func add_machine(parent: Node3D, type_id: StringName, control: float, is_running: bool) -> CorridorMachine:
	var machine: CorridorMachine = CorridorMachine.new(type_id, _material, control, is_running)
	parent.add_child(machine)
	return machine


func add_arm(parent: Node3D) -> CorridorArm:
	var parts: Array[Node3D] = []
	for piece: StringName in [&"ArmTurret", &"ArmUpper", &"ArmFore", &"ArmTool"]:
		parts.append(add(null, piece, 1.0, 1.0, true))
	var arm: CorridorArm = CorridorArm.new(parts[0], parts[1], parts[2], parts[3])
	if parent != null:
		parent.add_child(arm)
	return arm
