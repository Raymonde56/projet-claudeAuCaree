extends Node3D
## Rendu gris provisoire de l'usine : lit la simulation et interpole, sans jamais la modifier.
## Une cellule de la grille mesure 1 mètre.

const ITEM_HEIGHT: float = 0.3
const MAX_ITEMS: int = 4096
const ITEM_COLORS: Dictionary[StringName, Color] = {
	&"metal": Color(0.36, 0.38, 0.4),
	&"plate": Color(0.88, 0.86, 0.8),
}
const TYPE_COLORS: Dictionary[StringName, Color] = {
	&"extractor": Color(0.5, 0.44, 0.38),
	&"smelter": Color(0.56, 0.38, 0.3),
	&"conveyor": Color(0.27, 0.28, 0.29),
	&"delivery": Color(0.42, 0.5, 0.45),
	&"relay": Color(0.46, 0.4, 0.3),
	&"generator": Color(0.4, 0.42, 0.34),
	&"floodlight": Color(0.36, 0.37, 0.4),
	&"counter": Color(0.34, 0.4, 0.42),
	&"timer": Color(0.42, 0.37, 0.4),
	&"gate": Color(0.33, 0.33, 0.32),
	&"core": Color(0.82, 0.85, 0.83),
}
const HUMAN_COLOR: Color = Color(0.82, 0.58, 0.3)
const ROBOT_COLOR: Color = Color(0.92, 0.95, 0.93)
const VALID_COLOR: Color = Color(0.85, 0.92, 0.86, 0.55)
const INVALID_COLOR: Color = Color(0.72, 0.25, 0.18, 0.55)
const PULSE_PER_TICK: float = 0.7
const PULSE_SIZE: float = 0.05
# Une épave est noircie, tassée et penchée.
const WRECK_COLOR: Color = Color(0.09, 0.08, 0.07, 0.72)
const WRECK_HEIGHT: float = 0.6
const WRECK_TILT: float = 0.22

var _factory: FactorySystem
var _nodes: Dictionary[int, Node3D] = {}
var _items: MultiMesh = MultiMesh.new()
var _preview: Node3D
var _preview_type: StringName
var _preview_material: StandardMaterial3D = StandardMaterial3D.new()
var _wreck_material: StandardMaterial3D = StandardMaterial3D.new()


func setup(factory: FactorySystem) -> void:
	_factory = factory
	_build_ground()
	_build_item_mesh()
	_preview_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_wreck_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_wreck_material.albedo_color = WRECK_COLOR
	Events.machine_state_changed.connect(_on_state_changed)
	Events.building_placed.connect(func(id: int, _t: StringName, _c: Vector2i, _r: int) -> void: _add_node(id))
	Events.building_removed.connect(_on_building_removed)
	Events.building_rotated.connect(func(id: int, steps: int) -> void: _nodes[id].rotation.y = _get_angle(steps))
	Events.operator_changed.connect(func(id: int, _operator: StringName) -> void: _show_operator(id))
	for id: int in _factory.buildings:
		_add_node(id)


func refresh(interpolation: float) -> void:
	_factory.update_layout()
	_draw_items(interpolation)
	var pulse: float = sin((SimulationRunner.simulation.tick + interpolation) * PULSE_PER_TICK) * PULSE_SIZE
	for id: int in _nodes:
		if _factory.buildings[id].is_machine() and not _factory.buildings[id].is_broken():
			var running: bool = _factory.buildings[id].state in [Building.RUNNING, Building.SLOWED]
			_nodes[id].get_node("Body").scale.y = 1.0 + pulse if running else 1.0


func show_preview(type_id: StringName, cell: Vector2i, rotation_steps: int, valid: bool) -> void:
	if _preview == null or _preview_type != type_id:
		hide_preview()
		_preview = _make_building(type_id)
		_preview_type = type_id
		for mesh: Node in _preview.find_children("*", "MeshInstance3D", true, false):
			(mesh as MeshInstance3D).material_override = _preview_material
		add_child(_preview)
	_preview_material.albedo_color = VALID_COLOR if valid else INVALID_COLOR
	_preview.position = _to_world(Vector2(cell))
	_preview.rotation.y = _get_angle(rotation_steps)


