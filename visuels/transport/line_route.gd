class_name LineRoute
extends RefCounted
## Trajet dessiné d'une ligne : une boucle sur la voie de droite, aux virages arrondis. Dans la cour, un camion dépasse
## son quai ou se met en travers, s'arrête, puis recule jusqu'à ce que sa benne touche le quai. Il repart en avant.
## La simulation ne connaît que les cellules ; ce trajet dit où montrer un camion, et quand.
##
## Une place sur le trajet est une heure, en secondes de jeu depuis le départ du premier quai. La marche arrière déborde
## sur le temps passé à quai dans la simulation : voir `get_place()`.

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
## Milieu d'un camion à quai : l'arrière touche les butoirs.
const PARKED: float = 1.06
## Voie proche des camions garés, et voie du fond.
const NEAR_LANE: float = 1.92
const FAR_LANE: float = 2.95
## Sortie au plus près des quais, sous la file qui attend sur la voie du fond.
const LEAVE_LANE: float = 2.2
const YARD_EDGE: float = 3.5
## La cour se prolonge hors de la carte, là où rien ne se construit.
const YARD_OVERHANG: int = 2
## Ligne droite gardée de part et d'autre d'un arrêt : les deux essieux y tiennent.
const STRAIGHT: float = 0.36
## Demi-longueur et demi-largeur d'un camion.
const TRUCK_HALF: Vector2 = Vector2(0.54, 0.22)
## Le camion qui vient de l'autre côté passe devant son quai et s'arrête plus loin, puis recule en virage.
const PASS_CORNER: float = 0.9
## Celui qui longe les quais se met en travers : angle avec les quais, du plus doux au plus serré selon la place.
const SWING_ANGLES: Array[float] = [62.0, 75.0]
## Là où sa marche arrière rejoint l'axe du quai, et longueur de virage prise de chaque côté.
const SWING_POINT: float = 2.1
const SWING_CORNERS: Array[float] = [0.45, 0.35]
## Un quai à moins de cette distance de l'entrée se prend toujours en passant devant.
const MOUTH_REACH: float = 1.5
## La sortie en biais d'un quai proche de l'entrée commence ici.
const MOUTH_EXIT: float = 1.0
const SLANT_FROM: float = 1.62
## Sans cour : demi-tour sur place, juste après le quai.
const TIGHT_TURN: float = 0.45

# Horaire. Le camion suivant attend `gap` cellules derrière celui qui est à quai : c'est là que la manœuvre commence.
## Part du temps d'arrêt minimal prise par la fin de la marche arrière.
const BACKING_SHARE: float = 0.5
## Où attend le suivant : sur la voie du fond avant le quai, sur la route si l'entrée est trop près, ou le long des quais.
const PASS_WAIT: float = 0.85
const ROAD_WAIT: float = 3.95
const SWING_WAIT: float = 1.75
## Durée du ralentissement qui précède la manœuvre, en secondes de jeu.
const SLOWING: float = 0.5
## Vitesses au début de la manœuvre et en touchant le quai, en mètres par seconde de jeu.
const PASS_ENTRY: float = 1.6
const SWING_ENTRY: float = 1.7
const TOUCH_SPEED: float = 0.7
## Celui qui longe les quais coupe la sortie : il laisse d'abord passer le camion qui s'en va. Durée, chemin fait pendant ce
## temps en mètres, et vitesse ensuite.
const YIELD_SECONDS: float = 0.65
const YIELD_REACH: float = 1.05
const YIELD_SPEED: float = 1.6
## Départ du quai : durée, chemin en mètres et vitesse de départ, selon que la sortie coupe la file ou non.
const LEAVE_SECONDS: float = 0.8
const LEAVE_REACHES: Vector2 = Vector2(2.2, 1.35)
const LEAVE_SPEEDS: Vector2 = Vector2(3.2, 1.2)

## Milieu du camion, à écart presque constant.
var points: PackedVector2Array = []
## Durée d'un tour, en secondes de jeu.
var lap: float = 0.0

