extends Node
## Photographie les modèles du jeu pour en faire les icônes de ui/icones/. À relancer quand un modèle change :
##   godot --path . res://ui/outils/render_icons.tscn

const FOLDER: String = "res://ui/icones"
const SIZE: int = 192
## Rendu plus grand puis réduit : contours nets sans dépendre du lissage du moteur.
const OVERSAMPLE: int = 4
const PADDING: float = 1.06
const VIEW_ANGLES: Vector2 = Vector2(-32.0, 38.0)
const SETTLE_FRAMES: int = 6
const CABLE: StringName = &"cable"
const SUBJECTS: Array[StringName] = [
	&"extractor", &"smelter", &"conveyor", &"gate", &"relay", &"generator", CABLE, &"floodlight", &"counter", &"timer",
	&"plate", &"worker", &"robot", &"merger_2", &"merger_3", &"splitter_2", &"splitter_3",
	&"sort_merger_2", &"sort_merger_3", &"sort_splitter_2", &"sort_splitter_3",
	&"drill", &"assembler", &"workshop", &"pylon", &"mast",
	&"metal", &"silicon", &"circuit", &"module", &"wire_mill", &"winder", &"arm_line", &"dock", &"station", &"wire", &"motor", &"arm",
	&"sand_pit", &"glass_furnace", &"sand", &"glass", SortSigns.REST, SortSigns.CLOSED,
]
## Ressources posées sur les flèches d'un trieur, une par côté trié.
const SORTED_SAMPLES: Array[StringName] = [&"metal", &"silicon", &"circuit"]
const SAMPLE_DISTANCE: float = 0.4
const SAMPLE_SIZE: float = 1.25
## Tourne les signes d'un trieur face à la caméra : une croix, et trois points à l'horizontale.
const SIGN_TURN: float = 128.0
const SORT_PREFIX: String = "sort_"
## Aiguille de la porte, montrée déviée.
const GATE_ARM_HEIGHT: float = 0.424
const GATE_ARM_TURN: float = -45.0
## Entrées des fusionneurs, sorties des répartiteurs (côtés de JunctionMesh).
const MERGER_INPUTS: Dictionary[StringName, Array] = {
	&"merger_2": [JunctionMesh.LEFT, JunctionMesh.RIGHT],
	&"merger_3": [JunctionMesh.BACK, JunctionMesh.LEFT, JunctionMesh.RIGHT],
}
const SPLITTER_OUTPUTS: Dictionary[StringName, Array] = {
	&"splitter_2": [JunctionMesh.LEFT, JunctionMesh.RIGHT],
	&"splitter_3": [JunctionMesh.FRONT, JunctionMesh.LEFT, JunctionMesh.RIGHT],
}
## Métal posé sur le tapis, pour que le convoyeur se reconnaisse en petit.
const CARGO: Array[float] = [-0.27, 0.24]
## Bobine de câble : [rayon, hauteur] de chaque tour.
const COIL: Array[Vector2] = [
	Vector2(0.36, 0.07), Vector2(0.34, 0.18), Vector2(0.36, 0.29), Vector2(0.34, 0.4),
]
## Flèches posées sur les fusionneurs et les répartiteurs : en petit, seul le trajet se lit.
const FLOW_ANGLES: Vector2 = Vector2(-52.0, 38.0)
const FLOW_HEIGHT: float = 0.5
const FLOW_SIZE: Vector2 = Vector2(0.15, 0.06)
const FLOW_REACH: float = 0.5
const FLOW_HEAD: Vector2 = Vector2(0.4, 0.26)
const ICON_RUBBER: Color = Color("6b706d")
const WORKER: StringName = &"worker"
## Part du chemin entre les bras écartés du modèle et les bras le long du corps.
const ARMS_DOWN: float = 0.8
const CABLE_RADIUS: float = 0.06

var _viewport: SubViewport
var _material: ShaderMaterial


func _ready() -> void:
	_material = FactoryMaterials.make_object_material()
	# Tenus par l'IA : peinture propre et lampes blanches.
	var held: Image = Image.create_empty(1, 1, false, Image.FORMAT_RF)
	held.fill(Color.WHITE)
	_material.set_shader_parameter("control_map", ImageTexture.create_from_image(held))
	_lighten_rubber()
	_build_studio()
	for subject: StringName in SUBJECTS:
		await _shoot(subject)
	get_tree().quit()


