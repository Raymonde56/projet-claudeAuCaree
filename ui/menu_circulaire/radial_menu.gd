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
	"logique": [&"gate", &"counter", &"timer"],
}
## Case qui ouvre un second anneau : ses pièces, dans le sens horaire. Une pièce absente du catalogue
## n'est pas proposée ; s'il n'en reste qu'une, la case redevient une case ordinaire.
const GROUPS: Dictionary[StringName, Array] = {
	&"gate": [&"merger_2", &"splitter_2", &"sort_merger_2", &"sort_splitter_2", &"gate"],
}
const GROUP_NAMES: Dictionary[StringName, String] = {&"gate": "Aiguillage"}
const GROUP_ICONS: Dictionary[StringName, StringName] = {&"gate": &"splitter_3"}
const GROUP_DETAIL: String = "Avance vers l'extérieur pour choisir la pièce."
const SIDE: float = 860.0
const INNER_RADIUS: float = 118.0
const OUTER_RADIUS: float = 276.0
const HUB_RADIUS: float = 108.0
const SLIDE: float = 9.0
const ICON_SIDE: float = 68.0
const ICON_RADIUS: float = 204.0
## L'icône monte et le prix descend d'autant autour du milieu de la case.
const ICON_LIFT: float = 13.0
const CAPTION_DROP: float = 43.0
const CAPTION_SIZE: int = 21
const RING_INNER: float = 290.0
const RING_OUTER: float = 398.0
const RING_ICON_RADIUS: float = 346.0
const RING_ICON_SIDE: float = 60.0
const RING_NAME_DROP: float = 33.0
const RING_NAME_SIZE: int = 18
const RING_NAME_LEADING: float = 18.0
## Le second anneau reste ouvert un instant quand la souris coupe par une case voisine.
const RING_LINGER_SECONDS: float = 0.3
const RING_SPEED: float = 16.0
const HUB_TITLE_SIZE: int = 31
const HUB_TITLE_WIDTH: float = 184.0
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
var _variant_icons: Dictionary[StringName, Texture2D] = {}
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
## Case -> pièces de son second anneau.
var _variants: Dictionary[int, Array] = {}
var _ring: RadialRing
## Case dont le second anneau est ouvert, et pièce visée dedans.
var _open_group: int = RadialLayout.NONE
var _variant: int = RadialLayout.NONE
var _ring_opening: float = 0.0
var _ring_lift: PackedFloat32Array = []
var _away_seconds: float = 0.0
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
			_keys.append(UiTexts.get_key(build_actions[type_id]))
			var variants: Array = _get_offered(type_id)
			if variants.size() > 1:
				_variants[_tools.size() - 1] = variants
			for variant: StringName in variants:
				_variant_icons[variant] = UiPalette.get_icon(variant)
			_icons.append(UiPalette.get_icon(GROUP_ICONS[type_id] if variants.size() > 1 else type_id))
	_layout = RadialLayout.new(_tools.size())
	_lift.resize(_tools.size())
	_ring_lift.resize(RadialRing.MAX_SLOTS)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_wheel(starts)
	hide()


func is_open() -> bool:
	return visible


## `point` : centre voulu, ramené dans l'écran.
func open(point: Vector2) -> void:
	if visible:
		return
	var reach: Rect2 = _get_reach()
	position = point.clamp(-reach.position, get_viewport_rect().size - reach.end)
	# Près d'un bord, la couronne se décale : la souris la suit, sinon une case serait déjà visée.
	if not position.is_equal_approx(point):
		get_viewport().warp_mouse(get_viewport().get_screen_transform() * position)
	_hovered = RadialLayout.NONE
	_close_ring()
	_ring_opening = 0.0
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
	if _variant != RadialLayout.NONE:
		return _variants[_open_group][_variant]
	return &"" if _hovered == RadialLayout.NONE or _is_group(_hovered) else _tools[_hovered]


## Vise la case sous ce décalage depuis le centre, ou la pièce du second anneau s'il est ouvert.
func aim(offset: Vector2) -> void:
	_variant = RadialLayout.NONE
	_hovered = _layout.get_sector(offset)
	if _open_group == RadialLayout.NONE and _is_group(_hovered):
		_open_ring(_hovered)
	if _open_group != RadialLayout.NONE and offset.length() > OUTER_RADIUS + SLIDE:
		_variant = _ring.get_slot(offset)
		if _variant != RadialLayout.NONE:
			_hovered = _open_group


## Prend la case visée et ferme. Une case verrouillée ou à second anneau laisse le menu ouvert.
func confirm() -> void:
	var type_id: StringName = get_hovered_tool()
	if _locked.has(type_id) or (type_id == &"" and _is_group(_hovered)):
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
		if _locked.has(get_hovered_tool()):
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
	_away_seconds = 0.0 if _hovered == _open_group else _away_seconds + delta
	if _open_group != RadialLayout.NONE and _away_seconds > RING_LINGER_SECONDS:
		_close_ring()
		if _is_group(_hovered):
			_open_ring(_hovered)
	_animate(delta)