## Bouts parcourus dans un seul sens.
var _runs: Array[Run] = []
## Horaire : heure, rang dans `points` et vitesse à cette heure, en rangs par seconde.
var _times: PackedVector3Array = []
var _is_loop: bool
var _speed: float
var _half: float
## Temps de marche arrière pris sur l'arrêt, au quai de départ et au quai d'arrivée.
var _from_backing: float
var _to_backing: float


## Bout du trajet entre deux arrêts. `rolled` : chemin fait par les roues au début, en rangs.
class Run extends RefCounted:
	var first: int
	var last: int
	var is_reverse: bool
	var rolled: float


## Cour devant un quai. `out` : du quai vers la cour ; `along` : le long des quais, vers la droite d'un camion à quai.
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
	_speed = line.spec.speed
	_half = line.get_length() / _speed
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
	_from_backing = 0.0 if from_yard == null else line.spec.dock_seconds * BACKING_SHARE
	_to_backing = 0.0 if to_yard == null else line.spec.dock_seconds * BACKING_SHARE
	var queue: float = line.spec.gap / _speed
	_is_loop = from_yard == null
	_add_half(from_yard, way, to_yard, way_back, queue, _to_backing)
	_add_half(to_yard, way_back, from_yard, way, queue, _from_backing)


## Place d'un camion sur le trajet. `position` : celle de la simulation. `docked` : secondes passées à quai.
func get_place(state: StringName, position: float, docked: float) -> float:
	var driven: float = position / _speed
	match state:
		Truck.UNLOADING:
			return driven + minf(docked, _to_backing)
		Truck.RETURNING:
			return driven + _to_backing
		Truck.LOADING:
			return driven + minf(docked, _from_backing) - _from_backing
	return driven


## Temps pris par la fin de la marche arrière, à ce quai.
func get_backing(state: StringName) -> float:
	return _to_backing if state == Truck.UNLOADING else _from_backing


## Où montrer un camion : son milieu, l'avant vers x.
func get_pose(place: float) -> Transform2D:
	var index: float = _to_index(place)
	var front: Vector2 = _get_axle(index, TruckModel.FRONT_AXLE * TruckModel.SIZE)
	var back: Vector2 = _get_axle(index, TruckModel.REAR_AXLE * TruckModel.SIZE)
	var way: Vector2 = (front - back).normalized()
	return Transform2D(way.angle(), back - way * TruckModel.REAR_AXLE * TruckModel.SIZE)


## Direction des roues avant, lue `reach` mètres avant et après leur essieu.
func get_steering(place: float, reach: float) -> Vector2:
	var index: float = _to_index(place)
	var front: float = TruckModel.FRONT_AXLE * TruckModel.SIZE
	return _get_axle(index, front + reach) - _get_axle(index, front - reach)


## Chemin fait par les roues depuis le premier départ, en mètres : il diminue en marche arrière.
func get_rolled(place: float) -> float:
	var index: float = _to_index(place)
	var run: Run = _find_run(index)
	var turn: float = _runs[-1].rolled + (_runs[-1].last - _runs[-1].first) * (-1.0 if _runs[-1].is_reverse else 1.0)
	var rolled: float = run.rolled + (index - run.first) * (-1.0 if run.is_reverse else 1.0)
	return (floorf(place / lap) * turn + rolled) * SPACING


# Point à `offset` mètres vers l'avant du camion. Au-delà d'un arrêt, tout droit.
func _get_axle(index: float, offset: float) -> Vector2:
	var run: Run = _find_run(index)
	var target: float = index + offset / SPACING * (-1.0 if run.is_reverse else 1.0)
	var is_before: bool = target < run.first
	if not is_before and target <= run.last:
		return _get_point(target)
	if _is_loop and is_before and run.first == 0:
		return _get_point(target + points.size() - 1)
	if _is_loop and not is_before and run.last == points.size() - 1:
		return _get_point(target - points.size() + 1)
	if is_before:
		return points[run.first] + (points[run.first] - points[run.first + 1]) * (run.first - target)
	return points[run.last] + (points[run.last] - points[run.last - 1]) * (target - run.last)


