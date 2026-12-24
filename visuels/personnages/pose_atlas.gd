class_name PoseAtlas
extends RefCounted
## Calcule une fois toutes les poses et les range dans une texture : la carte graphique anime ensuite les personnages
## seule, quel que soit leur nombre. Une ligne par image, deux pixels par membre (rotation, puis position et échelle).

const FRAMES: int = 96
const TEXELS_PER_PART: int = 2

## Gestes de coupe faits sur mesure, rangés après les autres : la pose suit la hauteur et la pente du vrai câble.
const FITTED_CUTS: int = 16
## Deux câbles plus proches que cela partagent le même geste : en mètres, puis en radians.
const FIT_STEP: Vector2 = Vector2(0.001, 0.01)

static var _texture: ImageTexture
static var _image: Image
# Hauteur, pente et sorte (1 = approche des lames) de chaque geste sur mesure, du plus ancien au plus récent.
static var _fits: Dictionary[Vector3, int] = {}


static func get_texture() -> ImageTexture:
	if _texture == null:
		_image = _bake()
		_texture = ImageTexture.create_from_image(_image)
	return _texture


## Numéro du geste de coupe pour un câble à cette hauteur et de cette pente (voir FigureClips.pose_cut), ou de l'approche qui le
## précède (pose_reach). Calculé au premier appel.
static func fit_cut(height: float, slope: float, is_reach: bool = false) -> int:
	var step: Vector2 = Vector2(height, slope).snapped(FIT_STEP)
	var fit: Vector3 = Vector3(step.x, step.y, float(is_reach))
	var clip: int = FigureClips.Clip.size() + _fits.size()
	if _fits.has(fit):
		clip = _fits[fit]
		_fits.erase(fit)
	else:
		if _fits.size() == FITTED_CUTS:
			var oldest: Vector3 = _fits.keys()[0]
			clip = _fits[oldest]
			_fits.erase(oldest)
		get_texture()
		var rows: PackedFloat32Array = []
		for frame: int in FRAMES:
			var phase: float = float(frame) / FRAMES
			_write_human(rows, FigureClips.pose_reach(phase, fit.x, fit.y) if is_reach else FigureClips.pose_cut(phase, fit.x, fit.y))
		var size: Vector2i = Vector2i(FigureRig.PART_COUNT * TEXELS_PER_PART, FRAMES)
		_image.blit_rect(Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBAF, rows.to_byte_array()),
				Rect2i(Vector2i.ZERO, size), Vector2i(0, clip * FRAMES))
		_texture.update(_image)
	_fits[fit] = clip
	return clip


static func _bake() -> Image:
	var data: PackedFloat32Array = []
	var parts: Array[Transform3D] = []
	parts.resize(FigureRig.PART_COUNT)
	for clip: FigureClips.Clip in FigureClips.Clip.values():
		parts.fill(Transform3D.IDENTITY)
		for frame: int in FRAMES:
			var phase: float = float(frame) / FRAMES
			if FigureClips.is_robot(clip):
				FigureClips.pose_robot(clip, phase, parts)
				_write(data, parts, Vector3.ONE)
			else:
				_write_human(data, FigureClips.pose_human(clip, phase))
	var rows: int = (FigureClips.Clip.size() + FITTED_CUTS) * FRAMES
	data.resize(rows * FigureRig.PART_COUNT * TEXELS_PER_PART * 4)
	return Image.create_from_data(FigureRig.PART_COUNT * TEXELS_PER_PART, rows, false, Image.FORMAT_RGBAF, data.to_byte_array())


static func _write_human(data: PackedFloat32Array, pose: FigurePose) -> void:
	var parts: Array[Transform3D] = []
	parts.resize(FigureRig.PART_COUNT)
	FigureRig.solve(pose, parts)
	# Les modèles ont les bras écartés, les poses partent de bras verticaux.
	for part: int in FigureRig.PART_COUNT:
		parts[part].basis = parts[part].basis * FigureRig.get_rest_turn(part).inverse()
	_write(data, parts, Vector3(pose.tool_a_scale, pose.tool_b_scale, pose.tool_a_scale))


# Une ligne de la texture. `tools` : échelle des trois outils, nulle s'ils sont rangés.
static func _write(data: PackedFloat32Array, parts: Array[Transform3D], tools: Vector3) -> void:
	for part: int in FigureRig.PART_COUNT:
		var turn: Quaternion = parts[part].basis.get_rotation_quaternion()
		var place: Vector3 = parts[part].origin
		var size: float = 1.0 if part < FigureRig.Part.TOOL_A or part > FigureRig.Part.TOOL_C else tools[part - FigureRig.Part.TOOL_A]
		data.append_array([turn.x, turn.y, turn.z, turn.w, place.x, place.y, place.z, size])
