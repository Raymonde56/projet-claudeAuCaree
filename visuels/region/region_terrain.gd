class_name RegionTerrain
extends RefCounted
## Relief de la maquette de la région : plat sous les lieux et le long des routes, collines ailleurs, montagnes au nord,
## et le puits en gradins de chaque carrière. Un mètre par unité de la feuille (RegionPlan).

## Bords du terrain, au-delà de la feuille : la brume les cache.
const AREA: Rect2 = Rect2(-90, -80, 340, 230)
const STEP: float = 1.25
const HILLS: float = 10.0
const MOUNTAINS: float = 38.0
## Distances à la feuille où les montagnes du nord commencent et finissent de monter.
const NORTH: Vector2 = Vector2(2.0, 62.0)
## Distance à une route ou à un lieu où le terrain est plat, puis où il a toute sa hauteur.
const ROAD_FLAT: Vector2 = Vector2(2.6, 15.0)
const PLACE_FLAT: Vector2 = Vector2(1.0, 13.0)
## Le puits a sa propre grille, plus fine, pour des gradins nets ; le grand terrain passe loin dessous.
const PIT_STEP: float = 0.3
const SINK: float = 14.0
const REACH: int = 13
## Puits : gradins, profondeur de chacun, largeur du bord plat.
const BENCHES: int = 4
const BENCH_DEPTH: float = 1.5
const PIT_RIM: float = 0.9
## Le puits s'ouvre au nord de la route et déborde du site : une carrière mange la colline.
const PIT_SHARE: Rect2 = Rect2(0.36, -0.78, 1.1, 1.08)

var _plan: RegionPlan
var _hills: FastNoiseLite = FastNoiseLite.new()
var _count: Vector2i
var _road_gap: PackedFloat32Array = []


func _init(plan: RegionPlan) -> void:
	_plan = plan
	_hills.seed = 4
	_hills.frequency = 0.021
	_hills.fractal_octaves = 3
	_count = Vector2i((AREA.size / STEP).ceil()) + Vector2i.ONE
	_road_gap.resize(_count.x * _count.y)
	_road_gap.fill(ROAD_FLAT.y)
	for path: PackedVector2Array in plan.roads + plan.rails:
		_stamp(path)


## Hauteur du sol, en mètres.
func get_height(point: Vector2) -> float:
	var pit: float = _get_pit_depth(point)
	if pit > 0.0:
		return -pit
	var place_gap: float = ROAD_FLAT.y
	for place: int in _plan.places.size():
		var frame: Rect2 = _plan.get_frame(place)
		place_gap = minf(place_gap, _get_gap(frame, point))
		if _plan.is_quarry(place):
			place_gap = minf(place_gap, _get_gap(get_pit(place), point))
	var free: float = smoothstep(PLACE_FLAT.x, PLACE_FLAT.y, place_gap) * smoothstep(ROAD_FLAT.x, ROAD_FLAT.y, _get_road_gap(point))
	var hill: float = maxf(_hills.get_noise_2dv(point) + 0.22, -0.08) * HILLS
	var ridge: float = smoothstep(NORTH.x, NORTH.y, -point.y) * (0.55 + absf(_hills.get_noise_2dv(point * 0.8 + Vector2(300, 0)))) * MOUNTAINS
	return (hill + ridge) * free


func build(material: Material) -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()
	_add_grid(mesh, AREA, STEP, material, true)
	for place: int in _plan.places.size():
		if _plan.is_quarry(place):
			_add_grid(mesh, get_pit(place), PIT_STEP, material, false)
	return mesh


func _add_grid(mesh: ArrayMesh, area: Rect2, step: float, material: Material, has_holes: bool) -> void:
	var count: Vector2i = Vector2i((area.size / step).ceil()) + Vector2i.ONE
	var points: PackedVector3Array = []
	var colors: PackedColorArray = []
	for y: int in count.y:
		for x: int in count.x:
			var point: Vector2 = area.position + Vector2(x, y) * step
			var height: float = get_height(point)
			if has_holes and _is_deep_in_pit(point):
				height -= SINK
			points.append(Vector3(point.x, height, point.y))
			colors.append(_get_cover(point))
	var indices: PackedInt32Array = []
	for y: int in count.y - 1:
		for x: int in count.x - 1:
			var corner: int = y * count.x + x
			indices.append_array([corner, corner + 1, corner + count.x + 1, corner, corner + count.x + 1, corner + count.x])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_NORMAL] = _find_normals(points, count, step)
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(mesh.get_surface_count() - 1, material)


