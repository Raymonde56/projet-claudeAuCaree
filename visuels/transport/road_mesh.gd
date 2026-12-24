class_name RoadMesh
extends RefCounted
## Fabrique le sol d'une carte à routes : chaussée aux coins arrondis, lignes de rive et tirets du milieu.
##
## Chaque cellule est un carré. Un coin sorti s'arrondit en rognant sa cellule, un coin rentré en débordant un peu sur
## la terre, là où un camion coupe son virage.

const ROAD_HEIGHT: float = 0.02
const PAINT_HEIGHT: float = 0.03
const LINE_WIDTH: float = 0.04
## Recul de la ligne de rive depuis le bord de la chaussée.
const LINE_INSET: float = 0.05
## Rayon d'un coin sorti, au bout d'une route puis ailleurs, et d'un coin rentré.
const END_RADIUS: float = 0.5
const OUTER_RADIUS: float = 1.0
const INNER_RADIUS: float = 0.6
const ARC_STEPS: int = 8
const DASH: float = 0.42
## Début et fin des traits d'une place à quai, depuis le milieu de la cellule du mur.
const BAY_REACH: Vector2 = Vector2(0.72, 1.7)


## `cells` : cellules de route, y compris celles qui dépassent de la carte.
static func build(cells: Dictionary[Vector2i, bool]) -> ArrayMesh:
	var road: SurfaceTool = ConveyorMesh.begin(null, FactoryMaterials.Id.RUBBER)
	var paint: SurfaceTool = ConveyorMesh.begin(null, FactoryMaterials.Id.ENAMEL)
	for cell: Vector2i in cells:
		_add_cell(road, cells, cell)
		_add_corner_lines(paint, cells, cell)
		_add_side_lines(paint, cells, cell)
		_add_dash(paint, cells, cell)
	return paint.commit(road.commit())


## Places peintes au sol devant les portes de quai : un trait entre deux portes, un repère d'arrêt au milieu.
static func build_bays(area: Rect2i, side: int, first: int, last: int) -> ArrayMesh:
	var paint: SurfaceTool = ConveyorMesh.begin(null, FactoryMaterials.Id.ENAMEL)
	var out: Vector2 = _dir(side)
	var way: Vector2 = Vector2(-out.y, out.x)
	for step: int in range(first, last + 2):
		var base: Vector2 = Vector2(HallFrame.get_cell(area, side, 0)) + way * (step - 0.5) + out * BAY_REACH.x
		_add_line(paint, base, base + out * (BAY_REACH.y - BAY_REACH.x))
	return paint.commit()


## Cadre carré posé au sol autour d'une cellule.
static func build_frame(half: float) -> ArrayMesh:
	var builder: SurfaceTool = ConveyorMesh.begin(null, FactoryMaterials.Id.SIGNAL)
	var corners: PackedVector2Array = [Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)]
	for i: int in corners.size():
		_add_line(builder, corners[i], corners[(i + 1) % corners.size()], 0.0)
	return builder.commit()


## Ruban le long d'une boucle. UV : de -1 à 1 en travers, et la distance parcourue, un peu étirée pour que la boucle
## compte un nombre entier de `period` : le motif se referme sans saut.
static func build_trail(route: LineRoute, half_width: float, height: float, period: float) -> ArrayMesh:
	var length: float = (route.points.size() - 1) * LineRoute.SPACING
	var step: float = maxf(roundf(length / period), 1.0) * period / (route.points.size() - 1)
	var builder: SurfaceTool = SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	builder.set_normal(Vector3.UP)
	for i: int in route.points.size() - 1:
		for part: Vector2 in [Vector2(-1, 0), Vector2(1, 1), Vector2(1, 0), Vector2(-1, 0), Vector2(-1, 1), Vector2(1, 1)]:
			var index: int = i + int(part.y)
			var way: Vector2 = route.points[mini(index + 1, route.points.size() - 1)] - route.points[maxi(index - 1, 0)]
			var point: Vector2 = route.points[index] + Vector2(-way.y, way.x).normalized() * part.x * half_width
			builder.set_uv(Vector2(part.x, index * step))
			builder.add_vertex(Vector3(point.x, height, point.y))
	return builder.commit()


# --- Coins ---

# Rayon du coin sorti d'une cellule, 0 s'il n'y en a pas. `side` : le coin est entre cette direction et la suivante.
static func _get_outer_radius(cells: Dictionary[Vector2i, bool], cell: Vector2i, side: int) -> float:
	if cells.has(cell + _dir(side)) or cells.has(cell + _dir(side + 1)):
		return 0.0
	var is_end: bool = not cells.has(cell + _dir(side + 2)) or not cells.has(cell + _dir(side + 3))
	return END_RADIUS if is_end else OUTER_RADIUS


static func _is_inner_corner(cells: Dictionary[Vector2i, bool], cell: Vector2i, side: int) -> bool:
	return cells.has(cell + _dir(side)) and cells.has(cell + _dir(side + 1)) and not cells.has(cell + _dir(side) + _dir(side + 1))


