extends Node3D
## Montre le geste proposé par BuildGuide : formes claires à l'endroit où poser, ou marque sur la pièce à viser.

## L'usine change au rythme de la simulation : inutile de chercher à chaque image.
const SEARCH_SECONDS: float = 0.2
const PULSE_SECONDS: float = 1.6
const FAINTEST: float = 0.28
const BRIGHTEST: float = 0.6
const FRAME_SIZE: float = 1.06
const FRAME_WIDTH: float = 0.09
const FRAME_HEIGHT: float = 0.04
const POINTER_RADIUS: float = 0.38
const POINTER_LENGTH: float = 0.7
const POINTER_SIDES: int = 12
const POINTER_HEIGHT: float = 1.95
const POINTER_SWING: float = 0.25
## Liseré sombre des repères : le blanc seul se perd sur le béton clair.
const OUTLINE_WIDTH: float = 0.07

## Consigne du moment, ou vide.
var text: String = ""

var _guide: BuildGuide
var _view: MachinesView
var _step: GuideStep = null
var _shown: Dictionary[Vector2i, Node3D] = {}
var _pointer: MeshInstance3D = null
## Formes à construire : translucides, elles battent.
var _material: StandardMaterial3D = StandardMaterial3D.new()
## Cadre et pointe : opaques et cerclés de sombre.
var _marker_material: StandardMaterial3D = StandardMaterial3D.new()
var _search_left: float = 0.0
var _time: float = 0.0
var _is_enabled: bool = PlayerOptions.shows_guide()


func setup(guide: BuildGuide, view: MachinesView) -> void:
	_guide = guide
	_view = view
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.albedo_color = ProtoUi.AI_SIGNAL
	_marker_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_marker_material.albedo_color = ProtoUi.AI_SIGNAL
	var outline: StandardMaterial3D = StandardMaterial3D.new()
	outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outline.albedo_color = ProtoUi.SHADOW
	outline.cull_mode = BaseMaterial3D.CULL_FRONT
	outline.grow = true
	outline.grow_amount = OUTLINE_WIDTH
	_marker_material.next_pass = outline
	for error: String in guide.errors:
		push_error("Guide : %s" % error)


func set_enabled(enabled: bool) -> void:
	_is_enabled = enabled
	_search_left = 0.0


## `hovered` : cellule où la personne essaie une pièce ; l'aperçu y remplace la forme claire.
func refresh(delta: float, hovered: Vector2i) -> void:
	_search_left -= delta
	if _search_left <= 0.0:
		_search_left = SEARCH_SECONDS
		_show_step(_guide.get_step() if _is_enabled else null)
	_time = fmod(_time + delta, PULSE_SECONDS)
	var wave: float = 0.5 - 0.5 * cos(TAU * _time / PULSE_SECONDS)
	_material.albedo_color.a = lerpf(FAINTEST, BRIGHTEST, wave)
	for cell: Vector2i in _shown:
		_shown[cell].visible = cell != hovered or _step.type_id == &""
	if _pointer != null:
		_pointer.position.y = POINTER_HEIGHT + POINTER_SWING * wave


func _show_step(step: GuideStep) -> void:
	text = "" if step == null else _format(step)
	if _is_same(step):
		return
	_step = step
	for node: Node3D in _shown.values():
		node.queue_free()
	_shown.clear()
	if _pointer != null:
		_pointer.queue_free()
		_pointer = null
	if step == null or step.cells.is_empty():
		return
	for i: int in step.cells.size():
		var cell: Vector2i = step.cells[i]
		var node: Node3D = _make_frame(step.id == GuideStep.TURN) if step.type_id == &"" else _view.make_ghost(step.type_id, _material)
		if step.type_id != &"" and step.cells.size() == 1:
			node.add_child(_make_frame(false))
		node.position = Vector3(cell.x, 0.0, cell.y)
		node.rotation.y = -PI / 2.0 * step.turns[i]
		add_child(node)
		_shown[cell] = node
	_pointer = _make_pointer()
	_pointer.position = Vector3(step.cells[0].x, POINTER_HEIGHT, step.cells[0].y)


func _is_same(step: GuideStep) -> bool:
	if step == null or _step == null:
		return step == _step
	return step.id == _step.id and step.cells == _step.cells and step.turns == _step.turns


func _format(step: GuideStep) -> String:
	return _guide.get_text(step).format({
		"build_key": UiTexts.get_key(&"build_menu"), "relay_key": UiTexts.get_key(&"build_relay"),
		"extractor_key": UiTexts.get_key(&"build_extractor"), "conveyor_key": UiTexts.get_key(&"build_conveyor"),
		"smelter_key": UiTexts.get_key(&"build_smelter"), "rotate_key": UiTexts.get_key(&"build_rotate"),
		"demolish_key": UiTexts.get_key(RadialMenu.DEMOLISH), "robot_key": UiTexts.get_key(&"toggle_operator"), "price": step.price,
	})


# Cadre au sol autour d'une pièce. `has_arrow` : montre aussi le sens voulu.
func _make_frame(has_arrow: bool) -> Node3D:
	var frame: Node3D = Node3D.new()
	for side: float in [-0.5, 0.5]:
		for is_along: bool in [true, false]:
			var bar: BoxMesh = BoxMesh.new()
			bar.size = Vector3(FRAME_SIZE, FRAME_HEIGHT, FRAME_WIDTH) if is_along else Vector3(FRAME_WIDTH, FRAME_HEIGHT, FRAME_SIZE)
			var offset: float = side * FRAME_SIZE
			_add_mesh(frame, bar).position = Vector3(0.0, FRAME_HEIGHT, offset) if is_along else Vector3(offset, FRAME_HEIGHT, 0.0)
	if has_arrow:
		var arrow: MeshInstance3D = _view.make_arrow()
		arrow.material_override = _marker_material
		frame.add_child(arrow)
	return frame


# Pointe vers le bas, au-dessus de la première cellule : visible de loin et de tous les côtés.
func _make_pointer() -> MeshInstance3D:
	var cone: CylinderMesh = CylinderMesh.new()
	cone.top_radius = POINTER_RADIUS
	cone.bottom_radius = 0.0
	cone.height = POINTER_LENGTH
	cone.radial_segments = POINTER_SIDES
	return _add_mesh(self, cone)


func _add_mesh(parent: Node3D, mesh: Mesh) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _marker_material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance
