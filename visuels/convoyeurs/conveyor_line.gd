class_name ConveyorLine
extends RefCounted
## Suivi visuel d'un segment de convoyeurs : tapis arrêtés et côté d'arrivée des items.
## Lit le segment, sans jamais le modifier.

const NOTHING_STOPPED: int = -1
## Nombre d'arrivées retenues : au plus ce que contient la première cellule.
const ENTRY_MEMORY: int = 8

var segment: ConveyorSegment
## Virage de chaque convoyeur, de l'entrée vers la sortie.
var turns: PackedInt32Array = []
## Premier convoyeur arrêté : lui et les suivants sont bloqués par la sortie. Vaut turns.size() si tout roule.
var first_stopped: int = NOTHING_STOPPED

# Pour les croisements : (virage, virage précédent) des derniers items arrivés, le plus récent à la fin.
var _entries: Array[Vector2i] = []
var _item_count: int
var _total_out: int


func _init(source: ConveyorSegment) -> void:
	segment = source
	_item_count = segment.items.size()
	_total_out = segment.total_out
	var previous: Building = _get_only_feeder()
	for conveyor: Building in segment.conveyors:
		turns.append(0 if previous == null else ConveyorPath.get_turn(previous.rotation_steps, conveyor.rotation_steps))
		previous = conveyor


## Reprend la mémoire des arrivées d'une ligne qui commençait au même convoyeur, après un changement de plan.
func inherit(old: ConveyorLine) -> void:
	_entries = old._entries
	# Segment conservé par la simulation : un item a pu y arriver pendant ce tick, il reste à compter.
	if old.segment == segment:
		_item_count = old._item_count
		_total_out = old._total_out


func is_junction() -> bool:
	return segment.conveyors[0].feeders.size() > 1


## Retient de quel côté sont arrivés les nouveaux items. À appeler après chaque tick.
func track_entries() -> void:
	var arrived: int = segment.items.size() - _item_count + segment.total_out - _total_out
	_item_count = segment.items.size()
	_total_out = segment.total_out
	if arrived <= 0 or not is_junction():
		return
	var first: Building = segment.conveyors[0]
	# Le receveur vient de passer son tour au fournisseur suivant : le dernier servi est juste avant.
	var feeder: Building = first.feeders[posmod(first.next_feeder - 1, first.feeders.size())]
	for i: int in arrived:
		_entries.append(_get_entry(feeder))
	if _entries.size() > ENTRY_MEMORY:
		_entries = _entries.slice(-ENTRY_MEMORY)


## (virage, virage précédent) d'un item de la première cellule. `from_tail` : 0 pour le dernier arrivé.
func get_entry(from_tail: int) -> Vector2i:
	if not is_junction():
		var feeder: Building = _get_only_feeder()
		return Vector2i.ZERO if feeder == null else _get_entry(feeder)
	return _entries[-1 - from_tail] if from_tail < _entries.size() else Vector2i.ZERO


## Premier convoyeur bloqué, d'après les positions des items avant et après le dernier tick.
func find_first_stopped(before: PackedFloat32Array, after: PackedFloat32Array, spacing: int) -> int:
	var expected: float = segment.length
	var last: float = -1.0
	for i: int in after.size():
		# Un écart plus grand que l'espacement : la file n'est plus serrée contre la sortie.
		if after[i] < expected or after[i] != before[i]:
			break
		last = after[i]
		expected = after[i] - spacing
	if last < 0.0:
		return turns.size()
	return mini(floori(last / ConveyorSegment.CELL_UNITS), turns.size() - 1)


func _get_only_feeder() -> Building:
	var feeders: Array[Building] = segment.conveyors[0].feeders
	return feeders[0] if feeders.size() == 1 else null


func _get_entry(feeder: Building) -> Vector2i:
	var turn: int = ConveyorPath.get_turn(feeder.rotation_steps, segment.conveyors[0].rotation_steps)
	var previous_turn: int = 0
	if feeder.is_conveyor() and feeder.feeders.size() == 1:
		previous_turn = ConveyorPath.get_turn(feeder.feeders[0].rotation_steps, feeder.rotation_steps)
	return Vector2i(turn, previous_turn)
