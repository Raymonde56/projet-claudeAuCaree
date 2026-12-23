class_name RadialMenu
extends Control
## Menu circulaire de construction. Maintenir la touche, viser, relâcher ; ou un appui bref, puis un clic.
## Tant qu'il est ouvert, il garde les clics pour lui : rien ne se construit dessous.

signal tool_chosen(type_id: StringName)

const OPEN_ACTION: StringName = &"build_menu"
## Ordre fixe, dans le sens horaire depuis le haut : production, réseau, logique.
const FAMILIES: Dictionary[String, Array] = {
	"production": [&"extractor", &"smelter", &"conveyor", &"drill", &"assembler", &"workshop"],
	"réseau": [&"cable", &"relay", &"generator", &"floodlight", &"pylon"],
	"logique": [&"merger_2", &"gate", &"counter", &"timer"],
}
## Case « Aiguillage » : elle prend la première pièce, et sa touche passe à la suivante. Provisoire (Issue #62).
const SWITCHES: Array[StringName] = [
	&"merger_2", &"merger_3", &"splitter_2", &"splitter_3",
	&"sort_merger_2", &"sort_merger_3", &"sort_splitter_2", &"sort_splitter_3",
]
const SWITCHES_TEXT: String = "Fusionneurs, répartiteurs, trieurs. %s : pièce suivante."
const SIDE: float = 580.0
const INNER_RADIUS: float = 96.0
const OUTER_RADIUS: float = 222.0
const HUB_RADIUS: float = 87.0
const SLIDE: float = 9.0
const ICON_SIDE: float = 74.0
const ICON_RADIUS: float = 164.0
## Prix et touche sous l'icône.
const CAPTION_DROP: float = 48.0
const DETAIL_WIDTH: float = 460.0
const DETAIL_HEIGHT: float = 44.0
const SCREEN_MARGIN: float = 14.0
## En dessous, l'appui est bref : le menu reste ouvert.
const HOLD_SECONDS: float = 0.22
const OPEN_SECONDS: float = 0.15
const START_SCALE: float = 0.86
const LIFT_SPEED: float = 22.0
const POOR_ALPHA: float = 0.42

const PLATE: Color = Color("2c3236")
const RAISED: Color = Color("4a5355")

var current_tool: StringName = &""

var _tools: Array[StringName] = []
var _families: Array[String] = []
var _keys: Array[String] = []
var _icons: Array[Texture2D] = []
var _catalog: FactoryCatalog
var _layout: RadialLayout
var _wheel: ColorRect = ColorRect.new()
var _face: Control = Control.new()
var _detail: Label
var _detail_panel: PanelContainer
var _material: ShaderMaterial = ShaderMaterial.new()
var _lift: PackedFloat32Array = []
var _locked: Dictionary[StringName, bool] = {}
var _credits: int = 0
var _hovered: int = RadialLayout.NONE
var _held_seconds: float = 0.0
var _is_held: bool = false
var _opening: float = 0.0


func setup(catalog: FactoryCatalog, build_actions: Dictionary[StringName, StringName]) -> void:
	_catalog = catalog
	var starts: PackedFloat32Array = []
	for family: String in FAMILIES:
		for type_id: StringName in FAMILIES[family]:
			starts.append(1.0 if type_id == FAMILIES[family][0] else 0.0)
			_tools.append(type_id)
			_families.append(family)
			_icons.append(UiPalette.get_icon(type_id))
			_keys.append(UiTexts.get_key(build_actions[type_id]))
	_layout = RadialLayout.new(_tools.size())
	_lift.resize(_tools.size())
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_wheel(starts)
	hide()


func is_open() -> bool:
	return visible


## `point` : centre voulu, ramené dans l'écran.
func open(point: Vector2) -> void:
	if visible:
		return
	var half: Vector2 = Vector2.ONE * (OUTER_RADIUS + SLIDE + SCREEN_MARGIN)
	var low: Vector2 = half
	var high: Vector2 = get_viewport_rect().size - half - Vector2(0.0, DETAIL_HEIGHT + SCREEN_MARGIN)
	position = point.clamp(low, high)
	# Près d'un bord, la couronne se décale : la souris la suit, sinon une case serait déjà visée.
	if not position.is_equal_approx(point):
		get_viewport().warp_mouse(get_viewport().get_screen_transform() * position)
	_hovered = RadialLayout.NONE
	_held_seconds = 0.0
	_is_held = true
	_opening = 0.0
	_lift.fill(0.0)
	_animate(0.0)
	show()


