class_name Demolisher
extends Node3D
## Outil « Démonter » : le clic reste tenu, un anneau se remplit autour du curseur, puis le bâtiment s'en va.
## En glissant sur les bâtiments suivants, il faut tenir un peu moins longtemps.

const SECONDS: float = 0.45
const NEXT_SECONDS: float = 0.2
const TARGET_SIZE: Vector3 = Vector3(1.04, 0.6, 1.04)
const TARGET_COLOR: Color = Color(0.816, 0.286, 0.184, 0.45)

var _factory: FactorySystem
var _ring: HoldRing = HoldRing.new()
var _target: MeshInstance3D = MeshInstance3D.new()
var _is_holding: bool = false
var _cell: Vector2i
var _total: float = SECONDS
var _left: float = SECONDS


func setup(factory: FactorySystem, layer: CanvasLayer) -> void:
	_factory = factory
	layer.add_child(_ring)
	var box: BoxMesh = BoxMesh.new()
	box.size = TARGET_SIZE
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = TARGET_COLOR
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_target.mesh = box
	_target.material_override = material
	_target.hide()
	add_child(_target)


func can_demolish(cell: Vector2i) -> bool:
	var building: Building = _factory.get_building_at(cell)
	return building != null and building.type.buildable


func press(cell: Vector2i) -> void:
	_is_holding = true
	_cell = cell
	_total = SECONDS
	_left = _total


func release() -> void:
	_is_holding = false


## À appeler à chaque image. `is_active` : l'outil est en main et rien ne le recouvre.
func refresh(cell: Vector2i, delta: float, is_active: bool) -> void:
	_ring.position = get_viewport().get_mouse_position()
	_ring.show_progress(advance(cell, delta, is_active))


## Renvoie la part de l'attente déjà faite, de 0 à 1.
func advance(cell: Vector2i, delta: float, is_active: bool) -> float:
	if not is_active:
		_is_holding = false
	var is_aimed: bool = is_active and can_demolish(cell)
	_target.visible = is_aimed
	_target.position = Vector3(cell.x, TARGET_SIZE.y / 2.0, cell.y)
	if cell != _cell:
		_cell = cell
		_left = _total
	if not _is_holding or not is_aimed:
		return 0.0
	_left -= delta
	if _left <= 0.0:
		_factory.remove(_factory.get_building_at(cell).id)
		_total = NEXT_SECONDS
		_left = _total
	return 1.0 - _left / _total