# Le caoutchouc du jeu disparaîtrait sur les plaques sombres de l'interface.
func _lighten_rubber() -> void:
	var colors: PackedColorArray = _material.get_shader_parameter("clean_colors")
	colors[FactoryMaterials.Id.RUBBER] = ICON_RUBBER
	_material.set_shader_parameter("clean_colors", colors)


func _build_studio() -> void:
	_viewport = SubViewport.new()
	_viewport.size = Vector2i.ONE * SIZE * OVERSAMPLE
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("b9bdb8")
	world.environment.ambient_light_energy = 0.55
	world.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment.tonemap_white = 4.0
	_viewport.add_child(world)
	_add_sun(Vector3(-48.0, -30.0, 0.0), Color("f2f5ee"), 1.5)
	_add_sun(Vector3(-15.0, 140.0, 0.0), Color("e8f1ea"), 0.9)


func _add_sun(angles: Vector3, color: Color, energy: float) -> void:
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = angles
	sun.light_color = color
	sun.light_energy = energy
	_viewport.add_child(sun)


func _shoot(subject: StringName) -> void:
	var model: Node3D = _make_subject(subject)
	_viewport.add_child(model)
	var camera: Camera3D = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var angles: Vector2 = FLOW_ANGLES if _is_junction(subject) or subject in [SortSigns.REST, SortSigns.CLOSED] else VIEW_ANGLES
	camera.rotation_degrees = Vector3(angles.x, angles.y, 0.0)
	_viewport.add_child(camera)
	_frame(camera, model)
	camera.current = true
	for i: int in SETTLE_FRAMES:
		await RenderingServer.frame_post_draw
	var picture: Image = _viewport.get_texture().get_image()
	picture.convert(Image.FORMAT_RGBA8)
	picture.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	picture.save_png(FOLDER.path_join("%s.png" % subject))
	model.free()
	camera.free()


func _make_subject(subject: StringName) -> Node3D:
	var root: Node3D = Node3D.new()
	if subject == CABLE:
		for turn: Vector2 in COIL:
			root.add_child(_make_coil_turn(turn.x, turn.y))
	if subject == WORKER:
		_add_part(root, _lower_arms(ModelLibrary.get_mesh(WORKER)))
	elif ModelLibrary.has_model(subject):
		root.add_child(ModelLibrary.instantiate(subject))
	if subject in [&"conveyor", &"gate"]:
		_add_part(root, ConveyorMesh.build(0, null, null))
	if subject == &"gate":
		var arm: Node3D = ModelLibrary.instantiate(&"gate_arm")
		arm.position.y = GATE_ARM_HEIGHT
		arm.rotation_degrees.y = GATE_ARM_TURN
		root.add_child(arm)
	if subject in [SortSigns.REST, SortSigns.CLOSED]:
		root.rotation_degrees.y = SIGN_TURN
	var piece: StringName = _get_plain_piece(subject)
	if MERGER_INPUTS.has(piece):
		var inputs: Array[int] = []
		inputs.assign(MERGER_INPUTS[piece])
		_add_part(root, JunctionMesh.build_merger(inputs, null, null))
		_add_flow(root, inputs, [JunctionMesh.FRONT])
		if piece != subject:
			_add_samples(root, inputs)
	if SPLITTER_OUTPUTS.has(piece):
		var outputs: Array[int] = []
		outputs.assign(SPLITTER_OUTPUTS[piece])
		_add_part(root, JunctionMesh.build_splitter(outputs, null, null))
		_add_part(root, JunctionMesh.build_wheels(null))
		_add_flow(root, [JunctionMesh.BACK], outputs)
		if piece != subject:
			_add_samples(root, outputs)
	if subject == &"conveyor":
		for place: float in CARGO:
			var ore: Node3D = ModelLibrary.instantiate(&"metal")
			ore.position = Vector3(place, ConveyorMesh.HEIGHT, 0.0)
			root.add_child(ore)
	for mesh: Node in root.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_override = _material
		(mesh as MeshInstance3D).set_instance_shader_parameter(&"power", 1.0)
		(mesh as MeshInstance3D).set_instance_shader_parameter(&"heat", 1.0)
	return root


static func _is_junction(subject: StringName) -> bool:
	return MERGER_INPUTS.has(_get_plain_piece(subject)) or SPLITTER_OUTPUTS.has(_get_plain_piece(subject))


# Un trieur a la forme de la pièce simple du même nom.
static func _get_plain_piece(subject: StringName) -> StringName:
	return StringName(String(subject).trim_prefix(SORT_PREFIX))