func close() -> void:
	hide()
	_is_held = false


## À appeler à chaque image : prix payables et bâtiments débloqués.
func show_state(credits: int, locked: Dictionary[StringName, bool]) -> void:
	_credits = credits
	_locked = locked


func get_hovered_tool() -> StringName:
	return &"" if _hovered == RadialLayout.NONE else _tools[_hovered]


## Vise la case sous ce décalage depuis le centre.
func aim(offset: Vector2) -> void:
	_hovered = _layout.get_sector(offset)


## Prend la case visée et ferme. Une case verrouillée laisse le menu ouvert.
func confirm() -> void:
	var type_id: StringName = get_hovered_tool()
	if _locked.has(type_id):
		return
	close()
	# Choisir l'outil déjà en main le rangerait.
	if type_id != &"" and type_id != current_tool:
		tool_chosen.emit(type_id)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseMotion:
		aim(get_global_mouse_position() - position)
	elif event is InputEventMouseButton:
		# Au relâchement : le bouton encore enfoncé tracerait des convoyeurs dès la fermeture.
		if event.is_action_released("build_place"):
			confirm()
		elif event.is_action_released("build_remove"):
			close()
	elif event.is_action_pressed("cancel_tool"):
		close()
	elif event.is_action_pressed(OPEN_ACTION):
		if not event.is_echo():
			close()
	elif event.is_action_released(OPEN_ACTION):
		_release()
	else:
		return
	get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	# Une touche relâchée hors de la fenêtre n'arrive jamais jusqu'ici.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and visible:
		close()


func _release() -> void:
	if not _is_held:
		return
	_is_held = false
	if _hovered != RadialLayout.NONE:
		if _locked.has(_tools[_hovered]):
			close()
		else:
			confirm()
	elif _held_seconds >= HOLD_SECONDS:
		close()


func _process(delta: float) -> void:
	if not visible:
		return
	_held_seconds += delta
	_opening = minf(_opening + delta / OPEN_SECONDS, 1.0)
	_animate(delta)


func _animate(delta: float) -> void:
	var eased: float = ease(_opening, 0.35)
	scale = Vector2.ONE * lerpf(START_SCALE, 1.0, eased)
	modulate.a = eased
	var locked: PackedFloat32Array = []
	for i: int in _tools.size():
		_lift[i] = lerpf(1.0 if i == _hovered else 0.0, _lift[i], exp(-LIFT_SPEED * delta))
		locked.append(1.0 if _locked.has(_tools[i]) else 0.0)
	_material.set_shader_parameter("lift", _lift)
	_material.set_shader_parameter("locked", locked)
	_detail_panel.visible = _hovered != RadialLayout.NONE
	if _detail_panel.visible:
		var is_locked: bool = _locked.has(_tools[_hovered])
		_detail.text = "Un prochain objectif le débloquera." if is_locked else _describe(_hovered)
	_face.queue_redraw()


func _describe(index: int) -> String:
	return SWITCHES_TEXT % _keys[index] if _tools[index] == SWITCHES[0] else UiTexts.DESCRIPTIONS[_tools[index]]


