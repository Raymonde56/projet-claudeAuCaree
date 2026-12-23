class_name ConveyorsView
extends Node3D
## Dessine tous les convoyeurs et leurs items, sans un nœud par objet.
##
## Les positions ne sont relues qu'à chaque tick ; entre deux ticks, seuls deux réglages de shader changent.
## Prototype gris : formes et couleurs provisoires, en attendant la direction artistique.

const BELT_SHADER: Shader = preload("res://visuels/convoyeurs/conveyor_belt.gdshader")
const ITEM_SHADER: Shader = preload("res://visuels/convoyeurs/conveyor_item.gdshader")
const FRAME_COLOR: Color = Color(0.21, 0.22, 0.23)
const METAL_COLOR: Color = Color(0.5, 0.52, 0.54)
const PLATE_COLOR: Color = Color(0.88, 0.86, 0.8)
const UNKNOWN_COLOR: Color = Color(0.7, 0.7, 0.7)
const TURNS: Array[int] = [-1, 0, 1]
const VIEW_HEIGHT: float = 2.0
const NEVER: int = -1


var _factory: FactorySystem
var _area: AABB
var _belt_material: ShaderMaterial = ShaderMaterial.new()
var _item_materials: Array[ShaderMaterial] = []
## Virage -> lot de convoyeurs.
var _belt_batches: Dictionary[int, InstanceBatch] = {}
## Ressource -> lot d'items.
var _item_batches: Dictionary[StringName, InstanceBatch] = {}
## Identifiant du convoyeur -> tapis.
var _belts: Dictionary[int, ConveyorBelt] = {}
var _lines: Array[ConveyorLine] = []
var _layout_changed: bool = true
var _belts_changed: bool = false
var _last_tick: int = NEVER


func setup(factory: FactorySystem) -> void:
	_factory = factory
	_area = AABB(Vector3(-1.0, 0.0, -1.0), Vector3(factory.zone.size.x + 1.0, VIEW_HEIGHT, factory.zone.size.y + 1.0))
	_belt_material.shader = BELT_SHADER
	var frame_material: StandardMaterial3D = StandardMaterial3D.new()
	frame_material.albedo_color = FRAME_COLOR
	frame_material.roughness = 0.85
	for turn: int in TURNS:
		_belt_batches[turn] = _add_batch(ConveyorMesh.build(turn, _belt_material, frame_material))
	Events.building_placed.connect(func(_id: int, _type: StringName, _cell: Vector2i, _steps: int) -> void: _layout_changed = true)
	Events.building_removed.connect(func(_id: int, _cause: StringName) -> void: _layout_changed = true)
	Events.building_rotated.connect(func(_id: int, _steps: int) -> void: _layout_changed = true)


## À appeler à chaque image, après la simulation.
func refresh(tick: int, interpolation: float) -> void:
	if tick != _last_tick and _has_turned_gate():
		_layout_changed = true
	var rebuilt: bool = _layout_changed
	if _layout_changed:
		_layout_changed = false
		_factory.update_layout()
		_rebuild_lines()
	if rebuilt or tick != _last_tick:
		_redraw(tick)
	_commit_belts()
	_belt_material.set_shader_parameter("belt_phase", _get_phase(tick, interpolation))
	for material: ShaderMaterial in _item_materials:
		material.set_shader_parameter("interpolation", interpolation)


func count_items() -> int:
	var total: int = 0
	for batch: InstanceBatch in _item_batches.values():
		total += batch.count
	return total


# --- Tracé ---

# Une porte qui dévie n'émet aucun signal de construction. On compare sa sortie plutôt que d'écouter
# `gate_state_changed` : une porte fermée qui se vide change de sortie sans changer d'état.
func _has_turned_gate() -> bool:
	for line: ConveyorLine in _lines:
		var first: Building = line.segment.conveyors[0]
		if first.is_gate() and line.belts[0].exit_steps != ConveyorLine.get_exit_steps(first):
			return true
	return false


func _rebuild_lines() -> void:
	var old_lines: Dictionary[int, ConveyorLine] = {}
	for line: ConveyorLine in _lines:
		old_lines[line.segment.conveyors[0].id] = line
	_lines.clear()
	for batch: InstanceBatch in _belt_batches.values():
		batch.clear()
	var old_belts: Dictionary[int, ConveyorBelt] = _belts
	_belts = {}
	for segment: ConveyorSegment in _factory.segments:
		var line_belts: Array[ConveyorBelt] = []
		for conveyor: Building in segment.conveyors:
			var belt: ConveyorBelt = old_belts.get(conveyor.id)
			if belt == null:
				belt = ConveyorBelt.new()
			_belts[conveyor.id] = belt
			line_belts.append(belt)
		var line: ConveyorLine = ConveyorLine.new(segment, line_belts)
		var start: int = segment.conveyors[0].id
		if old_lines.has(start):
			line.inherit(old_lines[start])
		_lines.append(line)
		for i: int in line_belts.size():
			_add_belt(line_belts[i], segment.conveyors[i])
	_belts_changed = true


