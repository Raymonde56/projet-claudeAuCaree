class_name ChapterTitle
extends CanvasLayer
## Habillage de la cinématique : bandes d'ombre, titre du chapitre, touche pour passer et voile des fondus.

const LAYER: int = 9
const BAND: float = 96.0
const EDGE: float = 96.0
const TITLE_SIZE: int = 92
const NUMBER_SIZE: int = 34
const TITLE_START: float = 4.6
const TITLE_FADE: float = 0.7
const TITLE_SLIDE: float = 26.0
const TITLE_END: float = 10.4
const NEWCOMERS: String = "De nouveaux habitants. Ils ne me connaissent pas encore : la méfiance remonte."
const LAST_STAND: String = "Toutes les villes se rassemblent. La méfiance remonte."
const SKIP_TEXT: String = "passer"

var _bands: Array[ColorRect] = []
var _column: VBoxContainer
var _column_place: Vector2
var _skip: Control
var _veil: ColorRect


func setup(chapter: int, title: String, has_newcomers: bool) -> void:
	layer = LAYER
	for preset: Control.LayoutPreset in [Control.PRESET_TOP_WIDE, Control.PRESET_BOTTOM_WIDE]:
		_bands.append(_add_rect(preset))
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 2)
	root.add_child(_column)
	var number: Label = UiPalette.add_title(_column, "Chapitre %d" % chapter, NUMBER_SIZE)
	number.add_theme_color_override("font_color", UiPalette.SODIUM)
	UiPalette.add_title(_column, title, TITLE_SIZE)
	UiPalette.add_label(_column, NEWCOMERS if has_newcomers else LAST_STAND, 24)
	for label: Node in _column.get_children():
		(label as Label).add_theme_color_override("font_shadow_color", Color(UiPalette.SHADOW, 0.8))
		(label as Label).add_theme_constant_override("shadow_outline_size", 10)
	_column.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_column.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE)
	_column.position += Vector2(EDGE, -BAND - 40.0)
	_column_place = _column.position
	_skip = KeyHint.add_keys(root, "Espace", SKIP_TEXT)
	_skip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_skip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE)
	_skip.position += Vector2(-EDGE, -(BAND - _skip.size.y) / 2.0)
	_veil = _add_rect(Control.PRESET_FULL_RECT)


func show_at(moment: float, end: float) -> void:
	var leaving: float = smoothstep(end - 1.6, end - 0.6, moment)
	for band: ColorRect in _bands:
		band.visible = leaving < 1.0
	_bands[0].offset_bottom = BAND * (1.0 - leaving)
	_bands[1].offset_top = -BAND * (1.0 - leaving)
	var arriving: float = smoothstep(0.0, 1.0, (moment - TITLE_START) / TITLE_FADE)
	_column.modulate.a = arriving * (1.0 - smoothstep(TITLE_END, TITLE_END + TITLE_FADE, moment))
	_column.position.x = _column_place.x - TITLE_SLIDE * (1.0 - ease(arriving, 0.4))
	_skip.modulate.a = 1.0 - leaving


func show_veil(shade: float) -> void:
	_veil.color.a = clampf(shade, 0.0, 1.0)


func _add_rect(preset: Control.LayoutPreset) -> ColorRect:
	var rect: ColorRect = ColorRect.new()
	rect.color = UiPalette.SHADOW.darkened(0.55)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(preset)
	add_child(rect)
	return rect