func hide_preview() -> void:
	if _preview != null:
		_preview.queue_free()
		_preview = null


func _on_state_changed(id: int, state: StringName) -> void:
	var broken: bool = state == Building.BROKEN
	var body: Node3D = _nodes[id].get_node("Body")
	body.scale.y = WRECK_HEIGHT if broken else 1.0
	body.rotation.z = WRECK_TILT if broken else 0.0
	for mesh: Node in body.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_overlay = _wreck_material if broken else null


func _on_building_removed(id: int, _cause: StringName) -> void:
	_nodes[id].queue_free()
	_nodes.erase(id)


func _add_node(id: int) -> void:
	var building: Building = _factory.buildings[id]
	var node: Node3D = _make_building(building.type.id)
	node.position = _to_world(Vector2(building.cell))
	node.rotation.y = _get_angle(building.rotation_steps)
	add_child(node)
	_nodes[id] = node
	_show_operator(id)


func _show_operator(id: int) -> void:
	var building: Building = _factory.buildings[id]
	if not building.is_machine():
		return
	var old: Node = _nodes[id].get_node_or_null("Operator")
	if old != null:
		old.free()
	var is_robot: bool = building.operator == Building.ROBOT
	var mesh: PrimitiveMesh = BoxMesh.new() if is_robot else CapsuleMesh.new()
	if is_robot:
		(mesh as BoxMesh).size = Vector3(0.2, 0.34, 0.2)
	else:
		(mesh as CapsuleMesh).radius = 0.09
		(mesh as CapsuleMesh).height = 0.36
	var figure: MeshInstance3D = _make_mesh(mesh, ROBOT_COLOR if is_robot else HUMAN_COLOR, Vector3(-0.3, 0.18, 0.38))
	figure.name = "Operator"
	_nodes[id].add_child(figure)


func _make_building(type_id: StringName) -> Node3D:
	var root: Node3D = Node3D.new()
	var color: Color = TYPE_COLORS[type_id]
	var body: Node3D = Node3D.new()
	body.name = "Body"
	root.add_child(body)
	match type_id:
		&"conveyor", &"gate":
			body.add_child(_make_mesh(_box(1.0, 0.2, 0.7), color, Vector3(0, 0.1, 0)))
			root.add_child(_make_arrow(Vector3(0.1, 0.205, 0), color.lightened(0.25)))
		&"extractor":
			body.add_child(_make_mesh(_box(0.75, 0.35, 0.6), color, Vector3(0, 0.175, -0.05)))
			body.add_child(_make_mesh(_cylinder(0.16, 0.6), color.lightened(0.15), Vector3(-0.1, 0.6, -0.05)))
			root.add_child(_make_arrow(Vector3(0.42, 0.06, 0), color.lightened(0.5)))
		&"smelter":
			body.add_child(_make_mesh(_box(0.75, 0.6, 0.6), color, Vector3(0, 0.3, -0.05)))
			body.add_child(_make_mesh(_cylinder(0.1, 0.6), color.darkened(0.2), Vector3(-0.2, 0.85, -0.2)))
			root.add_child(_make_arrow(Vector3(0.42, 0.06, 0), color.lightened(0.5)))
		&"delivery":
			body.add_child(_make_mesh(_box(0.96, 0.12, 0.96), color, Vector3(0, 0.06, 0)))
			body.add_child(_make_mesh(_box(0.5, 0.4, 0.5), color.lightened(0.2), Vector3(0, 0.32, 0)))
		&"relay":
			body.add_child(_make_mesh(_box(0.5, 0.1, 0.5), color, Vector3(0, 0.05, 0)))
			body.add_child(_make_mesh(_cylinder(0.06, 0.8), color.lightened(0.2), Vector3(0, 0.4, 0)))
		&"generator":
			body.add_child(_make_mesh(_box(0.85, 0.4, 0.6), color, Vector3(0, 0.2, 0)))
			body.add_child(_make_mesh(_cylinder(0.22, 0.35), color.lightened(0.2), Vector3(0, 0.55, 0)))
		&"counter", &"timer":
			body.add_child(_make_mesh(_box(0.6, 0.45, 0.6), color, Vector3(0, 0.225, 0)))
			if type_id == &"counter":
				root.add_child(_make_arrow(Vector3(0.42, 0.06, 0), color.lightened(0.5)))
		&"floodlight":
			body.add_child(_make_mesh(_box(0.4, 0.1, 0.4), color, Vector3(0, 0.05, 0)))
			body.add_child(_make_mesh(_cylinder(0.05, 1.3), color, Vector3(0, 0.65, 0)))
			body.add_child(_make_mesh(_box(0.5, 0.22, 0.3), color.lightened(0.6), Vector3(0, 1.35, 0)))
		&"core":
			body.add_child(_make_mesh(_box(0.9, 0.15, 0.9), color.darkened(0.5), Vector3(0, 0.075, 0)))
			body.add_child(_make_mesh(_box(0.45, 1.3, 0.45), color, Vector3(0, 0.75, 0)))
	return root


