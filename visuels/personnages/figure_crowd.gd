class_name FigureCrowd
extends MultiMeshInstance3D
## Tous les personnages d'un même modèle, sans un nœud par personnage.
##
## Un personnage lointain est dessiné avec un maillage allégé, choisi pour que l'écart reste sous le pixel (FigureLods).
## Ce nœud ne dessine que les ombres, avec le maillage allégé ; ses enfants dessinent les personnages, un par finesse.
## Rien n'est envoyé à la carte graphique tant qu'aucun ne change de mouvement et que la caméra reste en place.

const SHADER: Shader = preload("res://visuels/personnages/personnage.gdshader")
## Comme dans personnage.gdshader. FigureClips.Clip et PoseAtlas.FITTED_CLIPS doivent y tenir ensemble.
const CLIP_BASE: int = 64
## 12 valeurs de position, 4 de couleur, 4 libres : l'ordre de MultiMesh.buffer.
const STRIDE: int = 20
const COLOR_AT: int = 12
const CUSTOM_AT: int = 16
const FIRST_CAPACITY: int = 16
## Âge donné à un nouveau venu : son fondu est déjà fini.
const SETTLED_AGE: float = 10.0
## Déplacement de la caméra à partir duquel les finesses sont revues, en mètres.
const REVIEW_DISTANCE: float = 1.0

var clock: float = 0.0

var _material: ShaderMaterial
var _buffer: PackedFloat32Array = []
var _free: Array[int] = []
var _changed: bool = false
## Une copie par finesse, de la plus fine à la plus légère.
var _tiers: Array[MultiMeshInstance3D] = []
## Distance à partir de laquelle chaque finesse suffit.
var _tier_distances: PackedFloat32Array = []
var _eye: Vector3 = Vector3.INF
## Places déjà utilisées : au-delà, rien n'est envoyé.
var _used: int = 0


func _init(model_id: StringName, joints: Array[Vector3], area: AABB) -> void:
	var lods: FigureLods = FigureLods.get_for(model_id)
	multimesh = _make_multimesh(lods.shadow, area)
	custom_aabb = area
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_material = FactoryMaterials.make(SHADER)
	_material.set_shader_parameter("signal_color", FactoryMaterials.AI_SIGNAL)
	_material.set_shader_parameter("poses", PoseAtlas.get_texture())
	_material.set_shader_parameter("frames", PoseAtlas.FRAMES)
	_material.set_shader_parameter("joints", PackedVector3Array(joints))
	material_override = _material
	_tier_distances = lods.distances
	for mesh: Mesh in lods.meshes:
		var tier: MultiMeshInstance3D = MultiMeshInstance3D.new()
		tier.multimesh = _make_multimesh(mesh, area)
		tier.custom_aabb = area
		tier.material_override = _material
		tier.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(tier)
		_tiers.append(tier)


## Réserve une place. `tint` : nuance du vêtement, de 0 à 1.
func add(clip: FigureClips.Clip, phase: float, rate: float, tint: float) -> int:
	if _free.is_empty():
		_grow()
	var slot: int = _free.pop_back()
	_used = maxi(_used, slot + 1)
	var at: int = slot * STRIDE
	_buffer[at + COLOR_AT + 1] = tint
	_buffer[at + COLOR_AT + 2] = 1.0
	_buffer[at + COLOR_AT + 3] = 1.0
	_write_clip(at, clip, clip, clock - SETTLED_AGE, phase + SETTLED_AGE * rate, rate)
	return slot


## Rend la place : le personnage disparaît.
func remove(slot: int) -> void:
	for i: int in STRIDE:
		_buffer[slot * STRIDE + i] = 0.0
	_free.append(slot)
	_changed = true


func place(slot: int, transform_3d: Transform3D) -> void:
	var at: int = slot * STRIDE
	for row: int in 3:
		_buffer[at] = transform_3d.basis.x[row]
		_buffer[at + 1] = transform_3d.basis.y[row]
		_buffer[at + 2] = transform_3d.basis.z[row]
		_buffer[at + 3] = transform_3d.origin[row]
		at += 4
	_changed = true