func _get_point(index: float) -> Vector2:
	var before: int = clampi(int(index), 0, points.size() - 2)
	return points[before].lerp(points[before + 1], index - before)


func _find_run(index: float) -> Run:
	for run: Run in _runs:
		if index < run.last:
			return run
	return _runs[-1]


func _to_index(place: float) -> float:
	var time: float = fposmod(place, lap)
	for i: int in range(1, _times.size()):
		if time <= _times[i].x and _times[i].x > _times[i - 1].x:
			var span: float = _times[i].x - _times[i - 1].x
			return _ease_between(_times[i - 1], _times[i], (time - _times[i - 1].x) / span, span)
	return points.size() - 1.0


# Courbe de Hermite : elle passe par les deux rangs, avec les vitesses voulues.
static func _ease_between(from: Vector3, to: Vector3, share: float, span: float) -> float:
	var square: float = share * share
	var cube: float = square * share
	return (2.0 * cube - 3.0 * square + 1.0) * from.y + (cube - 2.0 * square + share) * span * from.z \
			+ (3.0 * square - 2.0 * cube) * to.y + (cube - square) * span * to.z


# --- Construction ---

# D'un quai à l'autre : la sortie, la route, l'approche en marche avant, puis la marche arrière.
func _add_half(leaving: Yard, way: Array[Vector2i], arriving: Yard, way_back: Array[Vector2i], queue: float, backing: float) -> void:
	var start: float = lap
	var ahead: PackedVector2Array = _leave(leaving, way) + _get_lane(way)
	if arriving == null:
		ahead.append(Vector2(way_back[0]) - Vector2(_get_right(way_back[1] - way_back[0])) * LANE)
		_add_run(round_corners(ahead, CORNER_RADIUS, Vector2(0.0 if leaving == null else STRAIGHT, 0.0)), false)
		var gone: Vector3 = _get_leaving_knot(leaving, start, _runs[-1].first)
		var steady: float = (_runs[-1].last - gone.y) / (start + _half - gone.x)
		if leaving != null:
			_times.append(Vector3(start, _runs[-1].first, (LEAVE_SPEEDS.x if _find_swing(leaving) >= 0 else LEAVE_SPEEDS.y) / SPACING))
		_times.append_array([Vector3(gone.x, gone.y, steady), Vector3(start + _half, _runs[-1].last, steady)])
		lap = start + _half
		return
	var swing: int = _find_swing(arriving)
	var is_swing: bool = swing >= 0
	var approach: PackedVector2Array = _swing_out(arriving, swing) if is_swing else _drive_past(arriving)
	var backwards: PackedVector2Array = _swing_back(arriving, swing) if is_swing else _back_in(arriving)
	_add_run(round_corners(ahead + approach, CORNER_RADIUS, Vector2(0.0 if leaving == null else STRAIGHT, STRAIGHT)), false)
	var first: int = _runs[-1].first
	var turn: int = _runs[-1].last
	_add_run(round_corners(backwards, SWING_CORNERS[swing] if is_swing else PASS_CORNER, Vector2.ONE * STRAIGHT), true)
	var end: int = _runs[-1].last
	# La manœuvre dure le temps que le suivant gagne sur la file, plus la part prise sur l'arrêt.
	var entry: int = _find_nearest(_get_wait(arriving, is_swing), first, turn)
	var entry_speed: float = (SWING_ENTRY if is_swing else PASS_ENTRY) / SPACING
	var is_crossing: bool = _find_swing(leaving) >= 0 if leaving != null else false
	var left: Vector3 = _get_leaving_knot(leaving, start, first)
	var cruise: float = start + _half - queue - SLOWING
	var pace: float = (entry - left.y - entry_speed * SLOWING / 2.0) / (cruise - left.x + SLOWING / 2.0)
	if leaving != null:
		_times.append(Vector3(start, first, (LEAVE_SPEEDS.x if is_crossing else LEAVE_SPEEDS.y) / SPACING))
	_times.append(Vector3(left.x, left.y, pace))
	_times.append(Vector3(cruise, left.y + pace * (cruise - left.x), pace))
	_times.append(Vector3(start + _half - queue, entry, entry_speed))
	var yielding: float = 0.0
	if is_swing:
		yielding = YIELD_SECONDS
		entry += roundi(YIELD_REACH / SPACING)
		_times.append(Vector3(start + _half - queue + yielding, entry, YIELD_SPEED / SPACING))
	var turn_time: float = (queue + backing - yielding) * sqrt(turn - entry) / (sqrt(turn - entry) + sqrt(end - turn)) + yielding
	_times.append(Vector3(start + _half - queue + turn_time, turn, 0.0))
	_times.append(Vector3(start + _half + backing, end, TOUCH_SPEED / SPACING))
	lap = start + _half + backing


