class_name RadialMenu
extends Control
## Menu circulaire de construction. Maintenir la touche, viser, relâcher ; ou un appui bref, puis un clic.
## Tant qu'il est ouvert, il garde les clics pour lui : rien ne se construit dessous.

signal tool_chosen(type_id: StringName)

const OPEN_ACTION: StringName = &"build_menu"
## Ordre fixe, dans le sens horaire depuis le haut : production, réseau, logique.
const FAMILIES: Dictionary[String, Array] = {
	"production": [&"extractor", &"drill", &"smelter", &"conveyor", &"assembler", &"workshop"],
	"réseau": [&"cable", &"relay", &"generator", &"floodlight", &"pylon"],
	"logique": [&"counter", &"timer"],
}
## Case ajoutée sur une carte avec des routes, la seule dont le catalogue contient un quai.
const DOCK: StringName = &"dock"
const DOCK_FAMILY: String = "transport"
## Case de l'outil qui démonte, ajoutée si le jeu lui donne une commande.
const DEMOLISH: StringName = &"demolish"
const DEMOLISH_FAMILY: String = "outils"
## Case qui ouvre un second anneau : une colonne par variante, ses tailles l'une derrière l'autre. La case elle-même
## se choisit comme les autres. Une pièce absente du catalogue n'est pas proposée.
const GROUPS: Dictionary[StringName, Array] = {
	&"relay": [[&"mast"]],
	&"dock": [[&"station"]],
	&"extractor": [[&"sand_pit"]],
	&"smelter": [[&"wire_mill"], [&"glass_furnace"]],
	&"assembler": [[&"winder"], [&"arm_line"]],
	&"conveyor": [
		[&"merger_2", &"merger_3"], [&"splitter_2", &"splitter_3"], [&"sort_merger_2", &"sort_merger_3"],
		[&"sort_splitter_2", &"sort_splitter_3"], [&"gate"],
	],
}
## Les pièces d'aiguillage, dans l'ordre où leur touche les fait défiler.
const SWITCHES: Array[StringName] = [
	&"merger_2", &"merger_3", &"splitter_2", &"splitter_3",
	&"sort_merger_2", &"sort_merger_3", &"sort_splitter_2", &"sort_splitter_3",
]
const GROUP_HINT: String = "Vers l'extérieur : ses variantes."
const SIDE: float = 1320.0
const HUB_RADIUS: float = 118.0
const INNER_RADIUS: float = HUB_RADIUS + RadialCell.GAP
const OUTER_RADIUS: float = RadialRing.INNER - RadialCell.GAP
const ICON_SIDE: float = 64.0
## Milieu de l'icône et de ses textes, depuis le centre de la roue.
const CONTENT_RADIUS: float = 274.0
const CAPTION_SIZE: int = 19
const RING_ICON_SIDE: float = 52.0
## Milieu du contenu d'une case du second anneau, depuis le bord intérieur de la case.
const RING_CONTENT_DEPTH: float = 69.0
const RING_NAME_SIZE: int = 17
const RING_SIZE_SIZE: int = 16
const RING_PRICE_SIZE: int = 20
## Entre la taille et le prix, sur la même ligne.
const RING_WORD_GAP: float = 8.0
## Hauteur d'une majuscule, en part de la taille de police.
const CAPITAL_RATIO: float = 0.7
## Flèche au bord d'une case qui ouvre un second anneau.
const ARROW_DEPTH: float = 7.0
const ARROW_HALF_WIDTH: float = 9.0
const ARROW_MARGIN: float = 8.0
## Le second anneau reste ouvert un instant quand la souris coupe par une case voisine.
const RING_LINGER_SECONDS: float = 0.3
const RING_SPEED: float = 16.0
const HUB_TITLE_SIZE: int = 31
const HUB_TITLE_WIDTH: float = 184.0
const DETAIL_WIDTH: float = 500.0
## Deux lignes au plus.
const DETAIL_HEIGHT: float = 70.0
const SCREEN_MARGIN: float = 14.0
## Un second anneau dont la case pointe plus bas que cela passerait sous l'explication.
const RING_DOWNWARD: float = 0.8
## En dessous, l'appui est bref : le menu reste ouvert.
const HOLD_SECONDS: float = 0.22
const OPEN_SECONDS: float = 0.15
const START_SCALE: float = 0.86
const LIFT_SPEED: float = 22.0
const POOR_ALPHA: float = 0.42

