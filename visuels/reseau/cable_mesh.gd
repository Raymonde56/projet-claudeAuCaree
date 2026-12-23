class_name CableMesh
extends RefCounted
## Modèles d'un câble d'une unité de long, le long de X. Les shaders les placent, les courbent et les ouvrent.

const STEPS: int = 20
const SIDES: int = 6
## Les deux moitiés ne se touchent pas : le câble peut se rompre au milieu.
const HALVES: Array[Vector2] = [Vector2(0.0, 0.49999), Vector2(0.50001, 1.0)]


## Tube de rayon 1.
static func build_tube(material: Material) -> ArrayMesh:
	var profile: PackedVector2Array = []
	for side: int in SIDES + 1:
		profile.append(Vector2.from_angle(TAU * side / SIDES))
	return _sweep(profile, material)


## Ruban plat, de -1 à 1 en largeur.
static func build_ribbon(material: Material) -> ArrayMesh:
	return _sweep([Vector2(-1.0, 0.0), Vector2(1.0, 0.0)], material)


# Étire un profil (z, y) le long de X.
static func _sweep(profile: PackedVector2Array, material: Material) -> ArrayMesh:
	var builder: SurfaceTool = SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	builder.set_material(material)
	var steps: int = STEPS / HALVES.size()
	for half: Vector2 in HALVES:
		for step: int in steps:
			var from: float = lerpf(half.x, half.y, float(step) / steps)
			var to: float = lerpf(half.x, half.y, float(step + 1) / steps)
			for side: int in profile.size() - 1:
				var a: Vector2 = profile[side]
				var b: Vector2 = profile[side + 1]
				for corner: Vector3 in [
						Vector3(from, a.y, a.x), Vector3(to, a.y, a.x), Vector3(to, b.y, b.x),
						Vector3(from, a.y, a.x), Vector3(to, b.y, b.x), Vector3(from, b.y, b.x)]:
					builder.set_normal(Vector3(0.0, corner.y, corner.z).normalized())
					builder.add_vertex(corner)
	return builder.commit()
