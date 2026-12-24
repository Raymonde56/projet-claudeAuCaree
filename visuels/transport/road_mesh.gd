class_name RoadMesh
extends RefCounted
## Fabrique les routes d'une zone : chaussée, lignes de rive, tirets entre deux voies, flèches et places de quai.

const ROAD_HEIGHT: float = 0.02
const PAINT_HEIGHT: float = 0.032
const LINE_WIDTH: float = 0.05
## Recul de la ligne de rive depuis le bord de la chaussée.
const LINE_INSET: float = 0.07
## En points du tracé.
const SHORTEST_RUN: int = 5
const DASH_LENGTH: float = 0.5
const DASH_PERIOD: float = 1.1
## Au-delà, deux voies qui se touchent sont l'aller et le retour : personne ne tourne de l'une à l'autre.
const SHARPEST_TURN: float = PI * 0.6
const STEP: float = 0.1
const ARROW_PERIOD: float = 7.0
const ARROW_START: float = 2.5
const ARROW_LENGTH: float = 0.7
const ARROW_HALF_WIDTH: float = 0.13
## Case peinte où s'arrête le camion, au milieu de la voie de quai.
const STALL_SIZE: Vector2 = Vector2(0.72, 1.85)
## Place de quai peinte au sol tant qu'aucun quai n'y est construit.
const PLACE_HALF: float = 0.44
const PLACE_CORNER: float = 0.22
## Jeu admis entre deux voies qui se touchent.
const TOUCH: float = 0.05


static func build(roads: RoadMap, corner_radius: float, material: Material) -> ArrayMesh:
	var axes: Array[PackedVector2Array] = get_axes(roads, corner_radius)
	var road: SurfaceTool = ConveyorMesh.begin(material, FactoryMaterials.Id.RUBBER)
	for axis: PackedVector2Array in axes:
		_add_ribbon(road, axis, 0.0, RoadMap.HALF_WIDTH, ROAD_HEIGHT)
	for yard: Rect2 in roads.yards:
		_add_quad(road, yard.position, Vector2(yard.position.x, yard.end.y), yard.end, Vector2(yard.end.x, yard.position.y), ROAD_HEIGHT)
	var paint: SurfaceTool = ConveyorMesh.begin(material, FactoryMaterials.Id.ENAMEL)
	for index: int in axes.size():
		_add_side_lines(paint, axes, index, roads.lanes.size(), roads.yards)
	for yard: Rect2 in roads.yards:
		_add_yard_border(paint, yard, axes)
	for bay: RoadMap.Bay in roads.bays:
		_add_stall(paint, bay)
	var mesh: ArrayMesh = road.commit()
	return paint.commit(mesh)


## Flèches de sens, à part : les chevrons d'une ligne ouverte les remplacent.
static func build_arrows(roads: RoadMap, corner_radius: float, material: Material) -> ArrayMesh:
	var paint: SurfaceTool = ConveyorMesh.begin(material, FactoryMaterials.Id.ENAMEL)
	for lane: PackedVector2Array in roads.lanes:
		_add_arrows(paint, TruckPath.round_corners(lane, corner_radius))
	return paint.commit()


## Coins peints d'une place de quai, centrés sur sa cellule.
static func build_place(material: Material) -> ArrayMesh:
	var paint: SurfaceTool = ConveyorMesh.begin(material, FactoryMaterials.Id.SODIUM)
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			var corner: Vector2 = Vector2(x, y) * PLACE_HALF
			_add_line(paint, corner, corner - Vector2(x * PLACE_CORNER, 0.0))
			_add_line(paint, corner, corner - Vector2(0.0, y * PLACE_CORNER))
	return paint.commit()


## Cadre carré posé au sol autour d'une cellule.
static func build_frame(half: float, material: Material) -> ArrayMesh:
	var builder: SurfaceTool = ConveyorMesh.begin(material, FactoryMaterials.Id.SIGNAL)
	var corners: PackedVector2Array = [Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)]
	for i: int in corners.size():
		_add_line(builder, corners[i], corners[(i + 1) % corners.size()], 0.0)
	return builder.commit()