# Un pas en retrait du bord : aucun jour entre les deux grilles.
func _is_deep_in_pit(point: Vector2) -> bool:
	for place: int in _plan.places.size():
		if _plan.is_quarry(place) and get_pit(place).grow(-STEP).has_point(point):
			return true
	return false


## Emprise du puits d'une carrière, bord compris.
func get_pit(place: int) -> Rect2:
	var frame: Rect2 = _plan.get_frame(place)
	return Rect2(frame.position + frame.size * PIT_SHARE.position, frame.size * PIT_SHARE.size)


# Profondeur à cet endroit : une marche tous les tant de mètres depuis le bord, qui ondule.
func _get_pit_depth(point: Vector2) -> float:
	for place: int in _plan.places.size():
		if not _plan.is_quarry(place):
			continue
		var pit: Rect2 = get_pit(place)
		if not pit.has_point(point):
			continue
		var away: Vector2 = (point - pit.get_center()) / (pit.size / 2.0)
		# Un carré arrondi, entre le cercle et le rectangle.
		var out: float = pow(pow(absf(away.x), 3.0) + pow(absf(away.y), 3.0), 1.0 / 3.0)
		var inward: float = (1.0 - out) * minf(pit.size.x, pit.size.y) / 2.0 + _hills.get_noise_2dv(point * 6.0) * 0.6
		var bench: float = (minf(pit.size.x, pit.size.y) / 2.0 - PIT_RIM) / (BENCHES + 0.6)
		var steps: float = maxf(inward / bench, 0.0)
		var whole: float = floorf(steps)
		return minf(whole + smoothstep(0.0, 0.45, steps - whole), BENCHES) * BENCH_DEPTH
	return 0.0


func _get_cover(point: Vector2) -> Color:
	var cover: Color = Color(0.0, 0.0, 0.0, 0.0)
	for place: int in _plan.places.size():
		var frame: Rect2 = _plan.get_frame(place)
		var gap: float = _get_gap(frame, point)
		var share: float = 1.0 - smoothstep(0.0, 3.5, gap + _hills.get_noise_2dv(point * 5.0) * 2.5)
		if _plan.is_quarry(place):
			cover.r = maxf(cover.r, maxf(share, 1.0 - smoothstep(0.0, 3.0, _get_gap(get_pit(place), point))))
		elif _plan.is_village(place):
			cover.g = maxf(cover.g, share)
	cover.b = 1.0 - smoothstep(1.4, 4.0, _get_road_gap(point))
	return cover


static func _get_gap(frame: Rect2, point: Vector2) -> float:
	return (frame.position - point).max(point - frame.end).max(Vector2.ZERO).length()


func _get_road_gap(point: Vector2) -> float:
	var place: Vector2 = ((point - AREA.position) / STEP).clamp(Vector2.ZERO, Vector2(_count - Vector2i.ONE * 2))
	var cell: Vector2i = Vector2i(place)
	var share: Vector2 = place - Vector2(cell)
	var corner: int = cell.y * _count.x + cell.x
	return lerpf(lerpf(_road_gap[corner], _road_gap[corner + 1], share.x), lerpf(_road_gap[corner + _count.x], _road_gap[corner + _count.x + 1], share.x), share.y)


# Distance à ce tracé, écrite autour de chacun de ses points seulement.
func _stamp(path: PackedVector2Array) -> void:
	for point: Vector2 in path:
		var center: Vector2i = Vector2i((point - AREA.position) / STEP)
		for y: int in range(maxi(center.y - REACH, 0), mini(center.y + REACH, _count.y)):
			for x: int in range(maxi(center.x - REACH, 0), mini(center.x + REACH, _count.x)):
				var gap: float = (AREA.position + Vector2(x, y) * STEP).distance_to(point)
				var index: int = y * _count.x + x
				if gap < _road_gap[index]:
					_road_gap[index] = gap


static func _find_normals(points: PackedVector3Array, count: Vector2i, step: float) -> PackedVector3Array:
	var normals: PackedVector3Array = []
	for y: int in count.y:
		for x: int in count.x:
			var west: float = points[y * count.x + maxi(x - 1, 0)].y
			var east: float = points[y * count.x + mini(x + 1, count.x - 1)].y
			var north: float = points[maxi(y - 1, 0) * count.x + x].y
			var south: float = points[mini(y + 1, count.y - 1) * count.x + x].y
			normals.append(Vector3(west - east, 2.0 * step, north - south).normalized())
	return normals
