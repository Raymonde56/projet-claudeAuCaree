class_name ModelLibrary
extends RefCounted
## Modèles de assets/modeles/, chargés une seule fois. Fabriqués par les scripts de assets/modeles/source/.

const FOLDER: String = "res://assets/modeles"
const BODY: StringName = &"Body"
## Pièce mobile ; son origine est l'axe du mouvement.
const MOVING: StringName = &"Moving"
## Pièce qui suit la course de la pièce mobile sans tourner avec elle.
const SLIDING: StringName = &"Sliding"

static var _scenes: Dictionary[StringName, PackedScene] = {}


static func has_model(model_id: StringName) -> bool:
	return ResourceLoader.exists(_get_path(model_id))


static func instantiate(model_id: StringName) -> Node3D:
	if not _scenes.has(model_id):
		_scenes[model_id] = load(_get_path(model_id))
	return _scenes[model_id].instantiate()


## Maillage seul, pour les objets répétés (MultiMesh).
static func get_mesh(model_id: StringName) -> Mesh:
	var scene: Node3D = instantiate(model_id)
	var mesh: Mesh = (scene.get_node(NodePath(BODY)) as MeshInstance3D).mesh
	scene.free()
	return mesh


static func _get_path(model_id: StringName) -> String:
	return FOLDER.path_join("%s.glb" % model_id)
