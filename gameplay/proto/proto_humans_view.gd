extends Node3D
## Saboteurs et lumière des projecteurs, en rendu provisoire. La version définitive est au rôle B.

const BODY_COLOR: Color = Color(0.24, 0.2, 0.18)
const MARKER_COLORS: Dictionary[StringName, Color] = {
	&"approaching": Color(0.9, 0.58, 0.2),
	&"cutting": Color(0.8, 0.22, 0.16),
	&"breaking": Color(0.8, 0.22, 0.16),
	&"fleeing": Color(0.75, 0.76, 0.74),
}
# Le blanc froid de l'IA, à peine posé sur le sol.
const LIGHT_COLOR: Color = Color(0.91, 0.95, 0.92, 0.09)
## Même disque en vue réseau, où seuls les câbles sont colorés.
const LIGHT_COLOR_NETWORK: Color = Color(0.73, 0.74, 0.72, 0.08)
const LIGHT_HEIGHT: float = 0.02
const MARKER_HEIGHT: float = 1.25
const CROUCH: float = 0.7

var _sabotage: SabotageSystem
var _factory: FactorySystem
var _network: NetworkSystem
var _light_material: StandardMaterial3D = _make_material(LIGHT_COLOR)
var _figures: Dictionary[int, Node3D] = {}
var _lights: Dictionary[int, MeshInstance3D] = {}


func setup(sabotage: SabotageSystem, factory: FactorySystem, network: NetworkSystem) -> void:
	_sabotage = sabotage
	_factory = factory
	_network = network
	Events.human_state_changed.connect(_on_state_changed)
	Events.building_placed.connect(func(id: int, _t: StringName, _c: Vector2i, _r: int) -> void: _add_light(id))
	Events.building_removed.connect(_on_building_removed)
	for id: int in _factory.buildings:
		_add_light(id)


func refresh(interpolation: float) -> void:
	for saboteur: Saboteur in _sabotage.saboteurs:
		var point: Vector2 = saboteur.get_position(interpolation)
		_figures[saboteur.id].position = Vector3(point.x, 0.0, point.y)
	for id: int in _lights:
		_lights[id].visible = _network.is_online(_factory.buildings[id])


func show_network_colors(enabled: bool) -> void:
	_light_material.albedo_color = LIGHT_COLOR_NETWORK if enabled else LIGHT_COLOR


func _on_state_changed(id: int, state: StringName) -> void:
	if state == Saboteur.GONE:
		_figures[id].queue_free()
		_figures.erase(id)
		return
	if not _figures.has(id):
		_figures[id] = _make_figure()
		add_child(_figures[id])
	var marker: MeshInstance3D = _figures[id].get_node("Marker")
	(marker.material_override as StandardMaterial3D).albedo_color = MARKER_COLORS[state]
	(_figures[id].get_node("Body") as Node3D).scale.y = CROUCH if state in [Saboteur.CUTTING, Saboteur.BREAKING] else 1.0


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


func _make_figure() -> Node3D:
	var figure: Node3D = Node3D.new()
	var capsule: CapsuleMesh = CapsuleMesh.new()
	capsule.radius = 0.16
	capsule.height = 0.8
	var body: Node3D = Node3D.new()
	body.name = "Body"
	body.add_child(_make_mesh(capsule, BODY_COLOR, Vector3(0, 0.4, 0)))
	figure.add_child(body)
	var pointer: CylinderMesh = CylinderMesh.new()
	pointer.top_radius = 0.18
	pointer.bottom_radius = 0.0
	pointer.height = 0.32
	var marker: MeshInstance3D = _make_mesh(pointer, BODY_COLOR, Vector3(0, MARKER_HEIGHT, 0))
	marker.name = "Marker"
	figure.add_child(marker)
	return figure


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
