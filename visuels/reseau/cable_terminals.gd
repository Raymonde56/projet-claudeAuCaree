class_name CableTerminals
extends Node3D
## Ce qui tient les câbles : une borne à isolateur là où chacun s'accroche, et les poteaux des câbles qui enjambent
## une machine. Une borne n'existe que si un câble s'en sert.

const TERMINAL: StringName = &"cable_terminal"
const POST: StringName = &"cable_post"
## Du sommet du poteau au câble, tenu par l'isolateur.
const STUB: float = 0.1

var _heads: MultiMeshInstance3D
var _posts: MultiMeshInstance3D


## Sans `control_map`, tout reste usé.
func setup(area: AABB, control_map: ControlMap = null) -> void:
	var material: ShaderMaterial = FactoryMaterials.make_object_material()
	if control_map != null:
		control_map.apply_to(material)
	_heads = _add_batch(ModelLibrary.get_mesh(TERMINAL), material, area)
	_posts = _add_batch(ModelLibrary.get_mesh(POST), material, area)


## Points où poser une borne, un par câble et par bout. Les doublons sont retirés.
func rebuild(places: Array[Vector3]) -> void:
	var unique: Dictionary[Vector3, bool] = {}
	for place: Vector3 in places:
		unique[place.snappedf(0.001)] = true
	_heads.multimesh.instance_count = unique.size()
	_posts.multimesh.instance_count = unique.size()
	var index: int = 0
	for place: Vector3 in unique:
		_heads.multimesh.set_instance_transform(index, Transform3D(Basis.IDENTITY, place))
		var height: float = place.y - STUB
		_posts.multimesh.set_instance_transform(index, Transform3D(Basis.from_scale(Vector3(1.0, height, 1.0)), Vector3(place.x, 0.0, place.z)))
		index += 1


func get_count() -> int:
	return _heads.multimesh.instance_count


## Bornes et poteaux d'un câble. Un relais porte déjà ses isolateurs.
static func get_places(link: NetworkLink, path: CablePath) -> Array[Vector3]:
	var places: Array[Vector3] = []
	if not CableRoutes.has_arms(link.from.type.id):
		places.append(path.start)
	if not CableRoutes.has_arms(link.to.type.id):
		places.append(path.start + path.span)
	if path.is_raised():
		places.append(path.get_point(CablePath.FIRST_SUPPORT))
		places.append(path.get_point(CablePath.LAST_SUPPORT))
	return places


func _add_batch(mesh: Mesh, material: Material, area: AABB) -> MultiMeshInstance3D:
	var batch: MultiMeshInstance3D = MultiMeshInstance3D.new()
	batch.multimesh = MultiMesh.new()
	batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	batch.multimesh.mesh = mesh
	batch.multimesh.custom_aabb = area
	batch.custom_aabb = area
	batch.material_override = material
	add_child(batch)
	return batch
