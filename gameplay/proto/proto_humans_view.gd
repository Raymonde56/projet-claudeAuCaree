extends Node3D
## Lumière des projecteurs et noyau arrêté, en rendu provisoire. Les personnages sont dans visuels/personnages/.

const CORE_DOWN_COLOR: Color = Color(0.08, 0.08, 0.09, 0.75)
# Le blanc froid de l'IA, à peine posé sur le sol.
const LIGHT_COLOR: Color = Color(0.91, 0.95, 0.92, 0.09)
## Même disque en vue réseau, où seuls les câbles sont colorés.
const LIGHT_COLOR_NETWORK: Color = Color(0.73, 0.74, 0.72, 0.08)
const LIGHT_HEIGHT: float = 0.02

var _sabotage: SabotageSystem
var _infiltration: InfiltrationSystem
var _factory: FactorySystem
var _network: NetworkSystem
var _light_material: StandardMaterial3D = _make_material(LIGHT_COLOR)
var _core_shade: MeshInstance3D
var _lights: Dictionary[int, MeshInstance3D] = {}


func setup(sabotage: SabotageSystem, infiltration: InfiltrationSystem, factory: FactorySystem, network: NetworkSystem) -> void:
	_sabotage = sabotage
	_infiltration = infiltration
	_factory = factory
	_network = network
	Events.building_placed.connect(func(id: int, _t: StringName, _c: Vector2i, _r: int) -> void: _add_light(id))
	Events.building_removed.connect(_on_building_removed)
	for id: int in _factory.buildings:
		_add_light(id)
	_core_shade = _make_core_shade()
	add_child(_core_shade)


func refresh() -> void:
	_core_shade.visible = _infiltration.is_core_down()
	for id: int in _lights:
		_lights[id].visible = _network.is_online(_factory.buildings[id])


func show_network_colors(enabled: bool) -> void:
	_light_material.albedo_color = LIGHT_COLOR_NETWORK if enabled else LIGHT_COLOR


func _on_building_removed(id: int, _cause: StringName) -> void:
	if _lights.has(id):
		_lights[id].queue_free()
		_lights.erase(id)


func _add_light(id: int) -> void:
	var building: Building = _factory.buildings[id]
	if building.type.id != SabotageSystem.FLOODLIGHT:
		return
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = _sabotage.light_range
	disc.bottom_radius = _sabotage.light_range
	disc.height = LIGHT_HEIGHT
	var light: MeshInstance3D = _make_mesh(disc, LIGHT_COLOR, Vector3(building.cell.x, LIGHT_HEIGHT, building.cell.y))
	light.material_override = _light_material
	light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(light)
	_lights[id] = light


# Voile sombre sur le noyau arrêté.
func _make_core_shade() -> MeshInstance3D:
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.6, 1.45, 0.6)
	var cell: Vector2i = _network.get_core().cell
	return _make_mesh(box, CORE_DOWN_COLOR, Vector3(cell.x, 0.75, cell.y))


func _make_mesh(mesh: Mesh, color: Color, offset: Vector3) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _make_material(color)
	instance.position = offset
	return instance


func _make_material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material