func _make_arrow(offset: Vector3, color: Color) -> MeshInstance3D:
	var prism: PrismMesh = PrismMesh.new()
	prism.size = Vector3(0.3, 0.2, 0.02)
	var arrow: MeshInstance3D = _make_mesh(prism, color, offset)
	arrow.rotation = Vector3(-PI / 2.0, -PI / 2.0, 0.0)
	return arrow


func _make_mesh(mesh: PrimitiveMesh, color: Color, offset: Vector3) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _make_material(color)
	instance.position = offset
	return instance


func _make_material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.85
	return material


func _box(x: float, y: float, z: float) -> BoxMesh:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(x, y, z)
	return mesh


func _cylinder(radius: float, height: float) -> CylinderMesh:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	return mesh


func _build_ground() -> void:
	var size: Vector2i = _factory.zone.size
	var center: Vector3 = _to_world(Vector2(size - Vector2i.ONE) / 2.0)
	add_child(_make_mesh(_box(size.x, 0.2, size.y), Color(0.5, 0.5, 0.49), center + Vector3(0, -0.1, 0)))
	var lines: ImmediateMesh = ImmediateMesh.new()
	lines.surface_begin(Mesh.PRIMITIVE_LINES)
	for x: int in size.x + 1:
		lines.surface_add_vertex(Vector3(x - 0.5, 0.005, -0.5))
		lines.surface_add_vertex(Vector3(x - 0.5, 0.005, size.y - 0.5))
	for z: int in size.y + 1:
		lines.surface_add_vertex(Vector3(-0.5, 0.005, z - 0.5))
		lines.surface_add_vertex(Vector3(size.x - 0.5, 0.005, z - 0.5))
	lines.surface_end()
	var grid: MeshInstance3D = MeshInstance3D.new()
	grid.mesh = lines
	grid.material_override = _make_material(Color(0.42, 0.42, 0.41))
	add_child(grid)
	for cell: Vector2i in _factory.zone.deposits:
		add_child(_make_mesh(_box(0.94, 0.03, 0.94), Color(0.34, 0.27, 0.22), _to_world(Vector2(cell))))


func _build_item_mesh() -> void:
	var mesh: BoxMesh = _box(0.24, 0.14, 0.24)
	var material: StandardMaterial3D = _make_material(Color.WHITE)
	material.vertex_color_use_as_albedo = true
	mesh.material = material
	_items.transform_format = MultiMesh.TRANSFORM_3D
	_items.use_colors = true
	_items.mesh = mesh
	_items.instance_count = MAX_ITEMS
	_items.visible_instance_count = 0
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	instance.multimesh = _items
	add_child(instance)


func _draw_items(interpolation: float) -> void:
	var index: int = 0
	for segment: ConveyorSegment in _factory.segments:
		var positions: PackedFloat32Array = segment.get_positions(interpolation)
		for i: int in positions.size():
			if index == MAX_ITEMS:
				break
			var point: Vector2 = segment.get_path_point(positions[i])
			_items.set_instance_transform(index, Transform3D(Basis.IDENTITY, _to_world(point) + Vector3(0, ITEM_HEIGHT, 0)))
			_items.set_instance_color(index, ITEM_COLORS[segment.items[i]])
			index += 1
	_items.visible_instance_count = index


func _to_world(point: Vector2) -> Vector3:
	return Vector3(point.x, 0.0, point.y)


func _get_angle(rotation_steps: int) -> float:
	return -rotation_steps * PI / 2.0
