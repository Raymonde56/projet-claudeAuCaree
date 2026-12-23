extends Node3D
## Volumes gris des chapitres 2 à 4 : maisons, marché, syndicat, caserne, pylône, foreuse, assembleur, atelier et gisements de silicium.
## Un volume disparaît dès que le modèle du même nom existe dans assets/modeles/ (rôle B).
##
## Fenêtres d'une maison : ambre tant qu'elle vit sur ses vieilles lampes, blanc froid quand l'usine
## l'éclaire, noires et volets penchés pendant une panne.

const WALL: Color = Color("#8C8A84")
const ROOF: Color = Color("#8E4A2A")
const METAL_SHEET: Color = Color("#66776E")
const STEEL: Color = Color("#747A7A")
const COPPER: Color = Color("#B06A3E")
const DARK: Color = Color("#22262A")
const GLASS: Color = Color("#7FA6A1")
const WINDOW_COLORS: Dictionary[StringName, Color] = {
	&"waiting": Color("#E39B3B"),
	&"served": Color("#E8F1EA"),
	&"outage": Color("#22262A"),
}
const DRAWN_TYPES: Array[StringName] = [
	VillageSystem.HOUSE, VillageSystem.MARKET, UnionSystem.HALL, &"drill", &"assembler", &"workshop",
	MilitiaSystem.BARRACKS, MilitiaSystem.PYLON,
]
const SHUTTER_TILT: float = 0.35
## En grève, le drapeau est en berne.
const FLAG_HIGH: float = 1.3
const FLAG_LOW: float = 1.0
const WRECK_HEIGHT: float = 0.6
const WRECK_TILT: float = 0.22
const PULSE_PER_TICK: float = 0.7
const PULSE_SIZE: float = 0.05
const VALID_COLOR: Color = Color(0.85, 0.92, 0.86, 0.55)
const INVALID_COLOR: Color = Color(0.72, 0.25, 0.18, 0.55)
const OPERATOR_COLORS: Dictionary[StringName, Color] = {
	&"human": Color("#E39B3B"),
	&"robot": Color("#E8F1EA"),
}

var _factory: FactorySystem
var _village: VillageSystem
var _union: UnionSystem
var _nodes: Dictionary[int, Node3D] = {}
var _preview: Node3D
var _preview_type: StringName


func setup(factory: FactorySystem, village: VillageSystem, union: UnionSystem) -> void:
	_factory = factory
	_union = union
	_village = village
	Events.building_placed.connect(func(id: int, _t: StringName, _c: Vector2i, _r: int) -> void: _add(id))
	Events.building_removed.connect(_on_building_removed)
	Events.building_rotated.connect(_on_building_rotated)
	for cell: Vector2i in factory.zone.silicon_deposits:
		_add_deposit(cell)
	for id: int in factory.buildings:
		_add(id)


func refresh(interpolation: float) -> void:
	for house: Building in _village.get_houses():
		if _nodes.has(house.id):
			_show_house(_nodes[house.id], _village.get_house_state(house))
	var pulse: float = sin((SimulationRunner.simulation.tick + interpolation) * PULSE_PER_TICK) * PULSE_SIZE
	for id: int in _nodes:
		if _factory.buildings[id].type.id == UnionSystem.HALL:
			_show_hall(_nodes[id])
		if _factory.buildings[id].type.id == MilitiaSystem.PYLON:
			_show_pylon(_nodes[id], _factory.buildings[id])
		if _factory.buildings[id].is_machine():
			_show_machine(_nodes[id], _factory.buildings[id], pulse)


## Vrai si ce bâtiment est dessiné ici, faute de modèle définitif.
func draws(type_id: StringName) -> bool:
	return type_id in DRAWN_TYPES and not ModelLibrary.has_model(type_id)


func show_preview(type_id: StringName, cell: Vector2i, rotation_steps: int, valid: bool) -> void:
	if _preview == null or _preview_type != type_id:
		hide_preview()
		_preview = _make_building(type_id)
		_preview_type = type_id
		add_child(_preview)
	for mesh: Node in _preview.find_children("*", "MeshInstance3D", true, false):
		_paint(mesh, VALID_COLOR if valid else INVALID_COLOR)
	_place(_preview, cell, rotation_steps)


func hide_preview() -> void:
	if _preview != null:
		_preview.queue_free()
		_preview = null


func _add(id: int) -> void:
	var building: Building = _factory.buildings[id]
	if not draws(building.type.id):
		return
	_nodes[id] = _make_building(building.type.id)
	_place(_nodes[id], building.cell, building.rotation_steps)
	add_child(_nodes[id])


func _on_building_removed(id: int, _cause: StringName) -> void:
	if _nodes.has(id):
		_nodes[id].queue_free()
		_nodes.erase(id)