func _is_group(sector: int) -> bool:
	return _variants.has(sector)


func _get_offered(slot: StringName) -> Array:
	return GROUPS.get(slot, []).filter(func(type_id: StringName) -> bool: return _catalog.types.has(type_id))


func _open_ring(sector: int) -> void:
	_open_group = sector
	_away_seconds = 0.0
	_ring_opening = 0.0
	_ring_lift.fill(0.0)
	_ring = _make_ring(sector)
	_material.set_shader_parameter("ring_count", _ring.count)
	_material.set_shader_parameter("ring_center", _ring.center)
	_material.set_shader_parameter("ring_way", _ring.way)


func _close_ring() -> void:
	_open_group = RadialLayout.NONE
	_variant = RadialLayout.NONE


func _make_ring(sector: int) -> RadialRing:
	return RadialRing.new(_layout.get_direction(sector), _variants[sector].size())


# Place prise autour du centre, seconds anneaux et explication compris.
func _get_reach() -> Rect2:
	var radius: float = OUTER_RADIUS + SLIDE
	var reach: Rect2 = Rect2(-radius, -radius, radius * 2.0, radius * 2.0 + SCREEN_MARGIN + DETAIL_HEIGHT)
	for sector: int in _variants:
		for corner: Vector2 in _make_ring(sector).get_outline(RING_OUTER + SLIDE):
			reach = reach.expand(corner)
	return reach.grow(SCREEN_MARGIN)


func _animate(delta: float) -> void:
	var eased: float = ease(_opening, 0.35)
	scale = Vector2.ONE * lerpf(START_SCALE, 1.0, eased)
	modulate.a = eased
	var locked: PackedFloat32Array = []
	for i: int in _tools.size():
		_lift[i] = lerpf(1.0 if i == _hovered else 0.0, _lift[i], exp(-LIFT_SPEED * delta))
		locked.append(1.0 if _locked.has(_tools[i]) else 0.0)
	_ring_opening = lerpf(0.0 if _open_group == RadialLayout.NONE else 1.0, _ring_opening, exp(-RING_SPEED * delta))
	for i: int in _ring_lift.size():
		_ring_lift[i] = lerpf(1.0 if i == _variant else 0.0, _ring_lift[i], exp(-LIFT_SPEED * delta))
	_material.set_shader_parameter("ring_opening", _ring_opening)
	_material.set_shader_parameter("ring_lift", _ring_lift)
	_material.set_shader_parameter("lift", _lift)
	_material.set_shader_parameter("locked", locked)
	_detail_panel.visible = _hovered != RadialLayout.NONE
	if _detail_panel.visible:
		_detail.text = _get_detail(get_hovered_tool())
	_face.queue_redraw()


func _get_detail(type_id: StringName) -> String:
	if type_id == &"":
		return GROUP_DETAIL
	return "Un prochain objectif le débloquera." if _locked.has(type_id) else UiTexts.DESCRIPTIONS[type_id]


func _build_wheel(starts: PackedFloat32Array) -> void:
	_material.shader = preload("res://ui/menu_circulaire/radial_menu.gdshader")
	_material.set_shader_parameter("sector_count", _tools.size())
	_material.set_shader_parameter("side", SIDE)
	_material.set_shader_parameter("inner_radius", INNER_RADIUS)
	_material.set_shader_parameter("outer_radius", OUTER_RADIUS)
	_material.set_shader_parameter("hub_radius", HUB_RADIUS)
	_material.set_shader_parameter("slide", SLIDE)
	_material.set_shader_parameter("ring_inner", RING_INNER)
	_material.set_shader_parameter("ring_outer", RING_OUTER)
	_material.set_shader_parameter("ring_step", RadialRing.STEP)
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
		if _is_group(i):
			_draw_icon(_icons[i], center + Vector2.UP * ICON_LIFT, ICON_SIDE, true)
			_draw_centered(UiPalette.TITLE_FONT, GROUP_NAMES[_tools[i]], center + Vector2.DOWN * CAPTION_DROP, CAPTION_SIZE, UiPalette.AI_SIGNAL)
			_draw_mark(center + Vector2.DOWN * CAPTION_DROP, current_tool in _variants[i])
			continue
		if _locked.has(_tools[i]):
			_draw_padlock(center)
			continue
		var can_pay: bool = _get_cost(_tools[i]) <= _credits
		_draw_icon(_icons[i], center + Vector2.UP * ICON_LIFT, ICON_SIDE, can_pay)
		_draw_caption(_tools[i], center + Vector2.DOWN * CAPTION_DROP, can_pay)
	if _open_group != RadialLayout.NONE:
		_draw_ring()
	_draw_hub()


