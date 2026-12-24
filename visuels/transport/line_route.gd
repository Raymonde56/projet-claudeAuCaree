class_name LineRoute
extends RefCounted
## Trajet dessiné d'une ligne : une boucle sur la voie de droite, aux virages arrondis, qui fait le tour de la cour
## devant chaque quai. La simulation ne connaît que les cellules ; ce trajet dit où montrer un camion.
##
## `Truck.position` va de 0 à deux fois la longueur de la ligne. Chaque moitié s'étale sur son bout de boucle, plus long :
## le camion passe devant ses quais au même moment que dans la simulation.

## Écart entre le milieu de la route et celui d'un camion, en mètres.
const LANE: float = 0.25
## Écart entre deux points du tracé.
const SPACING: float = 0.1
const CURVE_STEPS: int = 12
const CORNER_RADIUS: float = 0.95
## Un virage prend au plus cette part de chacune de ses deux branches.
const CORNER_SHARE: float = 0.5

# Dans une cour, distances depuis le milieu du quai. Une cour fait au moins YARD_DEPTH cellules de large.
const YARD_DEPTH: int = 3
const DOCK_LANE: float = 0.98
const FAR_LANE: float = 2.95
## Ligne droite gardée devant et derrière un camion à quai, virage compris.
const DOCK_STRAIGHT: float = 1.45
## Largeur d'un demi-tour dans une cour, et place gardée avec le bord.
const TURN_WIDTH: float = 1.6
const YARD_MARGIN: float = 0.45
## La cour se prolonge hors de la carte, là où rien ne se construit.
const YARD_OVERHANG: int = 2
## Sans cour : demi-tour sur place, juste après le quai.
const TIGHT_TURN: float = 0.45

var points: PackedVector2Array = []

## Longueur de la ligne dans la simulation, et rang du point où se trouve le quai d'arrivée.
var _line_length: float
var _middle: float


## Cour devant un quai. `out` : du quai vers la cour ; `along` : sens dans lequel les camions passent devant.
class Yard extends RefCounted:
	var dock: Vector2
	var out: Vector2
	var along: Vector2
	## Entrée de la cour et ses deux bouts, mesurés le long de `along` depuis le quai.
	var mouth: float
	var first: float
	var last: float
	## Rang de la première cellule du trajet hors de la cour.
	var exit_index: int

	func at(away: float, beside: float) -> Vector2:
		return dock + out * away + along * beside


func _init(line: TransportLine, zone: Zone) -> void:
	_line_length = line.get_length()
	var road: Array[Vector2i] = line.road
	var back: Array[Vector2i] = road.duplicate()
	back.reverse()
	var from_yard: Yard = _find_yard(line.from, road, zone)
	var to_yard: Yard = _find_yard(line.to, back, zone)
	var first: int = from_yard.exit_index if from_yard != null else 0
	var last: int = road.size() - 1 - (to_yard.exit_index if to_yard != null else 0)
	if last <= first:
		from_yard = null
		to_yard = null
		first = 0
		last = road.size() - 1
	var way: Array[Vector2i] = road.slice(first, last + 1)
	var way_back: Array[Vector2i] = way.duplicate()
	way_back.reverse()
	var there: PackedVector2Array = _join(_leave(from_yard, way), _get_lane(way), _arrive(to_yard, way_back))
	var again: PackedVector2Array = _join(_leave(to_yard, way_back), _get_lane(way_back), _arrive(from_yard, way))
	points = _resample(round_corners(there))
	_middle = points.size() - 1
	var rest: PackedVector2Array = _resample(round_corners(again))
	points.append_array(rest.slice(1))


## Point du trajet pour une position de camion, décalé de `offset` mètres vers l'avant.
func get_point(position: float, offset: float = 0.0) -> Vector2:
	var place: float = fposmod(_to_index(position) + offset / SPACING, points.size() - 1.0)
	var index: int = mini(int(place), points.size() - 2)
	return points[index].lerp(points[index + 1], place - index)


## Distance parcourue sur le trajet dessiné, en mètres, pour faire tourner les roues.
func get_distance(position: float) -> float:
	return _to_index(position) * SPACING


func _to_index(position: float) -> float:
	var place: float = fposmod(position, 2.0 * _line_length)
	if place < _line_length:
		return place / _line_length * _middle
	return _middle + (place / _line_length - 1.0) * (points.size() - 1.0 - _middle)


# --- Construction ---

# La cour d'un quai, ou null : il faut assez de largeur, et que la route en sorte en face du quai.
static func _find_yard(dock: Building, road: Array[Vector2i], zone: Zone) -> Yard:
	var out: Vector2i = dock.get_direction()
	var along: Vector2i = Vector2i(-out.y, out.x)
	var first: int = 0
	var last: int = 0
	if not _is_open(dock.cell, out, along, 0, zone):
		return null
	while _is_open(dock.cell, out, along, first - 1, zone):
		first -= 1
	while _is_open(dock.cell, out, along, last + 1, zone):
		last += 1
	var yard: Yard = Yard.new()
	yard.dock = dock.cell
	yard.out = out
	yard.along = along
	yard.first = first - 0.5
	yard.last = last + 0.5
	if not zone.contains(dock.cell + along * (first - 1)):
		yard.first -= YARD_OVERHANG
	if not zone.contains(dock.cell + along * (last + 1)):
		yard.last += YARD_OVERHANG
	for index: int in road.size():
		var offset: Vector2i = road[index] - dock.cell
		var away: int = offset.x * out.x + offset.y * out.y
		var beside: int = offset.x * along.x + offset.y * along.y
		if away > YARD_DEPTH:
			yard.mouth = beside
			yard.exit_index = index
			return yard if index + 1 < road.size() and road[index + 1] == road[index] + out else null
		if beside < first or beside > last:
			return null
	return null