const PLATE: Color = Color("2c3236")
const RAISED: Color = Color("4a5355")

var current_tool: StringName = &""
## Ce que dit une case verrouillée.
var lock_hint: String = "Un prochain objectif le débloquera."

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
## Case -> colonnes de son second anneau.
var _variants: Dictionary[int, Array] = {}
var _ring: RadialRing
## Case dont le second anneau est ouvert, et pièce visée dedans.
var _open_group: int = RadialLayout.NONE
var _variant: Vector2i = RadialRing.NONE
var _ring_opening: float = 0.0
var _ring_lift: PackedFloat32Array = []
var _away_seconds: float = 0.0
var _held_seconds: float = 0.0
var _is_held: bool = false
var _opening: float = 0.0


func setup(catalog: FactoryCatalog, build_actions: Dictionary[StringName, StringName]) -> void:
	_catalog = catalog
	var families: Dictionary[String, Array] = FAMILIES.duplicate()
	if catalog.types.has(DOCK) and build_actions.has(DOCK):
		families[DOCK_FAMILY] = [DOCK]
	if build_actions.has(DEMOLISH):
		families[DEMOLISH_FAMILY] = [DEMOLISH]
	for family: String in families:
		for type_id: StringName in families[family]:
			_tools.append(type_id)
			_families.append(family)
			_keys.append(UiTexts.get_key(build_actions[type_id]))
			var columns: Array[Array] = _get_offered(type_id)
			for column: Array in columns:
				for variant: StringName in column:
					_variant_icons[variant] = UiPalette.get_icon(variant)
			if not columns.is_empty():
				_variants[_tools.size() - 1] = columns
			_icons.append(UiPalette.get_icon(type_id))
	_layout = RadialLayout.new(_tools.size())
	_lift.resize(_tools.size())
	_ring_lift.resize(RadialRing.MAX_COLUMNS * RadialRing.MAX_ROWS)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_wheel()
	hide()


func is_open() -> bool:
	return visible


## `point` : centre voulu, ramené dans l'écran.
func open(point: Vector2) -> void:
	if visible:
		return
	var reach: Rect2 = _get_reach()
	var center: Vector2 = point.clamp(-reach.position, get_viewport_rect().size - reach.end)
	position = center
	# Près d'un bord, la couronne se décale : la souris la suit, sinon une case serait déjà visée.
	if not center.is_equal_approx(point):
		get_viewport().warp_mouse(center)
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
	if _variant != RadialRing.NONE:
		return _variants[_open_group][_variant.x][_variant.y]
	return &"" if _hovered == RadialLayout.NONE else _tools[_hovered]


## Vise la case sous ce décalage depuis le centre, ou la pièce du second anneau s'il est ouvert.
func aim(offset: Vector2) -> void:
	_variant = RadialRing.NONE
	_hovered = _layout.get_sector(offset)
	if _open_group == RadialLayout.NONE and _can_open(_hovered):
		_open_ring(_hovered)
	if _open_group != RadialLayout.NONE and offset.length() > OUTER_RADIUS + RadialCell.GAP / 2.0:
		_variant = _ring.get_slot(offset)
		if _variant != RadialRing.NONE:
			_hovered = _open_group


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
		if _can_open(_hovered):
			_open_ring(_hovered)
	_animate(delta)


# Le second anneau ne s'ouvre que si une de ses pièces est débloquée.
func _can_open(sector: int) -> bool:
	return _variants.has(sector) and _variants[sector].any(
			func(column: Array) -> bool: return column.any(func(type_id: StringName) -> bool: return not _locked.has(type_id)))