func _draw_icon(icon: Texture2D, center: Vector2, side: float, can_pay: bool) -> void:
	_face.draw_texture_rect(icon, Rect2(center - Vector2.ONE * side / 2.0, Vector2.ONE * side), false,
			Color(1, 1, 1, 1.0 if can_pay else POOR_ALPHA))


# Second anneau : les noms remplacent les prix, que le moyeu donne pour la pièce visée.
func _draw_ring() -> void:
	for i: int in _ring.count:
		var type_id: StringName = _variants[_open_group][i]
		var radius: float = lerpf(RING_INNER, RING_ICON_RADIUS, _ring_opening) + _ring_lift[i] * SLIDE
		var center: Vector2 = _ring.get_direction(i) * radius
		if _locked.has(type_id):
			_draw_padlock(center)
			continue
		var words: PackedStringArray = _get_short_name(type_id).split(" ")
		var top: float = RING_NAME_LEADING * (words.size() - 1) / 2.0
		_draw_icon(_variant_icons[type_id], center + Vector2.UP * (ICON_LIFT + top), RING_ICON_SIDE, _get_cost(type_id) <= _credits)
		for line: int in words.size():
			var place: Vector2 = center + Vector2.DOWN * (RING_NAME_DROP - top + line * RING_NAME_LEADING)
			_draw_centered(UiPalette.TITLE_FONT, words[line], place, RING_NAME_SIZE, UiPalette.AI_SIGNAL)
		_draw_mark(center + Vector2.DOWN * (RING_NAME_DROP + top), type_id == current_tool)


# Le double ou triple se choisit pièce en main : le menu ne le dit pas.
func _get_short_name(type_id: StringName) -> String:
	return UiTexts.NAMES[type_id].trim_suffix(" double")


# Trait sous la pièce déjà en main.
func _draw_mark(place: Vector2, is_current: bool) -> void:
	if is_current:
		_face.draw_rect(Rect2(place.x - 14.0, place.y + 5.0, 28.0, 3.0), UiPalette.AI_SIGNAL)


# Prix au centre, touche directe en petit devant lui.
func _draw_caption(type_id: StringName, place: Vector2, can_pay: bool) -> void:
	var cost: int = _get_cost(type_id)
	var price: String = str(cost) if cost > 0 else "gratuit"
	var color: Color = UiPalette.AI_SIGNAL if can_pay else UiPalette.SODIUM
	var width: float = _draw_centered(UiPalette.TITLE_FONT, price, place, CAPTION_SIZE, color)
	# Barré : trop cher, même sans voir la couleur.
	if not can_pay:
		_face.draw_line(place + Vector2(-width / 2.0 - 3.0, -7.0), place + Vector2(width / 2.0 + 3.0, -7.0), color, 2.0, true)
	_draw_mark(place, type_id == current_tool)


func _draw_hub() -> void:
	var font: Font = get_theme_default_font()
	if _hovered == RadialLayout.NONE:
		_draw_centered(UiPalette.TITLE_FONT, "CONSTRUIRE", Vector2(0, 2), 27, UiPalette.AI_SIGNAL)
		_draw_centered(font, "%s crédits" % UiTexts.format_number(_credits), Vector2(0, 26), 16, UiPalette.FOG)
		return
	_draw_centered(font, _families[_hovered], Vector2(0, -28), 16, UiPalette.FOG)
	var type_id: StringName = get_hovered_tool()
	if type_id == &"":
		_draw_title(GROUP_NAMES[_tools[_hovered]])
		_draw_centered(font, "%d pièces" % _variants[_hovered].size(), Vector2(0, 28), 16, UiPalette.FOG)
		return
	if _locked.has(type_id):
		_draw_centered(UiPalette.TITLE_FONT, "VERROUILLÉ", Vector2(0, 4), 27, UiPalette.FOG)
		return
	_draw_title(_get_short_name(type_id))
	var missing: int = _get_cost(type_id) - _credits
	if missing > 0:
		_draw_centered(font, "il manque %d" % missing, Vector2(0, 28), 17, UiPalette.SODIUM)
	elif _variant != RadialLayout.NONE:
		_draw_centered(font, "%d crédits" % _get_cost(type_id), Vector2(0, 28), 16, UiPalette.FOG)
	else:
		_draw_centered(font, "touche %s" % _keys[_hovered], Vector2(0, 28), 16, UiPalette.FOG)


# Un nom long rétrécit pour tenir dans le moyeu.
func _draw_title(text: String) -> void:
	var title: String = text.to_upper()
	var width: float = UiPalette.TITLE_FONT.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, HUB_TITLE_SIZE).x
	var font_size: int = floori(HUB_TITLE_SIZE * minf(1.0, HUB_TITLE_WIDTH / width))
	_draw_centered(UiPalette.TITLE_FONT, title, Vector2(0, 4), font_size, UiPalette.AI_SIGNAL)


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


func _get_cost(type_id: StringName) -> int:
	return _catalog.types[type_id].cost if _catalog.types.has(type_id) else 0