## Ruban le long de trajets, entre leurs deux arrêts. UV : de -1 à 1 en travers, et la distance parcourue.
static func build_trail(paths: Array[TruckPath], half_width: float, height: float) -> ArrayMesh:
	var builder: SurfaceTool = SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	builder.set_normal(Vector3.UP)
	for path: TruckPath in paths:
		var axis: PackedVector2Array = path.points.slice(roundi(path.start / TruckPath.SPACING), roundi(path.end / TruckPath.SPACING))
		for i: int in axis.size() - 1:
			for part: Vector2 in [Vector2(-1, 0), Vector2(1, 1), Vector2(1, 0), Vector2(-1, 0), Vector2(-1, 1), Vector2(1, 1)]:
				var point: Vector2 = axis[i + int(part.y)] + _get_side(axis, i + int(part.y)) * part.x * half_width
				builder.set_uv(Vector2(part.x, (i + part.y) * TruckPath.SPACING))
				builder.add_vertex(Vector3(point.x, height, point.y))
	return builder.commit()


## Axes de toutes les voies, virages des croisements compris. Les voies de quai passent dans les cours.
static func get_axes(roads: RoadMap, corner_radius: float) -> Array[PackedVector2Array]:
	var ways: Array[PackedVector2Array] = roads.lanes
	var axes: Array[PackedVector2Array] = []
	for way: PackedVector2Array in ways:
		axes.append(TruckPath.round_corners(way, corner_radius))
	for before: PackedVector2Array in ways:
		for after: PackedVector2Array in ways:
			if not before[-1].is_equal_approx(after[0]):
				continue
			var turn: float = absf((before[-1] - before[-2]).angle_to(after[1] - after[0]))
			if turn > 0.01 and turn < SHARPEST_TURN:
				var corner: PackedVector2Array = [before[-2], before[-1], after[1]]
				axes.append(TruckPath.round_corners(corner, corner_radius).slice(1, -1))
	return axes


static func _add_ribbon(builder: SurfaceTool, axis: PackedVector2Array, offset: float, half_width: float, height: float) -> void:
	for i: int in axis.size() - 1:
		var from_side: Vector2 = _get_side(axis, i)
		var to_side: Vector2 = _get_side(axis, i + 1)
		_add_quad(builder, axis[i] + from_side * (offset - half_width), axis[i] + from_side * (offset + half_width),
				axis[i + 1] + to_side * (offset + half_width), axis[i + 1] + to_side * (offset - half_width), height)


# Vecteur vers la droite de la voie, en un point du tracé, moyenne des deux branches.
static func _get_side(axis: PackedVector2Array, index: int) -> Vector2:
	var before: Vector2 = (axis[index] - axis[maxi(index - 1, 0)]).normalized()
	var after: Vector2 = (axis[mini(index + 1, axis.size() - 1)] - axis[index]).normalized()
	var way: Vector2 = (before + after).normalized()
	return Vector2(-way.y, way.x)


# Les `lane_count` premiers axes sont les voies, les suivants leurs virages aux croisements.
# Ligne pleine au bord de la chaussée, tirets entre deux voies voisines, rien au milieu d'un croisement.
static func _add_side_lines(builder: SurfaceTool, axes: Array[PackedVector2Array], index: int, lane_count: int, yards: Array[Rect2]) -> void:
	var line: PackedVector2Array = _sample(axes[index])
	for side: float in [-1.0, 1.0]:
		var run: PackedVector2Array = []
		for i: int in line.size():
			var right: Vector2 = _get_side(line, i) * side
			var edge: Vector2 = line[i] + right * RoadMap.HALF_WIDTH
			var is_edge: bool = _get_gap(axes, index, edge) >= RoadMap.HALF_WIDTH - TOUCH \
					and not yards.any(func(yard: Rect2) -> bool: return yard.has_point(edge))
			# Une voie juste de l'autre côté du bord : la limite se franchit, elle est en tirets.
			var has_neighbour: bool = is_edge and _get_gap(axes, index, edge + right * RoadMap.HALF_WIDTH) < TOUCH
			if is_edge and not has_neighbour:
				run.append(edge - right * LINE_INSET)
			if not is_edge or has_neighbour or i == line.size() - 1:
				_add_run(builder, run)
				run.clear()
			if has_neighbour and index < lane_count and fposmod(edge.x + edge.y, DASH_PERIOD) < DASH_LENGTH and i > 0:
				_add_line(builder, edge, edge + line[i - 1] - line[i])