# Colonnes du second anneau, sans les pièces que le jeu n'a pas.
func _get_offered(slot: StringName) -> Array[Array]:
	var columns: Array[Array] = []
	for column: Array in GROUPS.get(slot, []):
		var sizes: Array = column.filter(func(type_id: StringName) -> bool: return _catalog.types.has(type_id))
		if not sizes.is_empty():
			columns.append(sizes)
	return columns


func _open_ring(sector: int) -> void:
	_open_group = sector
	_away_seconds = 0.0
	_ring_opening = 0.0
	_ring_lift.fill(0.0)
	_ring = _make_ring(sector)
	_material.set_shader_parameter("ring_counts", _ring.get_counts())
	_material.set_shader_parameter("ring_center", _ring.center)
	_material.set_shader_parameter("ring_way", _ring.way)


func _close_ring() -> void:
	_open_group = RadialLayout.NONE
	_variant = RadialRing.NONE


func _make_ring(sector: int) -> RadialRing:
	var rows: Array[int] = []
	for column: Array in _variants[sector]:
		rows.append(column.size())
	return RadialRing.new(_layout.get_direction(sector), rows)


# Place prise autour du centre, seconds anneaux et explication compris.
func _get_reach() -> Rect2:
	var radius: float = OUTER_RADIUS
	var reach: Rect2 = Rect2(-radius, -radius, radius * 2.0, radius * 2.0 + SCREEN_MARGIN + DETAIL_HEIGHT)
	for sector: int in _variants:
		for corner: Vector2 in _make_ring(sector).get_outline():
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
	var aimed: int = _ring.get_index(_variant) if _ring != null else -1
	for i: int in _ring_lift.size():
		_ring_lift[i] = lerpf(1.0 if i == aimed else 0.0, _ring_lift[i], exp(-LIFT_SPEED * delta))
	_material.set_shader_parameter("ring_opening", _ring_opening)
	_material.set_shader_parameter("ring_lift", _ring_lift)
	_material.set_shader_parameter("lift", _lift)
	_material.set_shader_parameter("locked", locked)
	_detail_panel.visible = _hovered != RadialLayout.NONE
	if _detail_panel.visible:
		_detail.text = _get_detail(get_hovered_tool())
		_detail_panel.position.x = get_detail_left()
	_face.queue_redraw()


## Bord gauche de l'explication : sous la roue, ou à côté du second anneau quand il s'ouvre vers le bas.
func get_detail_left() -> float:
	if _open_group == RadialLayout.NONE:
		return -DETAIL_WIDTH / 2.0
	var direction: Vector2 = get_cell(_open_group).direction
	if direction.y < RING_DOWNWARD:
		return -DETAIL_WIDTH / 2.0
	return SCREEN_MARGIN if direction.x < 0.0 else -SCREEN_MARGIN - DETAIL_WIDTH


func _get_detail(type_id: StringName) -> String:
	if _locked.has(type_id):
		return lock_hint
	var text: String = UiTexts.DESCRIPTIONS[type_id]
	return text + " " + GROUP_HINT if _variant == RadialRing.NONE and _can_open(_hovered) else text