# Le camion a quitté son quai et roule à sa vitesse de route.
func _get_leaving_knot(yard: Yard, start: float, first: int) -> Vector3:
	if yard == null:
		return Vector3(start, first, 0.0)
	return Vector3(start + LEAVE_SECONDS, first + (LEAVE_REACHES.x if _find_swing(yard) >= 0 else LEAVE_REACHES.y) / SPACING, 0.0)


func _find_nearest(place: Vector2, first: int, last: int) -> int:
	var nearest: int = last
	for index: int in range(last, first - 1, -1):
		if points[index].distance_squared_to(place) < points[nearest].distance_squared_to(place):
			nearest = index
	return nearest


func _add_run(line: PackedVector2Array, is_reverse: bool) -> void:
	var run: Run = Run.new()
	var added: PackedVector2Array = _resample(line)
	run.is_reverse = is_reverse
	run.first = maxi(points.size() - 1, 0)
	if not _runs.is_empty():
		var before: Run = _runs[-1]
		run.rolled = before.rolled + (before.last - before.first) * (-1.0 if before.is_reverse else 1.0)
	points.append_array(added if points.is_empty() else added.slice(1))
	run.last = points.size() - 1
	_runs.append(run)


# La cour d'un quai, ou null : il faut assez de largeur, de quoi manœuvrer, et que la route en sorte en face du quai.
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
			var is_straight: bool = index + 1 < road.size() and road[index + 1] == road[index] + out
			return yard if is_straight else null
		if beside < first or beside > last:
			return null
	return null


static func _is_open(cell: Vector2i, out: Vector2i, along: Vector2i, beside: int, zone: Zone) -> bool:
	for away: int in range(1, YARD_DEPTH + 1):
		if not zone.roads.has(cell + out * away + along * beside):
			return false
	return true


# Manœuvre en travers la plus douce qui tienne dans la cour, ou -1 pour passer devant le quai. Un camion qui arrive par la
# droite du quai passe devant, s'il a la place plus loin : la sortie ne croise alors jamais la file.
static func _find_swing(yard: Yard) -> int:
	if yard.mouth > -MOUTH_REACH and _get_pass_end(yard) - TRUCK_HALF.x >= yard.first:
		return -1
	var room: float = -yard.first if yard.mouth > -MOUTH_REACH else yard.last
	for index: int in SWING_ANGLES.size() - 1:
		var stop: Vector2 = _get_swing_stop(index)
		var way: Vector2 = Vector2.from_angle(deg_to_rad(SWING_ANGLES[index]))
		if stop.x + way.x * TRUCK_HALF.x + way.y * TRUCK_HALF.y <= room:
			return index
	return SWING_ANGLES.size() - 1


# Sens dans lequel un camion longe les quais avant de se mettre en travers.
static func _get_side(yard: Yard) -> float:
	return -1.0 if yard.mouth > -MOUTH_REACH else 1.0


