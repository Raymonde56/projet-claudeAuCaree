class_name SortSlot
extends Button
## Case d'un trieur : la ressource qui passe, et une flèche dans le sens de passage.

const ICON_SHARE: float = 0.66
const NO_SIDE: int = -1
const EDGE: int = 2
const ARROW_SPAN: float = 13.0
const ARROW_DEPTH: float = 8.0
const ARROW_WIDTH: float = 4.0
const ARROW_MARGIN: float = 9.0
const HOVER_SHADE: Color = Color("4a5355")
const SLOT_COLOR: Color = Color("2c3236")

var _icon: TextureRect
var _side: int = NO_SIDE
var _is_exit: bool = false


func _init(side_length: float) -> void:
	custom_minimum_size = Vector2.ONE * side_length
	focus_mode = Control.FOCUS_NONE
	_icon = UiPalette.add_icon(self, SortSigns.REST, side_length * ICON_SHARE)
	_icon.texture = null
	_icon.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	set_marked(false)


func show_rule(rule: StringName) -> void:
	_icon.texture = UiPalette.get_icon(rule)


## `side` : quart de tour depuis le haut de la fenêtre.
func show_arrow(side: int, is_exit: bool) -> void:
	_side = side
	_is_exit = is_exit
	queue_redraw()


func set_marked(marked: bool) -> void:
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = HOVER_SHADE if state == "hover" else SLOT_COLOR
		style.set_border_width_all(EDGE)
		style.border_color = UiPalette.AI_SIGNAL if marked else UiPalette.PLATE_EDGE
		add_theme_stylebox_override(state, style)


func _draw() -> void:
	if _side == NO_SIDE:
		return
	# Du centre de la pièce vers ce côté.
	var outward: Vector2 = Vector2.UP.rotated(_side * PI / 2.0)
	var across: Vector2 = outward.orthogonal() * ARROW_SPAN
	var heading: float = 1.0 if _is_exit else -1.0
	# Une sortie a sa flèche au bord extérieur, une entrée au bord intérieur : toujours devant la ressource.
	var middle: Vector2 = size / 2.0 + outward * heading * (size.x / 2.0 - ARROW_MARGIN)
	var tip: Vector2 = middle + outward * heading * ARROW_DEPTH / 2.0
	var tail: Vector2 = middle - outward * heading * ARROW_DEPTH / 2.0
	draw_polyline([tail - across, tip, tail + across], UiPalette.AI_SIGNAL, ARROW_WIDTH, true)
