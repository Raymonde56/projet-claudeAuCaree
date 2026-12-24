class_name CargoPile
extends Node3D
## Items posés en rangées, sur un camion ou sur un quai. Un item qui arrive ou repart vole en arc entre les deux.

const HOP_SECONDS: float = 0.4
const HOP_HEIGHT: float = 0.28
const TURN_STEP: float = 0.9

## Un item du tas et son vol en cours.
class Piece extends RefCounted:
	var node: MeshInstance3D
	var item: StringName
	var place: Vector3
	var from: Vector3
	var age: float = HOP_SECONDS


## Coin de la première rangée et écart entre deux items, en mètres.
var _corner: Vector3
var _gap: Vector3
var _columns: Vector2i
var _item_size: float
var _material: Material
var _pieces: Array[Piece] = []
var _leaving: Array[Piece] = []


func _init(corner: Vector3, gap: Vector3, columns: Vector2i, item_size: float, material: Material) -> void:
	_corner = corner
	_gap = gap
	_columns = columns
	_item_size = item_size
	_material = material


## `items` : ce que le tas doit montrer. `hop` : d'où viennent et où vont les items, dans le repère du tas.
func show_items(items: Array[StringName], hop: Vector3, is_hopping: bool) -> void:
	while _pieces.size() > items.size():
		var gone: Piece = _pieces.pop_back()
		if is_hopping:
			gone.from = gone.node.position
			gone.place = hop
			gone.age = 0.0
			_leaving.append(gone)
		else:
			gone.node.queue_free()
	for i: int in items.size():
		if i < _pieces.size() and _pieces[i].item == items[i]:
			continue
		if i < _pieces.size():
			_pieces[i].item = items[i]
			_pieces[i].node.mesh = ModelLibrary.get_mesh(items[i])
			continue
		var piece: Piece = _make_piece(items[i], i)
		if is_hopping:
			piece.from = hop
			piece.age = 0.0
			piece.node.position = hop
		_pieces.append(piece)


## `delta` : secondes de jeu.
func advance(delta: float) -> void:
	for piece: Piece in _pieces:
		_fly(piece, delta)
	for i: int in range(_leaving.size() - 1, -1, -1):
		_fly(_leaving[i], delta)
		if _leaving[i].age >= HOP_SECONDS:
			_leaving[i].node.queue_free()
			_leaving.remove_at(i)


func _fly(piece: Piece, delta: float) -> void:
	if piece.age >= HOP_SECONDS:
		return
	piece.age = minf(piece.age + delta, HOP_SECONDS)
	var share: float = smoothstep(0.0, 1.0, piece.age / HOP_SECONDS)
	piece.node.position = piece.from.lerp(piece.place, share) + Vector3.UP * HOP_HEIGHT * sin(share * PI)


func _make_piece(item: StringName, index: int) -> Piece:
	var piece: Piece = Piece.new()
	piece.item = item
	var layer: int = index / (_columns.x * _columns.y)
	var rank: int = index % (_columns.x * _columns.y)
	piece.place = _corner + Vector3(rank / _columns.y * _gap.x, layer * _gap.y, rank % _columns.y * _gap.z)
	piece.node = MeshInstance3D.new()
	piece.node.mesh = ModelLibrary.get_mesh(item)
	piece.node.material_override = _material
	piece.node.scale = Vector3.ONE * _item_size
	# Petit désordre tiré du rang, toujours le même.
	piece.node.rotation.y = sin(index * TURN_STEP * 7.0) * TURN_STEP / 3.0
	piece.node.position = piece.place
	add_child(piece.node)
	return piece
