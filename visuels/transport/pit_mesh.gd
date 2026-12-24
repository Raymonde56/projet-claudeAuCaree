class_name PitMesh
extends RefCounted
## Fabrique le terrain creusé autour d'une carrière : deux gradins de roche, puis une pente douce vers la campagne.
##
## Des bandes suivent le contour du site, l'une derrière l'autre. Elles ne montent qu'en dehors de la carte, où rien ne
## se pose, et s'effacent à l'approche d'une route.

## Profil depuis le bord du site : distance, hauteur. Une bande par écart.
const PROFILE: PackedVector2Array = [
	Vector2(0.35, 0.0), Vector2(0.5, 0.34), Vector2(0.62, 0.62), Vector2(0.85, 0.95),
	Vector2(1.6, 0.98), Vector2(2.3, 1.02),
	Vector2(2.45, 1.4), Vector2(2.6, 1.72), Vector2(2.9, 2.05),
	Vector2(4.8, 2.1), Vector2(7.2, 1.2), Vector2(10.5, 0.0),
]
## Bandes de roche, et parmi elles celles que traverse par endroits un lit sombre. Les autres sont en terre.
const ROCK_BANDS: PackedInt32Array = [0, 1, 2, 5, 6, 7]
const DARK_BANDS: PackedInt32Array = [1, 6]
## Écart entre deux points du contour, en mètres, et nombre de pas dans un coin.
const STEP: float = 0.7
const CORNER_STEPS: int = 7
## Le contour ondule de cette largeur, et chaque point de roche s'écarte encore un peu.
const WOBBLE: float = 0.7
const WOBBLE_FREQUENCY: float = 0.16
const ROUGHNESS: float = 0.13
const ROUGHNESS_FREQUENCY: float = 0.9
## Distances à la route, puis à la carte, entre lesquelles le terrain prend sa hauteur.
const ROAD_CLEARANCE: Vector2 = Vector2(0.9, 5.0)
const MAP_CLEARANCE: Vector2 = Vector2(0.05, 0.45)
## Un côté du site tourné vers la carte n'a pas de relief : celui des côtés voisins descend entre ces distances au coin.
const SIDE_FADE: Vector2 = Vector2(-3.0, 1.0)
## Là où le gradin s'abaisse sous cette part de sa hauteur, l'éboulis recouvre la roche.
const BURIED_SHARE: float = 0.42
## Part d'un lit sombre qui affleure : au-dessus de cette valeur du bruit.
const DARK_THRESHOLD: float = -0.06
## Le terrain plat se cache sous le sol au lieu de clignoter avec lui.
const SUNK: float = -0.05
const LOWEST: float = 0.02

var _area: Rect2
var _map: Rect2
var _roads: Dictionary[Vector2i, bool]
var _wobble: FastNoiseLite = FastNoiseLite.new()
var _rough: FastNoiseLite = FastNoiseLite.new()


func _init(site: Rect2i, map_size: Vector2i, road_cells: Dictionary[Vector2i, bool]) -> void:
	_area = Rect2(Vector2(site.position) - Vector2.ONE * 0.5, site.size)
	_map = Rect2(-Vector2.ONE * 0.5, map_size)
	_roads = road_cells
	_wobble.seed = site.position.x * 31 + site.position.y
	_wobble.frequency = WOBBLE_FREQUENCY
	_rough.seed = _wobble.seed + 1
	_rough.frequency = ROUGHNESS_FREQUENCY


## Hauteur du terrain, 0 sur la carte elle-même. Les creux et les bosses de détail ne sont pas comptés.
func get_height(point: Vector2) -> float:
	return _sample_profile(_get_distance(_area, point)) * _get_mask(point)


## Deux surfaces : la terre, puis la roche. Null si rien ne dépasse du sol.
func build(soil: Material, rock: Material) -> ArrayMesh:
	var bases: PackedVector2Array = []
	var ways: PackedVector2Array = []
	_trace_outline(bases, ways)
	var columns: Array[PackedVector3Array] = []
	for i: int in bases.size():
		columns.append(_make_column(bases[i], ways[i]))
	var soil_builder: SurfaceTool = ConveyorMesh.begin(soil, FactoryMaterials.Id.CONCRETE)
	var rock_builder: SurfaceTool = ConveyorMesh.begin(rock, FactoryMaterials.Id.CONCRETE)
	var is_empty: bool = true
	for i: int in columns.size():
		var left: PackedVector3Array = columns[i]
		var right: PackedVector3Array = columns[(i + 1) % columns.size()]
		for band: int in PROFILE.size() - 1:
			if maxf(maxf(left[band].y, right[band].y), maxf(left[band + 1].y, right[band + 1].y)) <= 0.0:
				continue
			is_empty = false
			var builder: SurfaceTool = rock_builder if ROCK_BANDS.has(band) and _is_bare(left, right, band) else soil_builder
			# Une moitié de bande par bout : un lit sombre finit en pointe.
			builder.set_uv(_get_layer(left[band], band))
			_add_face(builder, left[band], left[band + 1], right[band + 1])
			builder.set_uv(_get_layer(right[band], band))
			_add_face(builder, left[band], right[band + 1], right[band])
	return null if is_empty else rock_builder.commit(soil_builder.commit())


