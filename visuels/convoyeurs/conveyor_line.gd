class_name ConveyorLine
extends RefCounted
## Suivi visuel d'un segment de convoyeurs : tapis arrêtés et trajet des items dans chaque cellule.
## Lit le segment, sans jamais le modifier.

const NOTHING_STOPPED: int = -1

var segment: ConveyorSegment
## Tapis, de l'entrée vers la sortie.
var belts: Array[ConveyorBelt] = []
## Premier convoyeur arrêté : lui et les suivants sont bloqués par la sortie. Vaut belts.size() si tout roule.
var first_stopped: int = NOTHING_STOPPED

# Cellules dont on retient le trajet de chaque item.
var _tracked: Array[int] = []
var _item_count: int
var _total_out: int


## `line_belts` : un tapis par convoyeur du segment, neuf ou repris du tracé précédent.
func _init(source: ConveyorSegment, line_belts: Array[ConveyorBelt]) -> void:
	segment = source
	belts = line_belts
	_item_count = segment.items.size()
	_total_out = segment.total_out
	var feeder: Building = _get_only_feeder()
	var entry: Vector2i = Vector2i.ZERO if feeder == null else _get_entry(feeder)
	for i: int in belts.size():
		var conveyor: Building = segment.conveyors[i]
		if i > 0:
			entry = Vector2i(_get_turn(segment.conveyors[i - 1], conveyor), entry.x)
		belts[i].set_layout(get_exit_steps(conveyor), entry, i == 0 and is_junction())
		if belts[i].tracked:
			_tracked.append(i)


## Sortie d'un convoyeur en quarts de tour. Celle d'une porte change quand elle dévie.
static func get_exit_steps(conveyor: Building) -> int:
	return Building.DIRECTIONS.find(conveyor.get_exit_direction())


## Reprend le compte des arrivées si la simulation a gardé le même segment : un item a pu y entrer
## pendant ce tick, il reste à compter.
func inherit(old: ConveyorLine) -> void:
	if old.segment == segment:
		_item_count = old._item_count
		_total_out = old._total_out


func is_junction() -> bool:
	return segment.conveyors[0].feeders.size() > 1


## Convoyeur qui porte un item, d'après sa position depuis l'entrée.
func get_cell(position: float) -> int:
	return clampi(floori(position / ConveyorSegment.CELL_UNITS), 0, belts.size() - 1)


## Retient le trajet des items là où il ne se déduit pas du tracé. `ticked` : faux si seul le plan a changé.
func track_paths(before: PackedFloat32Array, after: PackedFloat32Array, ticked: bool) -> void:
	var arrived: int = _count_arrivals() if ticked else 0
	for index: int in _tracked.duplicate():
		var inside: int = 0
		var entered: int = 0
		for i: int in after.size():
			if get_cell(after[i]) != index:
				continue
			inside += 1
			if ticked and before[i] < index * ConveyorSegment.CELL_UNITS:
				entered += 1
		if belts[index].is_pending():
			# Un item qui attendait au bout d'un tapis refusé, puis raccordé, n'a pas suivi l'ancien trajet.
			entered = maxi(entered, inside - belts[index].shown)
		if index == 0:
			entered = mini(maxi(entered, arrived), inside)
		var belt: ConveyorBelt = belts[index]
		var junction: bool = index == 0 and is_junction()
		belt.track(inside, entered, _get_last_arrival() if junction else belt.entry)
		if not junction:
			belt.release_if_settled()
			if not belt.tracked:
				_tracked.erase(index)


## Premier convoyeur bloqué, d'après les positions des items avant et après le dernier tick.
func find_first_stopped(before: PackedFloat32Array, after: PackedFloat32Array, spacing: int) -> int:
	var expected: float = segment.length
	var last: float = -1.0
	for i: int in after.size():
		# Un écart plus grand que l'espacement : la file n'est plus serrée contre la sortie.
		# L'item de tête peut attendre un peu avant le bout, derrière celui qui est arrêté dans le segment suivant.
		if (i > 0 and after[i] < expected) or after[i] != before[i]:
			break
		last = after[i]
		expected = after[i] - spacing
	return belts.size() if last < 0.0 else get_cell(last)


func _count_arrivals() -> int:
	var arrived: int = segment.items.size() - _item_count + segment.total_out - _total_out
	_item_count = segment.items.size()
	_total_out = segment.total_out
	return maxi(arrived, 0)


# Trajet du dernier item arrivé à un croisement. Le receveur a passé son tour au fournisseur
# suivant : le dernier servi est juste avant.
func _get_last_arrival() -> Vector2i:
	var first: Building = segment.conveyors[0]
	return _get_entry(first.feeders[posmod(first.next_feeder - 1, first.feeders.size())])


func _get_only_feeder() -> Building:
	var feeders: Array[Building] = segment.conveyors[0].feeders
	return feeders[0] if feeders.size() == 1 else null


func _get_entry(feeder: Building) -> Vector2i:
	var first: Building = segment.conveyors[0]
	var previous_turn: int = 0
	if feeder.is_conveyor() and feeder.feeders.size() == 1:
		previous_turn = ConveyorPath.get_turn(_get_steps_between(feeder.feeders[0], feeder), _get_steps_between(feeder, first))
	return Vector2i(_get_turn(feeder, first), previous_turn)


# Virage d'un item qui vient de `feeder`. La position des cellules suffit : une porte a pu changer
# de sortie depuis que l'item l'a quittée.
static func _get_turn(feeder: Building, conveyor: Building) -> int:
	return ConveyorPath.get_turn(_get_steps_between(feeder, conveyor), get_exit_steps(conveyor))


static func _get_steps_between(from: Building, to: Building) -> int:
	return Building.DIRECTIONS.find(to.cell - from.cell)
