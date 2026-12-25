class_name RailMesh
extends RefCounted
## Fabrique une voie ferrée le long d'un tracé : deux rails, et la place de ses traverses. Sert aux lieux et à la maquette.

const TIE_SEED: int = 5
## À l'abandon, une traverse sur tant manque et les autres ont bougé.
const TIE_HOLE: int = 6
## Gravier, dans le code de couleurs de ce shader.
const BED_COVER: Color = Color(1.0, 0.0, 0.0)
const TIE_DRIFT: float = 0.09


## `points` : dessus des traverses, à écart régulier. `size` : largeur et hauteur d'un rail.
static func build_rails(points: PackedVector3Array, gauge: float, size: Vector2) -> ArrayMesh:
	var builder: SurfaceTool = ConveyorMesh.begin(null, FactoryMaterials.Id.STEEL)
	for side: float in [-1.0, 1.0]:
		for i: int in points.size() - 1:
			var from: Vector3 = points[i] + _get_side(points, i) * side * gauge / 2.0
			var to: Vector3 = points[i + 1] + _get_side(points, i + 1) * side * gauge / 2.0
			var half: Vector3 = _get_side(points, i) * size.x / 2.0
			var half_to: Vector3 = _get_side(points, i + 1) * size.x / 2.0
			var up: Vector3 = Vector3.UP * size.y
			_add_quad(builder, from - half + up, from + half + up, to + half_to + up, to - half_to + up, Vector3.UP)
			_add_quad(builder, from + half, from + half + up, to + half_to + up, to + half_to, half)
			_add_quad(builder, from - half, from - half + up, to - half_to + up, to - half_to, -half)
	return builder.commit()


## Ruban plat le long du tracé, `lift` mètres sous lui : le ballast,
## pour le shader region_ground.gdshader.
static func build_bed(points: PackedVector3Array, width: float, lift: float) -> ArrayMesh:
	var builder: SurfaceTool = SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	builder.set_color(BED_COVER)
	for i: int in points.size() - 1:
		var from: Vector3 = points[i] + Vector3.DOWN * lift
		var to: Vector3 = points[i + 1] + Vector3.DOWN * lift
		var half: Vector3 = _get_side(points, i) * width / 2.0
		var half_to: Vector3 = _get_side(points, i + 1) * width / 2.0
		_add_quad(builder, from - half, from + half, to + half_to, to - half_to, Vector3.UP)
	return builder.commit()


## Une traverse tous les `step` mètres. `size` : longueur le long de la voie, hauteur, largeur.
static func build_ties(points: PackedVector3Array, step: float, size: Vector3, is_restored: bool) -> MultiMesh:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = TIE_SEED
	var places: Array[Transform3D] = []
	var done: float = 0.0
	var index: int = 0
	for i: int in points.size() - 1:
		var length: float = points[i].distance_to(points[i + 1])
		while index * step <= done + length:
			var drift: float = 0.0 if is_restored else random.randf_range(-TIE_DRIFT, TIE_DRIFT)
			var way: Vector3 = points[i + 1] - points[i]
			if is_restored or index % TIE_HOLE != TIE_HOLE - 1:
				places.append(Transform3D(Basis(Vector3.UP, -Vector2(way.x, way.z).angle() + drift),
						points[i].lerp(points[i + 1], (index * step - done) / length) + Vector3.DOWN * size.y / 2.0))
			index += 1
		done += length
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	var wood: StandardMaterial3D = StandardMaterial3D.new()
	wood.albedo_color = FactoryMaterials.TABLE[FactoryMaterials.Id.WOOD][0].darkened(0.35)
	wood.roughness = 0.95
	box.material = wood
	var copies: MultiMesh = MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.mesh = box
	SiteBorders.set_places(copies, places)
	return copies


static func _get_side(points: PackedVector3Array, index: int) -> Vector3:
	var way: Vector3 = points[mini(index + 1, points.size() - 1)] - points[maxi(index - 1, 0)]
	return Vector3(-way.z, 0.0, way.x).normalized()


# La face regarde vers `out`.
static func _add_quad(builder: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
	var is_turned: bool = (c - a).cross(b - a).dot(out) < 0.0
	builder.set_normal(out.normalized())
	for point: Vector3 in [a, c, b, a, d, c] if is_turned else [a, b, c, a, c, d]:
		builder.add_vertex(point)