# Points du bord du site et direction vers l'extérieur, dans le sens des aiguilles d'une montre vu d'en haut.
func _trace_outline(bases: PackedVector2Array, ways: PackedVector2Array) -> void:
	var corners: PackedVector2Array = [
		_area.position, Vector2(_area.end.x, _area.position.y), _area.end, Vector2(_area.position.x, _area.end.y),
	]
	for i: int in corners.size():
		var from: Vector2 = corners[i]
		var to: Vector2 = corners[(i + 1) % corners.size()]
		var along: Vector2 = (to - from).normalized()
		var out: Vector2 = Vector2(along.y, -along.x)
		var count: int = maxi(ceili(from.distance_to(to) / STEP), 1)
		for k: int in count:
			bases.append(from.lerp(to, float(k) / count))
			ways.append(out)
		for k: int in CORNER_STEPS:
			bases.append(to)
			ways.append(out.rotated(PI / 2.0 * k / CORNER_STEPS))


func _make_column(base: Vector2, way: Vector2) -> PackedVector3Array:
	var shift: float = WOBBLE * (_wobble.get_noise_2dv(base + way * 2.0) + 0.35)
	var column: PackedVector3Array = []
	for i: int in PROFILE.size():
		var point: Vector2 = base + way * (PROFILE[i].x + shift)
		var bump: float = _rough.get_noise_3d(point.x, PROFILE[i].y * 2.0, point.y) * ROUGHNESS * 2.0
		if i > 0 and i < PROFILE.size() - 1:
			point += way * bump
		var height: float = PROFILE[i].y * _get_mask(point)
		column.append(Vector3(point.x, height + bump * minf(height, 1.0) if height > LOWEST else SUNK, point.y))
	return column


static func _is_bare(left: PackedVector3Array, right: PackedVector3Array, band: int) -> bool:
	return minf(left[band + 1].y, right[band + 1].y) > PROFILE[band + 1].y * BURIED_SHARE


func _get_layer(point: Vector3, band: int) -> Vector2:
	var is_dark: bool = DARK_BANDS.has(band) and _wobble.get_noise_3d(point.x * 2.0, band * 9.0, point.z * 2.0) > DARK_THRESHOLD
	return FactoryMaterials.get_uv(FactoryMaterials.Id.ORE if is_dark else FactoryMaterials.Id.CONCRETE)


static func _add_face(builder: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	builder.set_normal((c - a).cross(b - a).normalized())
	for point: Vector3 in [a, b, c]:
		builder.add_vertex(point)


static func _get_distance(area: Rect2, point: Vector2) -> float:
	return (area.position - point).max(point - area.end).max(Vector2.ZERO).length()


static func _sample_profile(distance: float) -> float:
	if distance <= PROFILE[0].x:
		return 0.0
	for i: int in PROFILE.size() - 1:
		if distance < PROFILE[i + 1].x:
			return remap(distance, PROFILE[i].x, PROFILE[i + 1].x, PROFILE[i].y, PROFILE[i + 1].y)
	return 0.0


# 0 sur la carte et au bord d'une route, 1 plus loin.
func _get_mask(point: Vector2) -> float:
	var out: float = _get_distance(_map, point)
	if out <= MAP_CLEARANCE.x:
		return 0.0
	var mask: float = 1.0
	for beyond: float in [
		_area.position.x - point.x if _area.position.x > _map.position.x else -INF,
		_area.position.y - point.y if _area.position.y > _map.position.y else -INF,
		point.x - _area.end.x if _area.end.x < _map.end.x else -INF,
		point.y - _area.end.y if _area.end.y < _map.end.y else -INF,
	]:
		mask *= 1.0 - smoothstep(SIDE_FADE.x, SIDE_FADE.y, maxf(beyond, SIDE_FADE.x))
	if mask == 0.0:
		return 0.0
	return mask * smoothstep(MAP_CLEARANCE.x, MAP_CLEARANCE.y, out) * smoothstep(ROAD_CLEARANCE.x, ROAD_CLEARANCE.y, _get_road_distance(point))


func _get_road_distance(point: Vector2) -> float:
	var reach: int = ceili(ROAD_CLEARANCE.y)
	var center: Vector2i = Vector2i(point.round())
	var nearest: float = INF
	for x: int in range(center.x - reach, center.x + reach + 1):
		for y: int in range(center.y - reach, center.y + reach + 1):
			if _roads.has(Vector2i(x, y)):
				nearest = minf(nearest, _get_distance(Rect2(x - 0.5, y - 0.5, 1.0, 1.0), point))
	return nearest
