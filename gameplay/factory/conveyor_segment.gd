class_name ConveyorSegment
extends RefCounted
## Suite de convoyeurs sans embranchement, simulée en un seul lot.
##
## On ne stocke pas la position des items mais l'écart qui sépare chacun de celui qui le précède.
## Quand la file avance, seuls les écarts de tête changent : un tick coûte presque toujours
## une seule opération, quel que soit le nombre d'items.

## Longueur d'une cellule en unités de convoyeur.
const CELL_UNITS: int = 100

var id: int
var conveyors: Array[Building] = []
var length: int = 0
## Items du premier (près de la sortie) au dernier.
var items: Array[StringName] = []
## Nombre d'items sortis depuis la création, pour mesurer le débit.
var total_out: int = 0

var _speed: int
var _spacing: int
# Écart de chaque item avec le précédent, en plus de l'espacement ; pour le premier, avec la sortie.
var _gaps: PackedInt32Array = []
# Position du dernier item depuis l'entrée. Peut être négative juste après une fusion de convoyeurs.
var _tail: int = 0
# Déplacements du dernier tick, pour l'interpolation. Les items suivants ont avancé de _speed.
var _moves: PackedInt32Array = []
var _tail_is_new: bool = false
var _tail_entry_move: int = 0


func _init(segment_id: int, speed: int, spacing: int) -> void:
	id = segment_id
	_speed = speed
	_spacing = spacing


func advance() -> void:
	_moves.clear()
	_tail_is_new = false
	var ahead: int = 0
	for i: int in items.size():
		var free: int = _gaps[i] + ahead
		# Négatif si deux items sont trop serrés après un raccord : le second attend, il ne recule pas.
		var move: int = clampi(free, 0, _speed)
		_gaps[i] = free - move
		ahead = move
		if move == _speed:
			break
		_moves.append(move)
	_tail += ahead if not items.is_empty() else 0


func has_item_at_exit() -> bool:
	return not items.is_empty() and _gaps[0] == 0


## Retire l'item de tête. Renvoie son dernier déplacement, à transmettre au segment suivant.
func pop_front() -> int:
	var move: int = get_last_move(0)
	var freed: int = _gaps[0] + _spacing
	items.remove_at(0)
	_gaps.remove_at(0)
	if not _moves.is_empty():
		_moves.remove_at(0)
	if not items.is_empty():
		_gaps[0] += freed
	total_out += 1
	return move


func has_room() -> bool:
	return items.is_empty() or _tail >= _spacing


func push_back(item: StringName, entry_move: int = 0) -> void:
	_append_at(item, 0)
	_tail_is_new = true
	_tail_entry_move = entry_move


## Remet un item à sa place après un changement de tracé, sans jamais en perdre.
## `last_move` est son déplacement au dernier tick, pour que le rendu ne saute pas.
func restore_item(item: StringName, position: int, last_move: int) -> void:
	_append_at(item, position if items.is_empty() else mini(position, _tail))
	_moves.append(last_move)


## Positions des items depuis l'entrée. `interpolation` va de 0 (tick précédent) à 1 (tick actuel).
func get_positions(interpolation: float = 1.0) -> PackedFloat32Array:
	var positions: PackedFloat32Array = []
	var position: int = length + _spacing
	for i: int in items.size():
		position -= _spacing + _gaps[i]
		positions.append(position - get_last_move(i) * (1.0 - interpolation))
	return positions


## Point du tracé, en cellules (le centre de la cellule (2, 3) est le point (2, 3)).
func get_path_point(position: float) -> Vector2:
	var index: int = clampi(floori(position / CELL_UNITS), 0, conveyors.size() - 1)
	var conveyor: Building = conveyors[index]
	var from_center: float = position / CELL_UNITS - index - 0.5
	var direction: Vector2i = conveyor.get_exit_direction()
	if from_center < 0.0:
		direction = _get_entry_direction(index)
	return Vector2(conveyor.cell) + Vector2(direction) * from_center


func _get_entry_direction(index: int) -> Vector2i:
	if index > 0:
		return conveyors[index - 1].get_direction()
	if conveyors[0].feeders.size() == 1:
		return conveyors[0].feeders[0].get_exit_direction()
	return conveyors[0].get_direction()


func _append_at(item: StringName, position: int) -> void:
	_gaps.append(length - position if items.is_empty() else _tail - _spacing - position)
	items.append(item)
	_tail = position


## Déplacement d'un item au dernier tick.
func get_last_move(index: int) -> int:
	if _tail_is_new and index == items.size() - 1:
		return _tail_entry_move
	return _moves[index] if index < _moves.size() else _speed
