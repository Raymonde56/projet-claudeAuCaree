class_name TruckPath
extends RefCounted
## Trajet d'un camion d'un arrêt à l'autre : une ligne aux virages arrondis, et la vitesse permise en chaque point.

## Écart entre deux points du tracé, en cellules.
const SPACING: float = 0.1
const CURVE_STEPS: int = 12
## Le virage se mesure sur ce nombre de points, avant et après : un tracé fait de segments a des angles isolés.
const TURN_WINDOW: int = 5
## Un virage prend au plus cette part de chacune de ses deux branches.
const CORNER_SHARE: float = 0.5
## Vitesse la plus basse avant l'arrêt : sans elle, le camion n'arriverait jamais tout à fait.
const CREEP_SPEED: float = 0.25

var points: PackedVector2Array = []
## Le tracé dépasse les deux arrêts, pour que tout le camion repose sur la voie.
var start: float = 0.0
var end: float = 0.0

var _limits: PackedFloat32Array = []
var _braking: float


## `from` et `to` : les deux arrêts, sur la ligne `corners`.
func _init(corners: PackedVector2Array, from: Vector2, to: Vector2, settings: TransportSettings) -> void:
	_braking = settings.braking
	points = resample(round_corners(corners, settings.corner_radius))
	start = _find_distance(from, 0, points.size() / 2)
	end = _find_distance(to, points.size() / 2, points.size() - 1)
	_find_limits(settings)


func get_length() -> float:
	return (points.size() - 1) * SPACING


func get_point(distance: float) -> Vector2:
	var place: float = clampf(distance, 0.0, get_length()) / SPACING
	var index: int = mini(int(place), points.size() - 2)
	return points[index].lerp(points[index + 1], place - index)


## Vitesse à ne pas dépasser ici, freinage avant le prochain virage et avant l'arrêt compris.
func get_speed_limit(distance: float) -> float:
	var place: float = clampf(distance, 0.0, get_length()) / SPACING
	var index: int = mini(int(place), _limits.size() - 2)
	var stop_limit: float = sqrt(2.0 * _braking * maxf(end - distance, 0.0))
	return maxf(minf(lerpf(_limits[index], _limits[index + 1], place - index), stop_limit), CREEP_SPEED)


func _find_limits(settings: TransportSettings) -> void:
	_limits.resize(points.size())
	_limits.fill(settings.speed)
	for i: int in range(TURN_WINDOW, points.size() - TURN_WINDOW):
		var turn: float = absf((points[i] - points[i - TURN_WINDOW]).angle_to(points[i + TURN_WINDOW] - points[i]))
		if turn > 0.0:
			_limits[i] = minf(settings.speed, sqrt(settings.side_acceleration * SPACING * TURN_WINDOW / turn))
	for i: int in range(points.size() - 2, -1, -1):
		_limits[i] = minf(_limits[i], sqrt(_limits[i + 1] ** 2 + 2.0 * settings.braking * SPACING))


# Distance du tracé la plus proche de cet arrêt, au point près : le camion ne saute pas d'un trajet au suivant.
func _find_distance(place: Vector2, first: int, last: int) -> float:
	var best: float = 0.0
	var gap: float = INF
	for i: int in range(first, last):
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(place, points[i], points[i + 1])
		if near.distance_to(place) < gap:
			gap = near.distance_to(place)
			best = i * SPACING + near.distance_to(points[i])
	return best


## Remplace chaque angle par un arc doux, tangent aux deux branches.
static func round_corners(corners: PackedVector2Array, radius: float) -> PackedVector2Array:
	var result: PackedVector2Array = [corners[0]]
	for i: int in range(1, corners.size() - 1):
		var back: Vector2 = corners[i - 1] - corners[i]
		var ahead: Vector2 = corners[i + 1] - corners[i]
		var turn: float = absf((-back).angle_to(ahead))
		if turn < 0.01:
			continue
		var reach: float = minf(radius * tan(turn / 2.0), minf(back.length(), ahead.length()) * CORNER_SHARE)
		var from: Vector2 = corners[i] + back.normalized() * reach
		var to: Vector2 = corners[i] + ahead.normalized() * reach
		for step: int in CURVE_STEPS + 1:
			var share: float = float(step) / CURVE_STEPS
			result.append(from.lerp(corners[i], share).lerp(corners[i].lerp(to, share), share))
	result.append(corners[-1])
	return result


static func resample(line: PackedVector2Array) -> PackedVector2Array:
	var result: PackedVector2Array = [line[0]]
	var left: float = SPACING
	for i: int in line.size() - 1:
		var length: float = line[i].distance_to(line[i + 1])
		var done: float = 0.0
		while length - done >= left:
			done += left
			left = SPACING
			result.append(line[i].lerp(line[i + 1], done / length))
		left -= length - done
	return result