static func _get_wait(yard: Yard, is_swing: bool) -> Vector2:
	if is_swing:
		return yard.at(NEAR_LANE, -SWING_WAIT * _get_side(yard))
	if yard.mouth - LANE - CORNER_RADIUS < PASS_WAIT:
		return yard.at(ROAD_WAIT, yard.mouth - LANE)
	return yard.at(FAR_LANE, PASS_WAIT)


# Où le camion en travers s'arrête : le long des quais, puis depuis le quai.
static func _get_swing_stop(index: int) -> Vector2:
	return Vector2(0.0, SWING_POINT) + Vector2.from_angle(deg_to_rad(SWING_ANGLES[index])) * (SWING_CORNERS[index] + STRAIGHT)


static func _swing_out(yard: Yard, index: int) -> PackedVector2Array:
	var stop: Vector2 = _get_swing_stop(index)
	var bend: float = (NEAR_LANE - SWING_POINT) / tan(deg_to_rad(SWING_ANGLES[index]))
	var side: float = _get_side(yard)
	return [yard.at(NEAR_LANE, yard.mouth - LANE), yard.at(NEAR_LANE, bend * side), yard.at(stop.y, stop.x * side)]


static func _swing_back(yard: Yard, index: int) -> PackedVector2Array:
	var stop: Vector2 = _get_swing_stop(index)
	return [yard.at(stop.y, stop.x * _get_side(yard)), yard.at(SWING_POINT, 0.0), yard.at(PARKED, 0.0)]


# Bout de la voie du fond, assez loin pour finir le virage d'entrée et reculer droit sur le quai.
static func _get_pass_end(yard: Yard) -> float:
	return minf(-PASS_CORNER, yard.mouth - LANE - CORNER_RADIUS) - STRAIGHT


static func _drive_past(yard: Yard) -> PackedVector2Array:
	return [yard.at(FAR_LANE, yard.mouth - LANE), yard.at(FAR_LANE, _get_pass_end(yard))]


static func _back_in(yard: Yard) -> PackedVector2Array:
	return [yard.at(FAR_LANE, _get_pass_end(yard)), yard.at(FAR_LANE, 0.0), yard.at(PARKED, 0.0)]


# La sortie évite l'approche : par le fond si les camions arrivent le long des quais, sinon au plus près des quais.
static func _leave(yard: Yard, way: Array[Vector2i]) -> PackedVector2Array:
	if yard == null:
		var start: Vector2 = way[0]
		var out: Vector2 = way[1] - way[0]
		var right: Vector2 = _get_right(out) * LANE
		return [start - right, start - right - out * TIGHT_TURN, start + right - out * TIGHT_TURN]
	var exit: float = yard.mouth + LANE
	if absf(exit) < MOUTH_EXIT:
		return [yard.at(PARKED, 0.0), yard.at(SLANT_FROM, 0.0), yard.at(YARD_EDGE, exit)]
	var lane: float = LEAVE_LANE if _find_swing(yard) < 0 else FAR_LANE
	return [yard.at(PARKED, 0.0), yard.at(lane, 0.0), yard.at(lane, exit)]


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


## Remplace chaque angle par un arc doux, tangent aux deux branches. `straight` : longueur droite gardée aux deux bouts.
static func round_corners(corners: PackedVector2Array, radius: float = CORNER_RADIUS, straight: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	var result: PackedVector2Array = [corners[0]]
	for i: int in range(1, corners.size() - 1):
		var back: Vector2 = corners[i - 1] - corners[i]
		var ahead: Vector2 = corners[i + 1] - corners[i]
		# Le premier et le dernier segment ne servent qu'à un seul virage.
		var back_room: float = back.length() - straight.x if i == 1 else back.length() * CORNER_SHARE
		var ahead_room: float = ahead.length() - straight.y if i == corners.size() - 2 else ahead.length() * CORNER_SHARE
		var reach: float = maxf(minf(radius, minf(back_room, ahead_room)), 0.0)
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