func _on_building_rotated(id: int, steps: int) -> void:
	if _nodes.has(id):
		_place(_nodes[id], _factory.buildings[id].cell, steps)


func _place(node: Node3D, cell: Vector2i, rotation_steps: int) -> void:
	node.position = Vector3(cell.x, 0.0, cell.y)
	node.rotation.y = -rotation_steps * PI / 2.0


func _show_house(node: Node3D, state: StringName) -> void:
	for index: int in 2:
		var pane: MeshInstance3D = node.get_node("Window%d" % index)
		_paint(pane, WINDOW_COLORS[state])
		(pane.material_override as StandardMaterial3D).emission_enabled = state != VillageSystem.OUTAGE
		(pane.material_override as StandardMaterial3D).emission = WINDOW_COLORS[state]
		pane.rotation.x = SHUTTER_TILT if state == VillageSystem.OUTAGE else 0.0


# Drapeau : ambre au calme, rouille pendant un préavis ou une grève, blanc froid une fois l'accord signé.
func _show_hall(node: Node3D) -> void:
	var color: Color = WINDOW_COLORS[&"waiting"] if _union.phase == UnionSystem.CALM else ROOF
	var flag: MeshInstance3D = node.get_node("Flag")
	_paint(flag, WINDOW_COLORS[&"served"] if _union.is_signed else color)
	flag.position.y = FLAG_LOW if _union.phase == UnionSystem.STRIKE else FLAG_HIGH


# Pointe blanche quand il est armé, éteinte sinon ; penché quand il est détruit.
func _show_pylon(node: Node3D, pylon: Building) -> void:
	_paint(node.get_node("Body/Tip"), WINDOW_COLORS[&"served"] if SimulationRunner.militia.is_armed(pylon) else DARK)
	(node.get_node("Body") as Node3D).rotation.z = WRECK_TILT * 2.0 if pylon.is_broken() else 0.0


func _show_machine(node: Node3D, machine: Building, pulse: float) -> void:
	var body: Node3D = node.get_node("Body")
	var broken: bool = machine.is_broken()
	body.rotation.z = WRECK_TILT if broken else 0.0
	body.scale.y = WRECK_HEIGHT if broken else 1.0 + (pulse if machine.state in [Building.RUNNING, Building.SLOWED] else 0.0)
	var figure: MeshInstance3D = node.get_node("Operator")
	figure.visible = not broken
	_paint(figure, OPERATOR_COLORS[machine.operator])


