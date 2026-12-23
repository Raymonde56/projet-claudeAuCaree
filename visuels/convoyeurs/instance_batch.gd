class_name InstanceBatch
extends MultiMeshInstance3D
## Beaucoup de copies d'un même modèle, dessinées en un seul appel. Chaque copie est posée dans une cellule.

## 12 valeurs de position (3 lignes de 4), puis 4 valeurs libres pour le shader.
const STRIDE: int = 16
const CUSTOM_OFFSET: int = 12
const FIRST_CAPACITY: int = 256

var count: int = 0
var buffer: PackedFloat32Array = []

var _capacity: int = 0


func _init(mesh: Mesh, area: AABB) -> void:
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = mesh
	# Le shader déplace les copies : la zone entière sert de volume visible, sans recalcul.
	multimesh.custom_aabb = area
	custom_aabb = area


func clear() -> void:
	count = 0


## Ajoute une copie orientée vers `direction` et renvoie son numéro.
func add(cell: Vector2i, direction: Vector2i, custom: Vector4) -> int:
	if count == _capacity:
		_grow()
	var base: int = count * STRIDE
	buffer[base] = direction.x
	buffer[base + 2] = -direction.y
	buffer[base + 3] = cell.x
	buffer[base + 8] = direction.y
	buffer[base + 10] = direction.x
	buffer[base + 11] = cell.y
	buffer[base + 12] = custom.x
	buffer[base + 13] = custom.y
	buffer[base + 14] = custom.z
	buffer[base + 15] = custom.w
	count += 1
	return count - 1


func get_custom(index: int) -> Vector4:
	var base: int = index * STRIDE + CUSTOM_OFFSET
	return Vector4(buffer[base], buffer[base + 1], buffer[base + 2], buffer[base + 3])


func set_custom(index: int, x: float, y: float) -> void:
	var base: int = index * STRIDE + CUSTOM_OFFSET
	buffer[base] = x
	buffer[base + 1] = y


## Envoie les copies à la carte graphique.
func commit() -> void:
	if multimesh.instance_count != _capacity:
		multimesh.instance_count = _capacity
	if count > 0:
		multimesh.buffer = buffer
	multimesh.visible_instance_count = count


func _grow() -> void:
	var first: int = _capacity
	_capacity = maxi(_capacity * 2, FIRST_CAPACITY)
	buffer.resize(_capacity * STRIDE)
	# Valeurs communes à toutes les copies, écrites une seule fois : tout à zéro sauf l'axe vertical.
	for index: int in range(first * STRIDE, _capacity * STRIDE):
		buffer[index] = 1.0 if index % STRIDE == 5 else 0.0
