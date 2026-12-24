class_name CableBatch
extends MultiMeshInstance3D
## Copies d'un même modèle, une par câble, dessinées en un seul appel. Le shader fait la forme :
## une copie ne contient que le départ (origine), le vecteur jusqu'à l'arrivée (axe X), les appuis (axe Y) et quatre
## valeurs libres.

## 12 valeurs de position (3 lignes de 4), puis 4 valeurs libres pour le shader.
const STRIDE: int = 16
const CUSTOM_OFFSET: int = 12

var count: int = 0
var buffer: PackedFloat32Array = []


func _init(mesh: Mesh, area: AABB) -> void:
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = mesh
	# Le shader déplace les points : la zone entière sert de volume visible.
	multimesh.custom_aabb = area
	custom_aabb = area


func clear() -> void:
	count = 0
	buffer.clear()


func add(start: Vector3, span: Vector3, shape: Vector3, custom: Vector4) -> void:
	buffer.append_array([
		span.x, shape.x, 0.0, start.x,
		span.y, shape.y, 0.0, start.y,
		span.z, shape.z, 1.0, start.z,
		custom.x, custom.y, custom.z, custom.w,
	])
	count += 1


func get_start(index: int) -> Vector3:
	var base: int = index * STRIDE
	return Vector3(buffer[base + 3], buffer[base + 7], buffer[base + 11])


func get_custom(index: int) -> Vector4:
	var base: int = index * STRIDE + CUSTOM_OFFSET
	return Vector4(buffer[base], buffer[base + 1], buffer[base + 2], buffer[base + 3])


## Ouverture de la coupure, troisième valeur libre des shaders de câble.
func set_opening(index: int, opening: float) -> void:
	buffer[index * STRIDE + CUSTOM_OFFSET + 2] = opening


## Envoie les copies à la carte graphique.
func commit() -> void:
	if multimesh.instance_count != count:
		multimesh.instance_count = count
	if count > 0:
		multimesh.buffer = buffer
