class_name JunctionsView
extends Node3D
## Ce qui change sur un aiguillage : galets qui pivotent, ressources posées sur les plateaux, voyant d'un trieur coincé.
## Le bâti est dessiné par MachinesView, le tapis et les items par ConveyorsView.

const WHEELS_SHADER: Shader = preload("res://visuels/convoyeurs/junction_wheels.gdshader")
## Les galets se tournent un peu avant l'arrivée de l'item, en cellules.
const LEAD: float = 0.2
## Front de bascule quand tous les galets suivent déjà le dernier item.
const SETTLED: float = 2.0

var _factory: FactorySystem
var _wheels: InstanceBatch
var _object_material: ShaderMaterial
var _jam_material: ShaderMaterial = JamLight.make_material()
## Numéro du répartiteur -> virage de son dernier item et du précédent.
var _turns: Dictionary[int, Vector2] = {}
var _splitters: Array[Building] = []
var _sorters: Array[Building] = []
## Numéro du trieur -> nœud de ses plateaux, et son voyant.
var _signs: Dictionary[int, Node3D] = {}
var _lights: Dictionary[int, MeshInstance3D] = {}


func setup(factory: FactorySystem, area: AABB, control_map: ControlMap) -> void:
	_factory = factory
	_object_material = FactoryMaterials.make_object_material()
	var wheels_material: ShaderMaterial = FactoryMaterials.make(WHEELS_SHADER)
	if control_map != null:
		control_map.apply_to(_object_material)
		control_map.apply_to(wheels_material)
	_wheels = InstanceBatch.new(JunctionMesh.build_wheels(wheels_material), area)
	add_child(_wheels)
	Events.sort_rule_changed.connect(func(id: int, _side: int, _rule: StringName) -> void: _drop_signs(id))


## À appeler quand le plan a changé.
func rebuild() -> void:
	_splitters.clear()
	_sorters.clear()
	for id: int in _signs.keys():
		_drop_signs(id)
	for building: Building in _factory.buildings.values():
		if building.is_junction() and building.type.output_sides.size() > 1:
			_splitters.append(building)
		if building.is_sorter():
			_sorters.append(building)


## À appeler à chaque image.
func refresh(interpolation: float) -> void:
	_wheels.clear()
	for splitter: Building in _splitters:
		_wheels.add(splitter.cell, splitter.get_direction(), _get_swing(splitter, interpolation))
	_wheels.commit()
	for sorter: Building in _sorters:
		if not _signs.has(sorter.id):
			_add_signs(sorter)
		_show_jam(sorter)


## Virage d'un item dans un aiguillage : -1 à gauche, 0 tout droit, 1 à droite.
static func get_turn(sides: Vector2i) -> int:
	return ConveyorPath.get_turn(sides.x + 2, sides.y)


# Virage du dernier item entré, du précédent, et avancée jusqu'où les galets suivent déjà le dernier.
func _get_swing(splitter: Building, interpolation: float) -> Vector4:
	var count: int = splitter.item_sides.size()
	var turns: Vector2 = _turns.get(splitter.id, Vector2.ZERO)
	if count == 0:
		return Vector4(turns.x, turns.x, SETTLED, 0.0)
	var current: float = get_turn(splitter.item_sides[-1])
	# Le précédent n'est plus là : les galets gardent l'orientation qu'il leur a laissée.
	turns.y = get_turn(splitter.item_sides[-2]) if count > 1 else (turns.x if turns.x != current else turns.y)
	turns.x = current
	_turns[splitter.id] = turns
	var place: float = splitter.segment.get_positions(interpolation)[-1] / ConveyorSegment.CELL_UNITS
	return Vector4(turns.x, turns.y, place + LEAD, 0.0)


func _add_signs(sorter: Building) -> void:
	var root: Node3D = Node3D.new()
	root.position = Vector3(sorter.cell.x, 0.0, sorter.cell.y)
	root.rotation.y = -sorter.rotation_steps * PI / 2.0
	for side: int in sorter.sort_rules:
		var plate: MeshInstance3D = MeshInstance3D.new()
		plate.mesh = ModelLibrary.get_mesh(sorter.sort_rules[side])
		plate.material_override = _object_material
		plate.transform = SortSigns.get_transform(side, sorter.sort_rules[side])
		root.add_child(plate)
	var light: MeshInstance3D = MeshInstance3D.new()
	light.visible = false
	root.add_child(light)
	add_child(root)
	_signs[sorter.id] = root
	_lights[sorter.id] = light


func _drop_signs(id: int) -> void:
	if _signs.has(id):
		_signs[id].queue_free()
		_signs.erase(id)
		_lights.erase(id)


func _show_jam(sorter: Building) -> void:
	var light: MeshInstance3D = _lights[sorter.id]
	var is_jammed: bool = sorter.jammed_side != JunctionRules.NO_SIDE
	if is_jammed and not light.visible:
		var is_reader: bool = not sorter.jammed_side in sorter.type.sorted_sides
		light.mesh = JamLight.build(is_reader, _jam_material)
		light.transform = JamLight.get_transform(sorter.jammed_side, is_reader)
	light.visible = is_jammed
