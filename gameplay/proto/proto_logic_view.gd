extends Node3D
## Fils de signal, voyants et portes, en rendu provisoire. La version définitive est au rôle B.
##
## L'état se lit aussi à la forme : barrière en travers = fermée, barrière le long de la ligne = ouverte,
## barrière en diagonale = déviée. Un fil actif est épais, un fil inactif est fin.

const ACTIVE_COLOR: Color = Color(0.91, 0.94, 0.92)
const IDLE_COLOR: Color = Color(0.3, 0.33, 0.36)
const CLOSED_COLOR: Color = Color(0.8, 0.22, 0.16)
const WIRE_HEIGHT: float = 0.5
const ACTIVE_WIDTH: float = 0.06
const IDLE_WIDTH: float = 0.025
const LABEL_HEIGHT: float = 0.85
const GATE_ARM: StringName = &"gate_arm"
## L'aiguille passe au-dessus des objets, sous la couronne de la porte.
const ARM_HEIGHT: float = 0.424
## Trait de couleur posé sur l'aiguille : il dit l'état de la porte.
const LAMP_SIZE: Vector3 = Vector3(0.62, 0.012, 0.022)
const LAMP_LIFT: float = 0.028
const BAR_ANGLES: Dictionary[StringName, float] = {
	&"open": 0.0,
	&"closed": PI / 2.0,
	&"diverted": -PI / 4.0,
}

var _logic: LogicSystem
var _factory: FactorySystem
var _arm_material: ShaderMaterial
var _labels: Dictionary[int, Label3D] = {}
var _bars: Dictionary[int, MeshInstance3D] = {}
var _wires: Dictionary[int, MeshInstance3D] = {}


func setup(logic: LogicSystem, factory: FactorySystem, control_map: ControlMap) -> void:
	_logic = logic
	_factory = factory
	_arm_material = FactoryMaterials.make_object_material()
	control_map.apply_to(_arm_material)
	Events.building_placed.connect(func(id: int, _t: StringName, _c: Vector2i, _r: int) -> void: _add(id))
	Events.building_removed.connect(_on_building_removed)
	Events.logic_wire_changed.connect(func(gate_id: int, _source_id: int) -> void: _drop(_wires, gate_id))
	for id: int in _factory.buildings:
		_add(id)


func refresh() -> void:
	for id: int in _labels:
		var source: LogicSource = _logic.sources[id]
		_labels[id].text = ("%d / %d" % [_logic.get_count(source), source.get_setting()]) if source.is_counter() else "%d s" % source.get_setting()
		_labels[id].modulate = ACTIVE_COLOR if source.active else ACTIVE_COLOR.darkened(0.2)
	for id: int in _bars:
		var gate: Building = _factory.buildings[id]
		_bars[id].rotation.y = -gate.rotation_steps * PI / 2.0 + BAR_ANGLES[gate.state]
		_set_color(_bars[id], CLOSED_COLOR if gate.state == Building.CLOSED else ACTIVE_COLOR)
	for id: int in _logic.wires:
		_draw_wire(id, _logic.sources[_logic.wires[id]])


func _add(id: int) -> void:
	var building: Building = _factory.buildings[id]
	var place: Vector3 = Vector3(building.cell.x, 0.0, building.cell.y)
	if building.is_gate():
		_bars[id] = _make_bar(LAMP_SIZE, place + Vector3.UP * (ARM_HEIGHT + LAMP_LIFT))
		_bars[id].add_child(_make_arm())
	elif building.type.id in [LogicSource.COUNTER, LogicSource.TIMER]:
		var label: Label3D = Label3D.new()
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 64
		label.pixel_size = 0.009
		label.outline_size = 16
		label.position = place + Vector3.UP * LABEL_HEIGHT
		add_child(label)
		_labels[id] = label


func _on_building_removed(id: int, _cause: StringName) -> void:
	for nodes: Dictionary in [_labels, _bars, _wires]:
		_drop(nodes, id)


func _drop(nodes: Dictionary, id: int) -> void:
	if nodes.has(id):
		nodes[id].queue_free()
		nodes.erase(id)


func _draw_wire(gate_id: int, source: LogicSource) -> void:
	var gate: Building = _factory.buildings[gate_id]
	if not _wires.has(gate_id):
		var start: Vector3 = Vector3(source.building.cell.x, WIRE_HEIGHT, source.building.cell.y)
		var end: Vector3 = Vector3(gate.cell.x, WIRE_HEIGHT, gate.cell.y)
		_wires[gate_id] = _make_bar(Vector3(1.0, 1.0, start.distance_to(end)), (start + end) / 2.0)
		_wires[gate_id].look_at(end)
	var width: float = ACTIVE_WIDTH if source.active else IDLE_WIDTH
	var mesh: BoxMesh = _wires[gate_id].mesh
	mesh.size = Vector3(width, width, mesh.size.z)
	_set_color(_wires[gate_id], ACTIVE_COLOR if source.active else IDLE_COLOR)


func _make_bar(size: Vector3, place: Vector3) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var bar: MeshInstance3D = MeshInstance3D.new()
	bar.mesh = mesh
	bar.material_override = material
	bar.position = place
	add_child(bar)
	return bar


func _make_arm() -> MeshInstance3D:
	var arm: MeshInstance3D = MeshInstance3D.new()
	arm.mesh = ModelLibrary.get_mesh(GATE_ARM)
	arm.material_override = _arm_material
	arm.position = Vector3.DOWN * LAMP_LIFT
	return arm


func _set_color(bar: MeshInstance3D, color: Color) -> void:
	(bar.material_override as StandardMaterial3D).albedo_color = color