func _build_wheel(starts: PackedFloat32Array) -> void:
	_material.shader = preload("res://ui/menu_circulaire/radial_menu.gdshader")
	_material.set_shader_parameter("sector_count", _tools.size())
	_material.set_shader_parameter("side", SIDE)
	_material.set_shader_parameter("inner_radius", INNER_RADIUS)
	_material.set_shader_parameter("outer_radius", OUTER_RADIUS)
	_material.set_shader_parameter("hub_radius", HUB_RADIUS)
	_material.set_shader_parameter("slide", SLIDE)
	_material.set_shader_parameter("family_starts", starts)
	_material.set_shader_parameter("plate_color", PLATE)
	_material.set_shader_parameter("raised_color", RAISED)
	_material.set_shader_parameter("shadow_color", UiPalette.SHADOW)
	_material.set_shader_parameter("steel_color", UiPalette.STEEL)
	_material.set_shader_parameter("signal_color", UiPalette.AI_SIGNAL)
	_material.set_shader_parameter("wear_noise", FactoryMaterials.NOISE)
	_wheel.material = _material
	_wheel.size = Vector2.ONE * SIDE
	_wheel.position = -_wheel.size / 2.0
	_wheel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_wheel)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_face.draw.connect(_draw_face)
	add_child(_face)
	_detail_panel = UiPalette.make_panel(UiPalette.make_plate())
	_detail_panel.size = Vector2(DETAIL_WIDTH, DETAIL_HEIGHT)
	_detail_panel.position = Vector2(-DETAIL_WIDTH / 2.0, OUTER_RADIUS + SLIDE + SCREEN_MARGIN)
	add_child(_detail_panel)
	_detail = UiPalette.add_label(_detail_panel, "", 18, UiPalette.AI_SIGNAL)
	_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _draw_face() -> void:
	for i: int in _tools.size():
		var center: Vector2 = _layout.get_direction(i) * (ICON_RADIUS + _lift[i] * SLIDE)
		if _locked.has(_tools[i]):
			_draw_padlock(center)
			continue
		var can_pay: bool = _get_cost(i) <= _credits
		var icon: Rect2 = Rect2(center - Vector2(ICON_SIDE / 2.0, ICON_SIDE / 2.0 + 10.0), Vector2.ONE * ICON_SIDE)
		_face.draw_texture_rect(_icons[i], icon, false, Color(1, 1, 1, 1.0 if can_pay else POOR_ALPHA))
		_draw_caption(i, center + Vector2(0.0, CAPTION_DROP - 4.0), can_pay)
	_draw_hub()


# Prix au centre, touche directe en petit devant lui.
func _draw_caption(index: int, place: Vector2, can_pay: bool) -> void:
	var cost: int = _get_cost(index)
	var price: String = str(cost) if cost > 0 else "gratuit"
	var color: Color = UiPalette.AI_SIGNAL if can_pay else UiPalette.SODIUM
	var width: float = _draw_centered(UiPalette.TITLE_FONT, price, place, 21, color)
	# Barré : trop cher, même sans voir la couleur.
	if not can_pay:
		_face.draw_line(place + Vector2(-width / 2.0 - 3.0, -7.0), place + Vector2(width / 2.0 + 3.0, -7.0), color, 2.0, true)
	if _tools[index] == current_tool:
		_face.draw_rect(Rect2(place.x - 14.0, place.y + 5.0, 28.0, 3.0), UiPalette.AI_SIGNAL)


func _draw_hub() -> void:
	var font: Font = get_theme_default_font()
	if _hovered == RadialLayout.NONE:
		_draw_centered(UiPalette.TITLE_FONT, "CONSTRUIRE", Vector2(0, 2), 27, UiPalette.AI_SIGNAL)
		_draw_centered(font, "%s crédits" % UiTexts.format_number(_credits), Vector2(0, 26), 16, UiPalette.FOG)
		return
	_draw_centered(font, _families[_hovered], Vector2(0, -28), 16, UiPalette.FOG)
	if _locked.has(_tools[_hovered]):
		_draw_centered(UiPalette.TITLE_FONT, "VERROUILLÉ", Vector2(0, 4), 27, UiPalette.FOG)
		return
	_draw_centered(UiPalette.TITLE_FONT, UiTexts.NAMES[_tools[_hovered]].to_upper(), Vector2(0, 4), 29, UiPalette.AI_SIGNAL)
	var missing: int = _get_cost(_hovered) - _credits
	if missing > 0:
		_draw_centered(font, "il manque %d" % missing, Vector2(0, 28), 17, UiPalette.SODIUM)
	else:
		_draw_centered(font, "touche %s" % _keys[_hovered], Vector2(0, 28), 16, UiPalette.FOG)


func _draw_padlock(center: Vector2) -> void:
	var color: Color = Color(UiPalette.FOG, 0.55)
	_face.draw_arc(center + Vector2(0, -5), 9.0, PI, TAU, 16, color, 3.5, true)
	_face.draw_rect(Rect2(center + Vector2(-13, -4), Vector2(26, 20)), color)
	_face.draw_rect(Rect2(center + Vector2(-1.5, 2), Vector2(3, 8)), PLATE)


# `place` : milieu de la ligne de base. Renvoie la largeur du texte.
func _draw_centered(font: Font, text: String, place: Vector2, font_size: int, color: Color) -> float:
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	_face.draw_string(font, place - Vector2(width / 2.0, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
	return width


func _get_cost(index: int) -> int:
	return _catalog.types[_tools[index]].cost if _catalog.types.has(_tools[index]) else 0