# Un bout trop court n'est qu'un reste de croisement.
static func _add_run(builder: SurfaceTool, run: PackedVector2Array) -> void:
	if run.size() < SHORTEST_RUN:
		return
	for i: int in run.size() - 1:
		_add_line(builder, run[i], run[i + 1])


static func _add_yard_border(builder: SurfaceTool, yard: Rect2, axes: Array[PackedVector2Array]) -> void:
	var inner: Rect2 = yard.grow(-LINE_INSET)
	var corners: PackedVector2Array = [inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)]
	for i: int in corners.size():
		var line: PackedVector2Array = _sample([corners[i], corners[(i + 1) % corners.size()]])
		for k: int in line.size() - 1:
			var is_free: bool = true
			for axis: PackedVector2Array in axes:
				if _get_gap([axis], -1, line[k]) < RoadMap.HALF_WIDTH:
					is_free = false
			if is_free:
				_add_line(builder, line[k], line[k + 1])


static func _add_stall(builder: SurfaceTool, bay: RoadMap.Bay) -> void:
	var half: Vector2 = STALL_SIZE / 2.0
	for side: float in [-1.0, 1.0]:
		var end: Vector2 = bay.stop + Vector2(0.0, side * half.y)
		_add_line(builder, end - Vector2(half.x, 0.0), end + Vector2(half.x, 0.0))
	var road_side: float = signf(bay.stop.x - bay.dock.x) * half.x
	_add_line(builder, bay.stop + Vector2(road_side, -half.y), bay.stop + Vector2(road_side, half.y))


static func _get_gap(axes: Array[PackedVector2Array], index: int, point: Vector2) -> float:
	var gap: float = INF
	for other: int in axes.size():
		if other == index:
			continue
		for i: int in axes[other].size() - 1:
			gap = minf(gap, Geometry2D.get_closest_point_to_segment(point, axes[other][i], axes[other][i + 1]).distance_to(point))
	return gap


static func _add_arrows(builder: SurfaceTool, axis: PackedVector2Array) -> void:
	var line: PackedVector2Array = _sample(axis)
	var place: float = ARROW_START
	while place + ARROW_LENGTH < (line.size() - 1) * STEP:
		var index: int = roundi(place / STEP)
		var tail: Vector2 = line[index]
		var tip: Vector2 = line[mini(index + roundi(ARROW_LENGTH / STEP), line.size() - 1)]
		var way: Vector2 = (tip - tail).normalized()
		if tail.distance_to(tip) > ARROW_LENGTH * 0.98:
			var side: Vector2 = Vector2(-way.y, way.x)
			var neck: Vector2 = tip - way * ARROW_LENGTH * 0.45
			_add_line(builder, tail, neck)
			_add_quad(builder, neck - side * ARROW_HALF_WIDTH, neck + side * ARROW_HALF_WIDTH, tip, tip, PAINT_HEIGHT)
		place += ARROW_PERIOD


static func _sample(axis: PackedVector2Array) -> PackedVector2Array:
	var line: PackedVector2Array = TruckPath.resample(axis)
	if not line[-1].is_equal_approx(axis[-1]):
		line.append(axis[-1])
	return line


static func _add_line(builder: SurfaceTool, from: Vector2, to: Vector2, height: float = PAINT_HEIGHT, width: float = LINE_WIDTH) -> void:
	var way: Vector2 = (to - from).normalized()
	var side: Vector2 = Vector2(-way.y, way.x) * width / 2.0
	_add_quad(builder, from - side, from + side, to + side, to - side, height)


# Coins : arrière gauche, arrière droite, avant droite, avant gauche.
static func _add_quad(builder: SurfaceTool, a: Vector2, b: Vector2, c: Vector2, d: Vector2, height: float) -> void:
	for point: Vector2 in [a, c, b, a, d, c]:
		builder.set_normal(Vector3.UP)
		builder.add_vertex(Vector3(point.x, height, point.y))