static func _is_open(cell: Vector2i, out: Vector2i, along: Vector2i, beside: int, zone: Zone) -> bool:
	for away: int in range(1, YARD_DEPTH + 1):
		if not zone.roads.has(cell + out * away + along * beside):
			return false
	return true


# Du bout de la voie jusqu'au quai. Un camion longe toujours le quai dans le même sens : s'il arrive trop près, il fait le tour.
static func _arrive(yard: Yard, way: Array[Vector2i]) -> PackedVector2Array:
	if yard == null:
		return [Vector2(way[0]) + _get_right(way[1] - way[0]) * -LANE]
	var entry: float = yard.mouth - LANE
	if entry <= -DOCK_STRAIGHT:
		return [yard.at(DOCK_LANE, entry), yard.at(DOCK_LANE, 0.0)]
	var turn: float = maxf(minf(-DOCK_STRAIGHT, entry - TURN_WIDTH), yard.first + YARD_MARGIN)
	return [yard.at(FAR_LANE, entry), yard.at(FAR_LANE, turn), yard.at(DOCK_LANE, turn), yard.at(DOCK_LANE, 0.0)]


static func _leave(yard: Yard, way: Array[Vector2i]) -> PackedVector2Array:
	if yard == null:
		var start: Vector2 = way[0]
		var out: Vector2 = way[1] - way[0]
		var right: Vector2 = _get_right(out) * LANE
		return [start - right, start - right - out * TIGHT_TURN, start + right - out * TIGHT_TURN]
	var exit: float = yard.mouth + LANE
	if exit >= DOCK_STRAIGHT:
		return [yard.at(DOCK_LANE, 0.0), yard.at(DOCK_LANE, exit)]
	var turn: float = minf(maxf(DOCK_STRAIGHT, exit + TURN_WIDTH), yard.last - YARD_MARGIN)
	return [yard.at(DOCK_LANE, 0.0), yard.at(DOCK_LANE, turn), yard.at(FAR_LANE, turn), yard.at(FAR_LANE, exit)]


# Voie de droite le long des cellules, angles seulement.
static func _get_lane(way: Array[Vector2i]) -> PackedVector2Array:
	var lane: PackedVector2Array = []
	for i: int in range(1, way.size() - 1):
		var before: Vector2i = way[i] - way[i - 1]
		var after: Vector2i = way[i + 1] - way[i]
		if before != after:
			lane.append(Vector2(way[i]) + (_get_right(before) + _get_right(after)) * LANE)
	return lane


static func _get_right(way: Vector2i) -> Vector2:
	return Vector2(-way.y, way.x)


static func _join(leaving: PackedVector2Array, lane: PackedVector2Array, arriving: PackedVector2Array) -> PackedVector2Array:
	return leaving + lane + arriving


## Remplace chaque angle par un arc doux, tangent aux deux branches.
static func round_corners(corners: PackedVector2Array) -> PackedVector2Array:
	var result: PackedVector2Array = [corners[0]]
	for i: int in range(1, corners.size() - 1):
		var back: Vector2 = corners[i - 1] - corners[i]
		var ahead: Vector2 = corners[i + 1] - corners[i]
		# Le premier et le dernier segment ne servent qu'à un seul virage.
		var back_share: float = 1.0 if i == 1 else CORNER_SHARE
		var ahead_share: float = 1.0 if i == corners.size() - 2 else CORNER_SHARE
		var reach: float = minf(CORNER_RADIUS, minf(back.length() * back_share, ahead.length() * ahead_share))
		var from: Vector2 = corners[i] + back.normalized() * reach
		var to: Vector2 = corners[i] + ahead.normalized() * reach
		for step: int in CURVE_STEPS + 1:
			var share: float = float(step) / CURVE_STEPS
			result.append(from.lerp(corners[i], share).lerp(corners[i].lerp(to, share), share))
	result.append(corners[-1])
	return result


# Points à écart constant ; le dernier est toujours gardé, l'écart s'ajuste un peu.
static func _resample(line: PackedVector2Array) -> PackedVector2Array:
	var length: float = 0.0
	for i: int in line.size() - 1:
		length += line[i].distance_to(line[i + 1])
	var count: int = maxi(roundi(length / SPACING), 1)
	var step: float = length / count
	var result: PackedVector2Array = [line[0]]
	var done: float = 0.0
	for i: int in line.size() - 1:
		var part: float = line[i].distance_to(line[i + 1])
		while result.size() < count and result.size() * step <= done + part:
			result.append(line[i].lerp(line[i + 1], (result.size() * step - done) / part))
		done += part
	result.append(line[-1])
	return result