func _build_wheel() -> void:
	_material.shader = preload("res://ui/menu_circulaire/radial_menu.gdshader")
	_material.set_shader_parameter("sector_count", _tools.size())
	_material.set_shader_parameter("side", SIDE)
	_material.set_shader_parameter("inner_radius", INNER_RADIUS)
	_material.set_shader_parameter("outer_radius", OUTER_RADIUS)
	_material.set_shader_parameter("hub_radius", HUB_RADIUS)
	_material.set_shader_parameter("gap", RadialCell.GAP)
	_material.set_shader_parameter("ring_inner", RadialRing.INNER)
	_material.set_shader_parameter("ring_depth", RadialRing.ROW_DEPTH)
	_material.set_shader_parameter("ring_step", RadialRing.STEP)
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
	_detail_panel.position = Vector2(-DETAIL_WIDTH / 2.0, OUTER_RADIUS + SCREEN_MARGIN)
	add_child(_detail_panel)
	_detail = UiPalette.add_label(_detail_panel, "", 18, UiPalette.AI_SIGNAL)
	_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _draw_face() -> void:
	for i: int in _tools.size():
		var type_id: StringName = _tools[i]
		if _locked.has(type_id):
			_draw_padlock(_layout.get_direction(i) * CONTENT_RADIUS)
			continue
		var places: Array[Rect2] = place_sector(i)
		var can_pay: bool = _get_cost(type_id) <= _credits
		_draw_icon(_icons[i], places[0], can_pay)
		if type_id == DEMOLISH:
			_draw_line(UiPalette.TITLE_FONT, UiTexts.NAMES[type_id], places[1], CAPTION_SIZE, UiPalette.AI_SIGNAL)
		else:
			_draw_price(type_id, places[1], CAPTION_SIZE, can_pay)
		_draw_mark(places[1], type_id == current_tool)
		if _can_open(i):
			_draw_arrow(_layout.get_direction(i), _variants[i].any(func(column: Array) -> bool: return current_tool in column))
	if _open_group != RadialLayout.NONE:
		_draw_ring()
	_draw_hub()


func get_cell(sector: int) -> RadialCell:
	return RadialCell.new(_layout.get_direction(sector), _layout.get_step(), INNER_RADIUS, OUTER_RADIUS)


## Place de l'icône puis du prix d'une case.
func place_sector(sector: int) -> Array[Rect2]:
	var type_id: StringName = _tools[sector]
	var text: String = UiTexts.NAMES[type_id] if type_id == DEMOLISH else _get_price(type_id)
	return get_cell(sector).stack(CONTENT_RADIUS, ICON_SIDE, [_measure(UiPalette.TITLE_FONT, text, CAPTION_SIZE)] as Array[Vector2])


## Place de l'icône, du nom, puis de la ligne « taille, prix » d'une case du second anneau.
func place_variant(type_id: StringName, cell: RadialCell) -> Array[Rect2]:
	var last: Vector2 = _measure(UiPalette.TITLE_FONT, _get_price(type_id), RING_PRICE_SIZE)
	if _get_size_name(type_id) != "":
		last.x += RING_WORD_GAP + _measure(get_theme_default_font(), _get_size_name(type_id), RING_SIZE_SIZE).x
	var lines: Array[Vector2] = [_measure(UiPalette.TITLE_FONT, _get_short_name(type_id), RING_NAME_SIZE), last]
	return cell.stack(cell.inner + RING_CONTENT_DEPTH, RING_ICON_SIDE, lines)


func _measure(font: Font, text: String, font_size: int) -> Vector2:
	return Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x, font_size * CAPITAL_RATIO)


func _draw_icon(icon: Texture2D, place: Rect2, can_pay: bool) -> void:
	_face.draw_texture_rect(icon, place, false, Color(1, 1, 1, 1.0 if can_pay else POOR_ALPHA))


func _draw_ring() -> void:
	var slide: float = lerpf(-RadialRing.ROW_DEPTH / 2.0, 0.0, _ring_opening)
	for column: int in _ring.rows.size():
		for row: int in _ring.rows[column]:
			var cell: RadialCell = _ring.get_cell(Vector2i(column, row))
			_draw_variant(_variants[_open_group][column][row], cell, cell.direction * slide)


func _draw_variant(type_id: StringName, cell: RadialCell, shift: Vector2) -> void:
	if _locked.has(type_id):
		_draw_padlock(cell.direction * (cell.inner + RING_CONTENT_DEPTH) + shift)
		return
	var places: Array[Rect2] = place_variant(type_id, cell)
	for i: int in places.size():
		places[i].position += shift
	var can_pay: bool = _get_cost(type_id) <= _credits
	_draw_icon(_variant_icons[type_id], places[0], can_pay)
	_draw_line(UiPalette.TITLE_FONT, _get_short_name(type_id), places[1], RING_NAME_SIZE, UiPalette.AI_SIGNAL)
	_draw_line(get_theme_default_font(), _get_size_name(type_id), places[2], RING_SIZE_SIZE, UiPalette.FOG)
	var price_width: float = _measure(UiPalette.TITLE_FONT, _get_price(type_id), RING_PRICE_SIZE).x
	var price: Rect2 = Rect2(places[2].end.x - price_width, places[2].position.y, price_width, places[2].size.y)
	_draw_price(type_id, price, RING_PRICE_SIZE, can_pay)
	_draw_mark(places[2], type_id == current_tool)


