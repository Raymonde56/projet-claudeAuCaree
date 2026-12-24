class_name FigureLods
extends RefCounted
## Maillages allégés d'un personnage, tirés de ceux que Godot calcule à l'import (`meshes/generate_lods`).
##
## Godot les choisit lui-même pour un objet seul, mais pas pour une foule dessinée en un appel : il prend la distance
## au volume entier, donc toujours le maillage le plus fin.

## Écart toléré avec le maillage d'origine, en pixels, sur un écran de SCREEN_HEIGHT lignes.
const TOLERANCE: float = 1.0
const SCREEN_HEIGHT: float = 1080.0
## Champ vertical de la caméra du jeu.
const FIELD_OF_VIEW: float = 45.0
## Un maillage qui ne sert qu'au-delà de cette distance ne vaut pas un appel de dessin.
const FARTHEST: float = 40.0
## Un maillage qui n'enlève pas au moins ce nombre de triangles non plus.
const MIN_GAIN: int = 400
## Écart toléré pour une ombre, en mètres : le flou de l'ombre le couvre.
const SHADOW_TOLERANCE: float = 0.03

static var _known: Dictionary[StringName, FigureLods] = {}

## Du plus fin au plus léger.
var meshes: Array[Mesh] = []
## Distance à partir de laquelle chaque maillage suffit ; 0 pour le premier.
var distances: PackedFloat32Array = []
var shadow: Mesh


static func get_for(model_id: StringName) -> FigureLods:
	if not _known.has(model_id):
		_known[model_id] = FigureLods.new(ModelLibrary.get_mesh(model_id))
	return _known[model_id]


## Distance à partir de laquelle un écart de `gap` mètres reste invisible.
static func get_distance(gap: float) -> float:
	var lines_per_meter: float = SCREEN_HEIGHT / (2.0 * tan(deg_to_rad(FIELD_OF_VIEW) / 2.0))
	return gap * lines_per_meter / TOLERANCE


func _init(source: Mesh) -> void:
	meshes.append(source)
	distances.append(0.0)
	shadow = source
	# Sans affichage (tests), le moteur de rendu ne garde aucun maillage.
	var surface: Dictionary = RenderingServer.mesh_get_surface(source.get_rid(), 0)
	var last_size: int = surface.get("index_count", 0)
	for lod: Dictionary in surface.get("lods", []):
		var indices: PackedInt32Array = _read_indices(lod["index_data"], surface["vertex_count"])
		var gap: float = lod["edge_length"]
		if gap <= SHADOW_TOLERANCE:
			shadow = _make_mesh(source, indices)
		if get_distance(gap) > FARTHEST or last_size - indices.size() < MIN_GAIN * 3:
			continue
		last_size = indices.size()
		meshes.append(_make_mesh(source, indices))
		distances.append(get_distance(gap))


# Le moteur range les numéros sur deux octets tant que le maillage a moins de 65 536 sommets.
static func _read_indices(bytes: PackedByteArray, vertex_count: int) -> PackedInt32Array:
	if vertex_count > 65535:
		return bytes.to_int32_array()
	var indices: PackedInt32Array = []
	indices.resize(bytes.size() / 2)
	for i: int in indices.size():
		indices[i] = bytes.decode_u16(i * 2)
	return indices


static func _make_mesh(source: Mesh, indices: PackedInt32Array) -> ArrayMesh:
	var arrays: Array = source.surface_get_arrays(0)
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
