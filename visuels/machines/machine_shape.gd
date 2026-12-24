class_name MachineShape
extends RefCounted
## Vraie surface d'un bâtiment, lue dans son modèle : pour qu'un outil touche la tôle, quel que soit le modèle du moment.
## Tout est dans le repère du bâtiment, non tourné.

const FAR: float = 100.0

static var _shapes: Dictionary[StringName, MachineShape] = {}

# Une surface par pièce du modèle : maillage, pose de la pièce, et son inverse.
var _meshes: Array[TriangleMesh] = []
var _poses: Array[Transform3D] = []
var _backs: Array[Transform3D] = []
# Numéros des pièces mobiles.
var _moving: Array[int] = []


static func get_shape(type_id: StringName) -> MachineShape:
	if not _shapes.has(type_id):
		var shape: MachineShape = MachineShape.new()
		var model: Node3D = ModelLibrary.instantiate(type_id)
		for node: Node in model.find_children("*", "MeshInstance3D", true, false):
			if node.name in [ModelLibrary.MOVING, ModelLibrary.SLIDING]:
				shape._moving.append(shape._meshes.size())
			shape._meshes.append((node as MeshInstance3D).mesh.generate_triangle_mesh())
			shape._poses.append((node as MeshInstance3D).transform)
			shape._backs.append((node as MeshInstance3D).transform.affine_inverse())
		model.free()
		_shapes[type_id] = shape
	return _shapes[type_id]


## Distance de `from` à la surface en allant vers `way` (longueur 1), ou FAR s'il n'y a rien.
func get_distance(from: Vector3, way: Vector3) -> float:
	var hit: Dictionary = find_surface(from, way)
	return FAR if hit.is_empty() else from.distance_to(hit.position)


## Premier point touché en allant de `from` vers `way`, sa normale, et s'il est sur la pièce mobile :
## { position, normal, is_moving }. Vide s'il n'y a rien.
func find_surface(from: Vector3, way: Vector3) -> Dictionary:
	var nearest: Dictionary = {}
	for i: int in _meshes.size():
		var back: Transform3D = _backs[i]
		var hit: Dictionary = _meshes[i].intersect_ray(back * from, back.basis * way)
		if hit.is_empty():
			continue
		var point: Vector3 = _poses[i] * (hit.position as Vector3)
		if nearest.is_empty() or point.distance_squared_to(from) < (nearest.position as Vector3).distance_squared_to(from):
			nearest = {"position": point, "normal": (_poses[i].basis * (hit.normal as Vector3)).normalized(), "is_moving": i in _moving}
	return nearest


## Vrai si ce segment traverse la surface.
func is_crossed(from: Vector3, to: Vector3) -> bool:
	for i: int in _meshes.size():
		var back: Transform3D = _backs[i]
		if not _meshes[i].intersect_segment(back * from, back * to).is_empty():
			return true
	return false