func _add_belt(belt: ConveyorBelt, conveyor: Building) -> void:
	var turn: int = belt.entry.x
	belt.batch = _belt_batches[turn]
	belt.slot = belt.batch.add(conveyor.cell, conveyor.get_exit_direction(), Vector4(belt.offset, float(belt.moving), turn, 0.0))


# --- Images ---

func _redraw(tick: int) -> void:
	var ticked: bool = tick != _last_tick
	_last_tick = tick
	for batch: InstanceBatch in _item_batches.values():
		batch.clear()
	var phase: float = _get_phase(tick, 0.0)
	for line: ConveyorLine in _lines:
		var before: PackedFloat32Array = line.segment.get_positions(0.0)
		var after: PackedFloat32Array = line.segment.get_positions(1.0)
		line.track_paths(before, after, ticked)
		_draw_items(line, before, after)
		_update_belts(line, line.find_first_stopped(before, after, _factory.catalog.item_spacing), phase)
	for batch: InstanceBatch in _item_batches.values():
		batch.commit()


func _commit_belts() -> void:
	if not _belts_changed:
		return
	_belts_changed = false
	for batch: InstanceBatch in _belt_batches.values():
		batch.commit()


func _draw_items(line: ConveyorLine, before: PackedFloat32Array, after: PackedFloat32Array) -> void:
	var conveyors: Array[Building] = line.segment.conveyors
	var items: Array[StringName] = line.segment.items
	var cell: int = -1
	var belt: ConveyorBelt
	# Rang de l'item dans sa cellule, en partant de la sortie.
	var rank: int = 0
	for i: int in items.size():
		var item_cell: int = line.get_cell(after[i])
		if item_cell == cell:
			rank += 1
		else:
			cell = item_cell
			belt = line.belts[cell]
			rank = 0
		var path: Vector2i = belt.paths[rank] if belt.tracked else belt.entry
		var moved: float = (after[i] - before[i]) / ConveyorSegment.CELL_UNITS
		_get_item_batch(items[i]).add(conveyors[cell].cell, conveyors[cell].get_exit_direction(),
				Vector4(after[i] / ConveyorSegment.CELL_UNITS - cell, moved, path.x, path.y))


# Seuls les tapis qui démarrent ou s'arrêtent sont réécrits.
func _update_belts(line: ConveyorLine, first_stopped: int, phase: float) -> void:
	if line.first_stopped == first_stopped:
		return
	line.first_stopped = first_stopped
	for i: int in line.belts.size():
		var belt: ConveyorBelt = line.belts[i]
		var moving: bool = i < first_stopped
		if belt.moving == moving:
			continue
		belt.moving = moving
		# Le motif s'arrête et repart exactement où il est, sans saut.
		belt.offset = fposmod(belt.offset - phase if moving else belt.offset + phase, 1.0)
		belt.batch.set_custom(belt.slot, belt.offset, float(moving))
		_belts_changed = true


# Avancée commune des tapis, en cellules. Ramenée entre 0 et 1 : le motif se répète à chaque cellule.
func _get_phase(tick: int, interpolation: float) -> float:
	var speed: float = float(_factory.catalog.conveyor_units_per_tick) / ConveyorSegment.CELL_UNITS
	return fposmod((tick - 1 + interpolation) * speed, 1.0)


# --- Modèles gris ---

func _get_item_batch(item: StringName) -> InstanceBatch:
	if not _item_batches.has(item):
		_item_batches[item] = _add_batch(_make_item_mesh(item))
	return _item_batches[item]


func _make_item_mesh(item: StringName) -> Mesh:
	match item:
		&"metal":
			var lump: SphereMesh = SphereMesh.new()
			lump.radius = 0.13
			lump.height = 0.2
			lump.radial_segments = 6
			lump.rings = 2
			return _finish_item(lump, 0.1, METAL_COLOR)
		&"plate":
			return _finish_item(_make_box(Vector3(0.28, 0.05, 0.22)), 0.025, PLATE_COLOR)
	return _finish_item(_make_box(Vector3(0.2, 0.2, 0.2)), 0.1, UNKNOWN_COLOR)


func _make_box(size: Vector3) -> BoxMesh:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	return box


# Pose le modèle sur le tapis : son origine reste au sol, sur le tracé.
func _finish_item(source: PrimitiveMesh, half_height: float, color: Color) -> ArrayMesh:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = ITEM_SHADER
	material.set_shader_parameter("item_color", color)
	_item_materials.append(material)
	var builder: SurfaceTool = SurfaceTool.new()
	builder.append_from(source, 0, Transform3D(Basis.IDENTITY, Vector3.UP * (ConveyorMesh.HEIGHT + half_height)))
	builder.set_material(material)
	return builder.commit()


func _add_batch(mesh: Mesh) -> InstanceBatch:
	var batch: InstanceBatch = InstanceBatch.new(mesh, _area)
	add_child(batch)
	return batch
