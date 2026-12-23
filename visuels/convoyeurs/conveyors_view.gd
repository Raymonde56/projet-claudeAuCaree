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


class Belt:
	var batch: InstanceBatch
	var slot: int
	# Décalage du motif ; pour un tapis arrêté, phase à laquelle il s'est figé.
	var offset: float = 0.0
	var moving: bool = true


var _factory: FactorySystem
var _area: AABB
var _belt_material: ShaderMaterial = ShaderMaterial.new()
var _item_materials: Array[ShaderMaterial] = []
## Virage -> lot de convoyeurs.
var _belt_batches: Dictionary[int, InstanceBatch] = {}
## Ressource -> lot d'items.
var _item_batches: Dictionary[StringName, InstanceBatch] = {}
## Identifiant du convoyeur -> tapis.
var _belts: Dictionary[int, Belt] = {}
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
func refresh(tick: int, interpolation: float, paused: bool) -> void:
	var rebuilt: bool = _layout_changed
	if _layout_changed:
		_layout_changed = false
		_factory.update_layout()
		_rebuild_lines()
	# Un nouveau tracé efface les déplacements du tick en cours : relire les items avant le tick
	# suivant les ferait sursauter. En pause, il n'y a pas de tick suivant à attendre.
	if tick != _last_tick or (rebuilt and paused):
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

func _rebuild_lines() -> void:
	var old_lines: Dictionary[int, ConveyorLine] = {}
	for line: ConveyorLine in _lines:
		old_lines[line.segment.conveyors[0].id] = line
	_lines.clear()
	for batch: InstanceBatch in _belt_batches.values():
		batch.clear()
	var old_belts: Dictionary[int, Belt] = _belts
	_belts = {}
	for segment: ConveyorSegment in _factory.segments:
		var line: ConveyorLine = ConveyorLine.new(segment)
		var start: int = segment.conveyors[0].id
		if old_lines.has(start):
			line.inherit(old_lines[start])
		_lines.append(line)
		for i: int in segment.conveyors.size():
			var conveyor: Building = segment.conveyors[i]
			var belt: Belt = old_belts.get(conveyor.id, Belt.new())
			belt.batch = _belt_batches[line.turns[i]]
			belt.slot = belt.batch.add(conveyor.cell, conveyor.get_direction(),
					Vector4(belt.offset, float(belt.moving), line.turns[i], 0.0))
			_belts[conveyor.id] = belt
	_belts_changed = true


# --- Images ---

func _redraw(tick: int) -> void:
	var ticked: bool = tick != _last_tick
	_last_tick = tick
	for batch: InstanceBatch in _item_batches.values():
		batch.clear()
	var phase: float = _get_phase(tick, 0.0)
	for line: ConveyorLine in _lines:
		if ticked:
			line.track_entries()
		var before: PackedFloat32Array = line.segment.get_positions(0.0)
		var after: PackedFloat32Array = line.segment.get_positions(1.0)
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
	var last_cell: int = conveyors.size() - 1
	var last_item: int = items.size() - 1
	for i: int in items.size():
		var position_in_cells: float = after[i] / ConveyorSegment.CELL_UNITS
		var index: int = clampi(floori(position_in_cells), 0, last_cell)
		var turn: int = line.turns[index]
		var previous_turn: int = 0
		if index > 0:
			previous_turn = line.turns[index - 1]
		else:
			var entry: Vector2i = line.get_entry(last_item - i)
			turn = entry.x
			previous_turn = entry.y
		var moved: float = (after[i] - before[i]) / ConveyorSegment.CELL_UNITS
		_get_item_batch(items[i]).add(conveyors[index].cell, conveyors[index].get_direction(),
				Vector4(position_in_cells - index, moved, turn, previous_turn))


# Seuls les tapis qui démarrent ou s'arrêtent sont réécrits.
func _update_belts(line: ConveyorLine, first_stopped: int, phase: float) -> void:
	if line.first_stopped == first_stopped:
		return
	line.first_stopped = first_stopped
	for i: int in line.turns.size():
		var belt: Belt = _belts[line.segment.conveyors[i].id]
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
