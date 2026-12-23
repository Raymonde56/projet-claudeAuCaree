class_name TrialView
extends Node3D
## Dessine la version test « Aiguillage » avec les modèles, tapis et matières du jeu.

const WHEELS_SHADER: Shader = preload("res://visuels/convoyeurs/junction_wheels.gdshader")
## Emprise de l'IA, la même partout : l'essai montre des pièces déjà tenues.
const CONTROL: float = 0.85
const AREA: AABB = AABB(Vector3(-2, 0, -2), Vector3(30, 3, 20))
const GROUND_SIDE: float = 90.0
## Les galets commencent à pivoter un peu avant l'objet.
const WHEEL_LEAD: float = 0.2
const WHEELS_AT_REST: float = 9.0
const VALID: Color = Color(0.909, 0.945, 0.918, 0.1)
const INVALID: Color = Color(0.816, 0.286, 0.184, 0.6)
const PREVIEW_LIFT: float = 0.01
const PREVIEW_SCALE: float = 1.01
const NO_CELL: Vector2i = Vector2i(-1, -1)
const TARGET_SIZE: Vector3 = Vector3(1.04, 0.6, 1.04)
const FRAME_WIDTH: float = 0.07
const FRAME_HEIGHT: float = 0.03

var _floor: TrialFloor
var _seen_version: int = -1
var _object_material: ShaderMaterial
var _belt_material: ShaderMaterial
var _frame_material: ShaderMaterial
var _control: ImageTexture
var _bodies: Node3D = Node3D.new()
## Virage d'un tapis, ou forme d'un raccord -> lot de tapis.
var _belts: Dictionary[Variant, InstanceBatch] = {}
var _items: Dictionary[StringName, InstanceBatch] = {}
var _wheels: InstanceBatch
var _preview: Node3D = Node3D.new()
var _preview_id: StringName
var _preview_material: StandardMaterial3D = StandardMaterial3D.new()
var _target: MeshInstance3D = MeshInstance3D.new()
var _frames: Dictionary[Vector2i, Node3D] = {}


func setup(trial_floor: TrialFloor, resources: Array[StringName], marked_cells: Array[Vector2i]) -> void:
	_floor = trial_floor
	var image: Image = Image.create_empty(1, 1, false, Image.FORMAT_RF)
	image.fill(Color(CONTROL, 0.0, 0.0))
	_control = ImageTexture.create_from_image(image)
	_object_material = _connect_control(FactoryMaterials.make_object_material())
	_belt_material = _connect_control(FactoryMaterials.make(ConveyorsView.BELT_SHADER))
	_frame_material = _connect_control(FactoryMaterials.make_tiled_material())
	_add_ground()
	add_child(_bodies)
	for turn: int in ConveyorsView.TURNS:
		_belts[turn] = _add_batch(ConveyorMesh.build(turn, _belt_material, _frame_material))
	for shape: StringName in [&"merger_2", &"merger_3", &"splitter_2", &"splitter_3"]:
		_belts[shape] = _add_batch(_build_junction(shape, _belt_material, _frame_material))
	_wheels = _add_batch(JunctionMesh.build_wheels(_connect_control(FactoryMaterials.make(WHEELS_SHADER))))
	for resource: StringName in resources:
		_items[resource] = _add_batch(_make_item_mesh(resource))
	_preview_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_preview_material.emission_enabled = true
	_preview.hide()
	add_child(_preview)
	_build_target()
	for cell: Vector2i in marked_cells:
		_frames[cell] = _make_marker(cell)


func refresh() -> void:
	if _seen_version != _floor.version:
		_seen_version = _floor.version
		_rebuild_bodies()
	for batch: InstanceBatch in _belts.values() + _items.values() + [_wheels]:
		batch.clear()
	for piece: TrialPiece in _floor.pieces.values():
		_draw_piece(piece)
	for batch: InstanceBatch in _belts.values() + _items.values() + [_wheels]:
		batch.commit()


func show_preview(id: StringName, cell: Vector2i, steps: int, is_valid: bool) -> void:
	if _preview_id != id:
		_preview_id = id
		_build_preview(id)
	_preview.show()
	_preview.position = Vector3(cell.x, PREVIEW_LIFT, cell.y)
	_preview.rotation.y = -steps * PI / 2.0
	_preview_material.albedo_color = VALID if is_valid else INVALID
	_preview_material.emission = Color(_preview_material.albedo_color, 1.0) * 0.35


func hide_preview() -> void:
	_preview.hide()


## Pièce sur le point d'être démontée, sous un voile rouge.
func show_target(cell: Vector2i) -> void:
	_target.visible = cell != NO_CELL
	_target.position = Vector3(cell.x, TARGET_SIZE.y / 2.0, cell.y)


func _build_target() -> void:
	var box: BoxMesh = BoxMesh.new()
	box.size = TARGET_SIZE
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = INVALID
	_target.mesh = box
	_target.material_override = material
	_target.hide()
	add_child(_target)