func _add_samples(root: Node3D, sides: Array[int]) -> void:
	for i: int in sides.size():
		var sample: Node3D = ModelLibrary.instantiate(SORTED_SAMPLES[i])
		var outward: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, -sides[i] * PI / 2.0)
		sample.position = outward * SAMPLE_DISTANCE + Vector3.UP * (FLOW_HEIGHT + FLOW_SIZE.y / 2.0)
		sample.scale = Vector3.ONE * SAMPLE_SIZE
		root.add_child(sample)


func _add_flow(root: Node3D, inputs: Array[int], outputs: Array[int]) -> void:
	var flow: SurfaceTool = SurfaceTool.new()
	for side: int in inputs + outputs:
		var turn: Basis = Basis(Vector3.UP, -side * PI / 2.0)
		# Le trait dépasse le centre d'une demi-largeur : les angles sont pleins.
		var shaft: BoxMesh = BoxMesh.new()
		var end: float = FLOW_REACH - (FLOW_HEAD.y if side in outputs else 0.0)
		var start: float = -FLOW_SIZE.x / 2.0
		shaft.size = Vector3(end - start, FLOW_SIZE.y, FLOW_SIZE.x)
		flow.append_from(shaft, 0, Transform3D(turn, turn * Vector3((start + end) / 2.0, FLOW_HEIGHT, 0.0)))
		if side in outputs:
			var head: PrismMesh = PrismMesh.new()
			head.size = Vector3(FLOW_HEAD.x, FLOW_HEAD.y, FLOW_SIZE.y)
			var lying: Basis = turn * Basis(Vector3.UP, -PI / 2.0) * Basis(Vector3.RIGHT, -PI / 2.0)
			flow.append_from(head, 0, Transform3D(lying, turn * Vector3(end + FLOW_HEAD.y / 2.0, FLOW_HEIGHT, 0.0)))
	var arrays: Array = flow.commit_to_arrays()
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	uvs.fill(FactoryMaterials.get_uv(FactoryMaterials.Id.ENAMEL))
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_add_part(root, mesh)


# Le modèle a les bras écartés : il les baisse pour la photo.
func _lower_arms(model: Mesh) -> ArrayMesh:
	var arrays: Array = model.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i: int in points.size():
		var share: float = arrays[Mesh.ARRAY_TEX_UV2][i].y
		var turn: Quaternion = Quaternion.IDENTITY
		var shoulder: Vector3 = Vector3.ZERO
		for owner_part: Vector2 in [Vector2(arrays[Mesh.ARRAY_TEX_UV][i].y, 1.0 - share), Vector2(arrays[Mesh.ARRAY_TEX_UV2][i].x, share)]:
			var rest: Basis = FigureRig.get_rest_turn(floori(owner_part.x))
			if rest.is_equal_approx(Basis.IDENTITY):
				continue
			shoulder = FigureRig.JOINTS[FigureRig.Part.ARM_L if rest.y.z > 0.0 else FigureRig.Part.ARM_R]
			turn = Quaternion.IDENTITY.slerp(rest.inverse().get_rotation_quaternion(), owner_part.y * ARMS_DOWN) * turn
		points[i] = shoulder + turn * (points[i] - shoulder)
		normals[i] = turn * normals[i]
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _add_part(root: Node3D, mesh: Mesh) -> void:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = mesh
	root.add_child(part)


func _make_coil_turn(radius: float, height: float) -> MeshInstance3D:
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = radius - CABLE_RADIUS
	torus.outer_radius = radius + CABLE_RADIUS
	var arrays: Array = torus.get_mesh_arrays()
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	uvs.fill(FactoryMaterials.get_uv(FactoryMaterials.Id.COPPER))
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.position.y = height
	return instance


# Cadre au plus juste, d'après les sommets vus par la caméra.
func _frame(camera: Camera3D, model: Node3D) -> void:
	var to_view: Transform3D = Transform3D(camera.basis.inverse(), Vector3.ZERO)
	var low: Vector3 = Vector3.INF
	var high: Vector3 = -Vector3.INF
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var instance: MeshInstance3D = node as MeshInstance3D
		for surface: int in instance.mesh.get_surface_count():
			for vertex: Vector3 in instance.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				var seen: Vector3 = to_view * (instance.global_transform * vertex)
				low = low.min(seen)
				high = high.max(seen)
	var center: Vector3 = (low + high) / 2.0
	camera.size = maxf(high.x - low.x, high.y - low.y) * PADDING
	camera.position = camera.basis * Vector3(center.x, center.y, high.z + 1.0)