func _make_building(type_id: StringName) -> Node3D:
	var root: Node3D = Node3D.new()
	var body: Node3D = Node3D.new()
	body.name = "Body"
	root.add_child(body)
	match type_id:
		VillageSystem.HOUSE:
			body.add_child(_make_box(Vector3(0.78, 0.5, 0.66), Vector3(0, 0.25, 0), WALL))
			var roof: PrismMesh = PrismMesh.new()
			roof.size = Vector3(0.76, 0.34, 0.88)
			var top: MeshInstance3D = _make_mesh(roof, Vector3(0, 0.67, 0), ROOF)
			top.rotation.y = PI / 2.0
			body.add_child(top)
			for index: int in 2:
				var pane: MeshInstance3D = _make_box(Vector3(0.04, 0.2, 0.16), Vector3(0.4, 0.3, -0.16 + 0.32 * index), DARK)
				pane.name = "Window%d" % index
				root.add_child(pane)
		VillageSystem.MARKET:
			body.add_child(_make_box(Vector3(0.94, 0.12, 0.94), Vector3(0, 0.06, 0), WALL))
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				body.add_child(_make_box(Vector3(0.06, 0.7, 0.06), Vector3(corner.x * 0.4, 0.45, corner.y * 0.4), STEEL))
			body.add_child(_make_box(Vector3(1.0, 0.06, 1.0), Vector3(0, 0.82, 0), ROOF))
			body.add_child(_make_box(Vector3(0.4, 0.22, 0.4), Vector3(0, 0.23, 0), WINDOW_COLORS[&"waiting"].darkened(0.35)))
		UnionSystem.HALL:
			body.add_child(_make_box(Vector3(0.94, 0.62, 0.8), Vector3(0, 0.31, 0), WALL))
			body.add_child(_make_box(Vector3(1.0, 0.1, 0.9), Vector3(0, 0.66, 0), ROOF))
			body.add_child(_make_box(Vector3(0.24, 0.4, 0.04), Vector3(0, 0.2, 0.41), DARK))
			body.add_child(_make_box(Vector3(0.04, 0.8, 0.04), Vector3(-0.3, 1.08, 0), STEEL))
			var flag: MeshInstance3D = _make_box(Vector3(0.4, 0.24, 0.03), Vector3(-0.08, FLAG_HIGH, 0), ROOF)
			flag.name = "Flag"
			root.add_child(flag)
		MilitiaSystem.BARRACKS:
			body.add_child(_make_box(Vector3(0.96, 0.7, 0.9), Vector3(0, 0.35, 0), STEEL))
			body.add_child(_make_box(Vector3(1.0, 0.1, 0.96), Vector3(0, 0.74, 0), DARK))
			body.add_child(_make_box(Vector3(0.34, 0.6, 0.34), Vector3(-0.28, 1.05, -0.26), WALL))
			body.add_child(_make_box(Vector3(0.42, 0.08, 0.42), Vector3(-0.28, 1.38, -0.26), ROOF))
			body.add_child(_make_box(Vector3(0.04, 0.46, 0.4), Vector3(0.49, 0.23, 0), DARK))
		MilitiaSystem.PYLON:
			body.add_child(_make_box(Vector3(0.6, 0.16, 0.6), Vector3(0, 0.08, 0), WALL))
			body.add_child(_make_box(Vector3(0.16, 1.1, 0.16), Vector3(0, 0.7, 0), STEEL))
			for level: int in 3:
				body.add_child(_make_box(Vector3(0.4, 0.06, 0.4), Vector3(0, 0.75 + 0.18 * level, 0), COPPER))
			var tip: MeshInstance3D = _make_box(Vector3(0.2, 0.2, 0.2), Vector3(0, 1.35, 0), DARK)
			tip.name = "Tip"
			body.add_child(tip)
		&"workshop":
			body.add_child(_make_box(Vector3(0.86, 0.34, 0.6), Vector3(0, 0.17, -0.1), WALL))
			body.add_child(_make_box(Vector3(0.9, 0.06, 0.66), Vector3(0, 0.37, -0.1), METAL_SHEET))
			body.add_child(_make_box(Vector3(0.9, 0.5, 0.06), Vector3(0, 0.6, -0.4), STEEL))
			body.add_child(_make_box(Vector3(0.2, 0.14, 0.2), Vector3(0.1, 0.47, -0.1), WINDOW_COLORS[&"waiting"]))
			_add_machine_parts(root)
		&"drill":
			body.add_child(_make_box(Vector3(0.7, 0.3, 0.7), Vector3(0, 0.15, 0), METAL_SHEET))
			var bit: CylinderMesh = CylinderMesh.new()
			bit.top_radius = 0.16
			bit.bottom_radius = 0.05
			bit.height = 0.8
			body.add_child(_make_mesh(bit, Vector3(0, 0.65, 0), GLASS))
			_add_machine_parts(root)
		&"assembler":
			body.add_child(_make_box(Vector3(0.84, 0.46, 0.8), Vector3(0, 0.23, 0), METAL_SHEET))
			body.add_child(_make_box(Vector3(0.5, 0.18, 0.5), Vector3(0, 0.55, 0), GLASS))
			body.add_child(_make_box(Vector3(0.08, 0.5, 0.08), Vector3(-0.28, 0.7, 0), STEEL))
			_add_machine_parts(root)
	return root


# Flèche de sortie et personnage au poste, communs aux machines.
func _add_machine_parts(root: Node3D) -> void:
	var arrow: PrismMesh = PrismMesh.new()
	arrow.size = Vector3(0.24, 0.16, 0.03)
	var pointer: MeshInstance3D = _make_mesh(arrow, Vector3(0.5, 0.5, 0), WINDOW_COLORS[&"served"])
	pointer.rotation = Vector3(-PI / 2.0, -PI / 2.0, 0.0)
	root.add_child(pointer)
	var figure: MeshInstance3D = _make_box(Vector3(0.16, 0.36, 0.16), Vector3(-0.32, 0.18, 0.44), STEEL)
	figure.name = "Operator"
	root.add_child(figure)


func _add_deposit(cell: Vector2i) -> void:
	for index: int in 5:
		var angle: float = TAU * index / 5.0 + cell.x * 0.7 + cell.y
		var size: float = 0.2 + 0.08 * (index % 3)
		var stone: MeshInstance3D = _make_box(Vector3(size, 0.12 + size * 0.3, size), Vector3(cos(angle) * 0.3, 0.05, sin(angle) * 0.3), GLASS.lerp(WALL, 0.25 * (index % 3)))
		stone.rotation.y = angle
		stone.position += Vector3(cell.x, 0.0, cell.y)
		add_child(stone)


func _make_box(size: Vector3, place: Vector3, color: Color) -> MeshInstance3D:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	return _make_mesh(box, place, color)


func _make_mesh(mesh: Mesh, place: Vector3, color: Color) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = place
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.roughness = 0.9
	instance.material_override = material
	_paint(instance, color)
	return instance


func _paint(instance: MeshInstance3D, color: Color) -> void:
	var material: StandardMaterial3D = instance.material_override
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if color.a < 1.0 else BaseMaterial3D.TRANSPARENCY_DISABLED