func _draw_piece(piece: TrialPiece) -> void:
	if piece.id == TrialPiece.SOURCE or piece.id == TrialPiece.BIN:
		return
	var direction: Vector2i = TrialFloor.DIRECTIONS[piece.steps]
	var shape: StringName = TrialPiece.get_shape(piece.id)
	var is_belt: bool = not _belts.has(shape)
	var turn: int = piece.get_belt_turn() if is_belt else 0
	_belts[turn if is_belt else shape].add(piece.cell, direction, Vector4(piece.belt_offset, 0.0, turn, 0.0))
	for item: TrialItem in piece.items:
		_items[item.resource].add(piece.cell, TrialFloor.DIRECTIONS[item.exit_steps], Vector4(item.progress, 0.0, item.turn, 0.0))
	if piece.is_splitter():
		var front: float = piece.items.back().progress + WHEEL_LEAD if not piece.items.is_empty() else WHEELS_AT_REST
		_wheels.add(piece.cell, direction, Vector4(piece.turns.x, piece.turns.y, front, 0.0))


func _rebuild_bodies() -> void:
	for old: Node in _bodies.get_children():
		_bodies.remove_child(old)
		old.queue_free()
	for piece: TrialPiece in _floor.pieces.values():
		if ModelLibrary.has_model(piece.id):
			var body: Node3D = ModelLibrary.instantiate(piece.id)
			_bodies.add_child(body)
			body.position = Vector3(piece.cell.x, 0.0, piece.cell.y)
			body.rotation.y = -piece.steps * PI / 2.0
			for side: int in piece.rules:
				var tray_sign: Node3D = ModelLibrary.instantiate(piece.rules[side])
				body.add_child(tray_sign)
				tray_sign.transform = SortSigns.get_transform(side, piece.rules[side])
			_dress(body)
	for cell: Vector2i in _frames:
		_frames[cell].visible = not _floor.pieces.has(cell)


func _dress(body: Node3D) -> void:
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = _object_material
		mesh.set_instance_shader_parameter(&"power", 1.0)
		mesh.set_instance_shader_parameter(&"old_lamp", 1.0)


func _build_preview(id: StringName) -> void:
	for old: Node in _preview.get_children():
		_preview.remove_child(old)
		old.queue_free()
	var shape: StringName = TrialPiece.get_shape(id)
	var belt: MeshInstance3D = MeshInstance3D.new()
	var is_belt: bool = not _belts.has(shape)
	belt.mesh = _belts[0 if is_belt else shape].multimesh.mesh
	_preview.add_child(belt)
	if ModelLibrary.has_model(id):
		var body: Node3D = ModelLibrary.instantiate(id)
		_preview.add_child(body)
		_dress(body)
	# La vraie pièce sous un voile : on distingue ses entrées et ses sorties avant de la poser.
	for mesh: MeshInstance3D in _preview.find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = _preview_material
	_preview.scale = Vector3.ONE * PREVIEW_SCALE


func _build_junction(shape: StringName, belt: Material, frame: Material) -> ArrayMesh:
	var sides: Array = TrialPiece.SHAPES[shape]
	var inputs: Array[int] = []
	inputs.assign(sides[0])
	var outputs: Array[int] = []
	outputs.assign(sides[1])
	return JunctionMesh.build_merger(inputs, belt, frame) if outputs.size() == 1 else JunctionMesh.build_splitter(outputs, belt, frame)


func _make_item_mesh(resource: StringName) -> Mesh:
	var builder: SurfaceTool = SurfaceTool.new()
	builder.append_from(ModelLibrary.get_mesh(resource), 0, Transform3D(Basis.IDENTITY, Vector3.UP * ConveyorMesh.HEIGHT))
	builder.set_material(_connect_control(FactoryMaterials.make(ConveyorsView.ITEM_SHADER)))
	return builder.commit()


func _add_ground() -> void:
	var ground: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2.ONE * GROUND_SIDE
	ground.mesh = plane
	ground.position = AREA.get_center() * Vector3(1, 0, 1)
	ground.material_override = _connect_control(FactoryMaterials.make_ground_material())
	add_child(ground)


# Cadre au sol : ici, il manque une pièce.
func _make_marker(cell: Vector2i) -> Node3D:
	var marker: Node3D = Node3D.new()
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = UiPalette.SODIUM
	material.emission_enabled = true
	material.emission = UiPalette.SODIUM
	for side: int in 4:
		var bar: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(FRAME_WIDTH, FRAME_HEIGHT, 1.0)
		bar.mesh = box
		bar.material_override = material
		bar.position = Vector3(0.5 - FRAME_WIDTH / 2.0, FRAME_HEIGHT / 2.0, 0.0).rotated(Vector3.UP, side * PI / 2.0)
		bar.rotation.y = side * PI / 2.0
		marker.add_child(bar)
	marker.position = Vector3(cell.x, 0.0, cell.y)
	add_child(marker)
	return marker


func _add_batch(mesh: Mesh) -> InstanceBatch:
	var batch: InstanceBatch = InstanceBatch.new(mesh, AREA)
	add_child(batch)
	return batch


func _connect_control(material: ShaderMaterial) -> ShaderMaterial:
	material.set_shader_parameter("control_map", _control)
	material.set_shader_parameter("zone_size", Vector2(TrialFloor.SIZE))
	return material