static func _add_cell(road: SurfaceTool, cells: Dictionary[Vector2i, bool], cell: Vector2i) -> void:
	var outline: PackedVector2Array = []
	for side: int in 4:
		var corner: Vector2 = _get_corner(cell, side)
		var radius: float = _get_outer_radius(cells, cell, side)
		if radius == 0.0:
			outline.append(corner)
		else:
			var center: Vector2 = corner - Vector2(_dir(side) + _dir(side + 1)) * radius
			outline.append_array(_get_arc(center, _dir(side), _dir(side + 1), radius))
		if _is_inner_corner(cells, cell, side):
			var out: Vector2 = Vector2(_dir(side) + _dir(side + 1)) * INNER_RADIUS
			var fillet: PackedVector2Array = _get_arc(corner + out, -_dir(side), -_dir(side + 1), INNER_RADIUS)
			for i: int in fillet.size() - 1:
				_add_triangle(road, corner, fillet[i], fillet[i + 1], ROAD_HEIGHT)
	for i: int in range(1, outline.size() - 1):
		_add_triangle(road, outline[0], outline[i], outline[i + 1], ROAD_HEIGHT)


static func _add_corner_lines(paint: SurfaceTool, cells: Dictionary[Vector2i, bool], cell: Vector2i) -> void:
	for side: int in 4:
		var corner: Vector2 = _get_corner(cell, side)
		var out: Vector2 = _dir(side) + _dir(side + 1)
		var radius: float = _get_outer_radius(cells, cell, side)
		if radius > 0.0:
			_add_path(paint, _get_arc(corner - out * radius, _dir(side), _dir(side + 1), radius - LINE_INSET))
		if _is_inner_corner(cells, cell, side):
			_add_path(paint, _get_arc(corner + out * INNER_RADIUS, -_dir(side), -_dir(side + 1), INNER_RADIUS + LINE_INSET))


# Bords droits, raccourcis là où commence un arrondi.
static func _add_side_lines(paint: SurfaceTool, cells: Dictionary[Vector2i, bool], cell: Vector2i) -> void:
	for side: int in 4:
		if cells.has(cell + _dir(side)):
			continue
		var from: float = _get_trim(cells, cell, side, side + 3)
		var to: float = 1.0 - _get_trim(cells, cell, side, side + 1)
		if to - from < LINE_WIDTH:
			continue
		var edge: Vector2 = Vector2(cell) + Vector2(_dir(side)) * (0.5 - LINE_INSET)
		var along: Vector2 = _dir(side + 1)
		_add_line(paint, edge + along * (from - 0.5), edge + along * (to - 0.5))


# Longueur prise par l'arrondi au bout `toward` du bord `side`.
static func _get_trim(cells: Dictionary[Vector2i, bool], cell: Vector2i, side: int, toward: int) -> float:
	if not cells.has(cell + _dir(toward)):
		return _get_outer_radius(cells, cell, side if posmod(toward - side, 4) == 1 else toward)
	return INNER_RADIUS if cells.has(cell + _dir(toward) + _dir(side)) else 0.0


# Un tiret au milieu des lignes droites larges d'une cellule.
static func _add_dash(paint: SurfaceTool, cells: Dictionary[Vector2i, bool], cell: Vector2i) -> void:
	for side: int in 2:
		var along: Vector2 = Vector2(_dir(side))
		if cells.has(cell + _dir(side)) and cells.has(cell + _dir(side + 2)) and not cells.has(cell + _dir(side + 1)) and not cells.has(cell + _dir(side + 3)):
			_add_line(paint, Vector2(cell) - along * DASH / 2.0, Vector2(cell) + along * DASH / 2.0)


# --- Outils ---

static func _dir(side: int) -> Vector2i:
	return Building.DIRECTIONS[side % 4]


static func _get_corner(cell: Vector2i, side: int) -> Vector2:
	return Vector2(cell) + Vector2(_dir(side) + _dir(side + 1)) / 2.0


static func _get_arc(center: Vector2, from: Vector2, to: Vector2, radius: float) -> PackedVector2Array:
	var arc: PackedVector2Array = []
	for step: int in ARC_STEPS + 1:
		arc.append(center + from.slerp(to, float(step) / ARC_STEPS) * radius)
	return arc


static func _add_path(builder: SurfaceTool, path: PackedVector2Array) -> void:
	for i: int in path.size() - 1:
		_add_line(builder, path[i], path[i + 1])


static func _add_line(builder: SurfaceTool, from: Vector2, to: Vector2, height: float = PAINT_HEIGHT) -> void:
	var way: Vector2 = (to - from).normalized()
	var side: Vector2 = Vector2(-way.y, way.x) * LINE_WIDTH / 2.0
	_add_triangle(builder, from - side, from + side, to + side, height)
	_add_triangle(builder, from - side, to + side, to - side, height)


# Toujours la face vers le ciel, quel que soit l'ordre donné.
static func _add_triangle(builder: SurfaceTool, a: Vector2, b: Vector2, c: Vector2, height: float) -> void:
	var is_turned: bool = (b - a).cross(c - a) < 0.0
	for point: Vector2 in [a, c, b] if is_turned else [a, b, c]:
		builder.set_normal(Vector3.UP)
		builder.add_vertex(Vector3(point.x, height, point.y))