## Passe à un autre mouvement en fondu. Le même mouvement garde sa phase et change seulement de vitesse.
func play(slot: int, clip: FigureClips.Clip, phase: float, rate: float) -> void:
	var at: int = slot * STRIDE
	var current: FigureClips.Clip = get_clip(slot)
	if current == clip:
		if not is_equal_approx(_buffer[at + CUSTOM_AT + 3], rate):
			# Heure et phase reculent ensemble : un fondu en cours ne repart pas.
			var now: float = get_phase(slot)
			_buffer[at + CUSTOM_AT + 2] = now - (clock - _buffer[at + CUSTOM_AT + 1]) * rate
			_buffer[at + CUSTOM_AT + 3] = rate
			_changed = true
		return
	_buffer[at + COLOR_AT] = get_phase(slot)
	_write_clip(at, current, clip, clock, phase, rate)


## Impose la phase, pour une marche ou un geste calé sur la simulation.
func set_phase(slot: int, phase: float) -> void:
	_buffer[slot * STRIDE + CUSTOM_AT + 2] = phase
	_changed = true


func set_lamp(slot: int, level: float) -> void:
	var at: int = slot * STRIDE + COLOR_AT + 2
	if not is_equal_approx(_buffer[at], level):
		_buffer[at] = level
		_changed = true


func get_clip(slot: int) -> FigureClips.Clip:
	return int(_buffer[slot * STRIDE + CUSTOM_AT]) % CLIP_BASE as FigureClips.Clip


func get_phase(slot: int) -> float:
	var at: int = slot * STRIDE + CUSTOM_AT
	return fposmod(_buffer[at + 2] + (clock - _buffer[at + 1]) * _buffer[at + 3], 1.0)


func get_count() -> int:
	return _buffer.size() / STRIDE - _free.size()


## À appeler à chaque image, après les changements. `game_time` : secondes de jeu.
func commit(game_time: float) -> void:
	clock = game_time
	visible = get_count() > 0
	if not visible:
		return
	_material.set_shader_parameter("clock", clock)
	var eye: Vector3 = _find_eye()
	if _changed or eye.distance_to(_eye) > REVIEW_DISTANCE:
		_changed = false
		_eye = eye
		multimesh.buffer = _buffer
		multimesh.visible_instance_count = _used
		_share_out()


## Personnages dessinés avec chaque finesse, de la plus fine à la plus légère.
func count_by_tier() -> Array[int]:
	var counts: Array[int] = []
	for tier: MultiMeshInstance3D in _tiers:
		counts.append(tier.multimesh.visible_instance_count)
	return counts


func _find_eye() -> Vector3:
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	return camera.global_position if camera != null else Vector3.ZERO


# Range chaque personnage dans la finesse qui suffit à sa distance.
func _share_out() -> void:
	var shares: Array[PackedFloat32Array] = []
	shares.resize(_tiers.size())
	for slot: int in _used:
		var at: int = slot * STRIDE
		# Place libre, à l'échelle zéro.
		if _buffer[at + 5] == 0.0:
			continue
		var distance: float = _eye.distance_to(Vector3(_buffer[at + 3], _buffer[at + 7], _buffer[at + 11]))
		var tier: int = _tiers.size() - 1
		while tier > 0 and distance < _tier_distances[tier]:
			tier -= 1
		shares[tier].append_array(_buffer.slice(at, at + STRIDE))
	for tier: int in _tiers.size():
		var crowd: MultiMesh = _tiers[tier].multimesh
		var count: int = shares[tier].size() / STRIDE
		_tiers[tier].visible = count > 0
		crowd.visible_instance_count = count
		if count > 0:
			shares[tier].resize(_buffer.size())
			crowd.buffer = shares[tier]


func _make_multimesh(mesh: Mesh, area: AABB) -> MultiMesh:
	var copies: MultiMesh = MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_colors = true
	copies.use_custom_data = true
	copies.mesh = mesh
	copies.custom_aabb = area
	return copies


func _write_clip(at: int, from: FigureClips.Clip, to: FigureClips.Clip, time: float, phase: float, rate: float) -> void:
	_buffer[at + CUSTOM_AT] = from * CLIP_BASE + to
	_buffer[at + CUSTOM_AT + 1] = time
	_buffer[at + CUSTOM_AT + 2] = phase
	_buffer[at + CUSTOM_AT + 3] = rate
	_changed = true


# Une place libre est à l'échelle zéro : invisible, sans autre réglage.
func _grow() -> void:
	var first: int = _buffer.size() / STRIDE
	var capacity: int = maxi(first * 2, FIRST_CAPACITY)
	_buffer.resize(capacity * STRIDE)
	for slot: int in range(capacity - 1, first - 1, -1):
		_free.append(slot)
	multimesh.instance_count = capacity
	for tier: MultiMeshInstance3D in _tiers:
		tier.multimesh.instance_count = capacity
	_changed = true