# « Fusionneur double » : la pièce d'un côté, sa taille de l'autre.
func _get_short_name(type_id: StringName) -> String:
	return UiTexts.NAMES[type_id].trim_suffix(" " + _get_size_name(type_id))


func _get_size_name(type_id: StringName) -> String:
	return UiTexts.SIZE_NAMES.get(type_id.right(2), "")


func _get_size_text(type_id: StringName) -> String:
	var size_name: String = _get_size_name(type_id)
	return size_name + ", " if size_name != "" else ""


func _get_price(type_id: StringName) -> String:
	var cost: int = _get_cost(type_id)
	return str(cost) if cost > 0 else "gratuit"


# Trait sous la pièce déjà en main.
func _draw_mark(line: Rect2, is_current: bool) -> void:
	if is_current:
		_face.draw_rect(Rect2(line.get_center().x - 14.0, line.end.y + 3.0, 28.0, 3.0), UiPalette.AI_SIGNAL)


# Pointe vers le second anneau, blanche si l'outil en main s'y trouve.
func _draw_arrow(toward: Vector2, is_current: bool) -> void:
	var tip: Vector2 = toward * (OUTER_RADIUS - ARROW_MARGIN)
	var base: Vector2 = tip - toward * ARROW_DEPTH
	var across: Vector2 = toward.orthogonal() * ARROW_HALF_WIDTH
	_face.draw_colored_polygon(PackedVector2Array([tip, base + across, base - across]), UiPalette.AI_SIGNAL if is_current else UiPalette.FOG)


# Un prix trop cher est barré, pour se voir même sans la couleur.
func _draw_price(type_id: StringName, place: Rect2, font_size: int, can_pay: bool) -> void:
	var color: Color = UiPalette.AI_SIGNAL if can_pay else UiPalette.SODIUM
	_draw_line(UiPalette.TITLE_FONT, _get_price(type_id), place, font_size, color)
	if not can_pay:
		var middle: float = place.get_center().y
		_face.draw_line(Vector2(place.position.x - 3.0, middle), Vector2(place.end.x + 3.0, middle), color, 2.0, true)


# `place` va du haut des majuscules à la ligne de base.
func _draw_line(font: Font, text: String, place: Rect2, font_size: int, color: Color) -> void:
	_face.draw_string(font, Vector2(place.position.x, place.end.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw_hub() -> void:
	var font: Font = get_theme_default_font()
	if _hovered == RadialLayout.NONE:
		_draw_centered(UiPalette.TITLE_FONT, "CONSTRUIRE", Vector2(0, 2), 27, UiPalette.AI_SIGNAL)
		_draw_centered(font, "%s crédits" % UiTexts.format_number(_credits), Vector2(0, 26), 16, UiPalette.FOG)
		return
	_draw_centered(font, _families[_hovered] if _variant == RadialRing.NONE else UiTexts.NAMES[_tools[_hovered]].to_lower(), Vector2(0, -28), 16, UiPalette.FOG)
	var type_id: StringName = get_hovered_tool()
	if _locked.has(type_id):
		_draw_centered(UiPalette.TITLE_FONT, "VERROUILLÉ", Vector2(0, 4), 27, UiPalette.FOG)
		return
	_draw_title(_get_short_name(type_id))
	var missing: int = _get_cost(type_id) - _credits
	if missing > 0:
		_draw_centered(font, "il manque %d" % missing, Vector2(0, 28), 17, UiPalette.SODIUM)
	elif _variant != RadialRing.NONE:
		_draw_centered(font, _get_size_text(type_id) + "%d crédits" % _get_cost(type_id), Vector2(0, 28), 16, UiPalette.FOG)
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
