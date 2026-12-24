class_name PoseAtlas
extends RefCounted
## Calcule une fois toutes les poses et les range dans une texture : la carte graphique anime ensuite les personnages
## seule, quel que soit leur nombre. Une ligne par image, deux pixels par membre (rotation, puis position et échelle).

const FRAMES: int = 96
const TEXELS_PER_PART: int = 2

static var _texture: ImageTexture


static func get_texture() -> ImageTexture:
	if _texture == null:
		_texture = ImageTexture.create_from_image(_bake())
	return _texture


static func _bake() -> Image:
	var data: PackedFloat32Array = []
	var clips: Array = FigureClips.Clip.values()
	data.resize(clips.size() * FRAMES * FigureRig.PART_COUNT * TEXELS_PER_PART * 4)
	var parts: Array[Transform3D] = []
	parts.resize(FigureRig.PART_COUNT)
	# Les modèles ont les bras écartés, les poses partent de bras verticaux.
	var unrest: Array[Basis] = []
	for part: int in FigureRig.PART_COUNT:
		unrest.append(FigureRig.get_rest_turn(part).inverse())
	var index: int = 0
	for clip: FigureClips.Clip in clips:
		parts.fill(Transform3D.IDENTITY)
		for frame: int in FRAMES:
			var scales: Vector3 = Vector3.ONE
			var is_human: bool = not FigureClips.is_robot(clip)
			var phase: float = float(frame) / FRAMES
			if not is_human:
				FigureClips.pose_robot(clip, phase, parts)
			else:
				var pose: FigurePose = FigureClips.pose_human(clip, phase)
				FigureRig.solve(pose, parts)
				scales = Vector3(pose.tool_a_scale, pose.tool_b_scale, pose.tool_a_scale)
			for part: int in FigureRig.PART_COUNT:
				var turn: Quaternion = (parts[part].basis * unrest[part] if is_human else parts[part].basis).get_rotation_quaternion()
				var place: Vector3 = parts[part].origin
				data[index] = turn.x
				data[index + 1] = turn.y
				data[index + 2] = turn.z
				data[index + 3] = turn.w
				data[index + 4] = place.x
				data[index + 5] = place.y
				data[index + 6] = place.z
				data[index + 7] = 1.0 if part < FigureRig.Part.TOOL_A or part > FigureRig.Part.TOOL_C else scales[part - FigureRig.Part.TOOL_A]
				index += 8
	return Image.create_from_data(FigureRig.PART_COUNT * TEXELS_PER_PART, clips.size() * FRAMES, false,
			Image.FORMAT_RGBAF, data.to_byte_array())
