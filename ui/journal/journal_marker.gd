class_name JournalMarker
extends Control
## Repère au-dessus d'un journal que le réseau atteint. Un clic l'ouvre.

signal pressed

const TEXT: String = "Lire"
const TEXT_SIZE: int = 20
const PLATE: Vector2 = Vector2(104, 44)
const TIP: float = 12.0
const EDGE_WIDTH: float = 2.0
const POP_SECONDS: float = 0.45
const SWING: float = 5.0
const SWING_SECONDS: float = 1.8
const HOVER_SCALE: float = 1.1
const EASE: float = 14.0
const FONT: FontFile = preload("res://assets/polices/barlow_condensed_semibold.ttf")

var _time: float = 0.0
var _hover: float = 0.0
var _is_hovered: bool = false


func _init() -> void:
	size = PLATE + Vector2(0.0, TIP)
	pivot_offset = Vector2(size.x / 2.0, size.y)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	# Laisse passer la molette, et la fin d'un tracé commencé ailleurs.
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_entered.connect(func() -> void: _is_hovered = true)
	mouse_exited.connect(func() -> void: _is_hovered = false)


## `point` : endroit montré à l'écran, au bout de la pointe.
func show_at(point: Vector2, delta: float) -> void:
	_time += delta
	_hover = lerpf(float(_is_hovered), _hover, exp(-EASE * delta))
	var pop: float = Tween.interpolate_value(0.0, 1.0, minf(_time, POP_SECONDS), POP_SECONDS, Tween.TRANS_BACK, Tween.EASE_OUT)
	scale = Vector2.ONE * maxf(pop, 0.01) * lerpf(1.0, HOVER_SCALE, _hover)
	var swing: float = SWING * (0.5 - 0.5 * cos(TAU * _time / SWING_SECONDS)) * (1.0 - _hover)
	position = point - pivot_offset - Vector2(0.0, swing)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		pressed.emit()


func _draw() -> void:
	var middle: float = PLATE.x / 2.0
	var outline: PackedVector2Array = [Vector2.ZERO, Vector2(PLATE.x, 0.0), PLATE, Vector2(middle + TIP, PLATE.y),
			Vector2(middle, PLATE.y + TIP), Vector2(middle - TIP, PLATE.y), Vector2(0.0, PLATE.y)]
	draw_colored_polygon(outline, UiPalette.SHADOW.lerp(UiPalette.RUST, 0.45 * _hover))
	outline.append(outline[0])
	draw_polyline(outline, UiPalette.SODIUM, EDGE_WIDTH, true)
	_draw_book(Vector2(28.0, PLATE.y / 2.0))
	var base: float = PLATE.y / 2.0 + (FONT.get_ascent(TEXT_SIZE + 4) - FONT.get_descent(TEXT_SIZE + 4)) / 2.0
	draw_string(FONT, Vector2(50.0, base), TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE + 4, UiPalette.AI_SIGNAL)


# Cahier ouvert : deux pages qui se rejoignent à la reliure.
func _draw_book(center: Vector2) -> void:
	for side: float in [-1.0, 1.0]:
		var page: PackedVector2Array = [center + Vector2(0.0, -7.0), center + Vector2(side * 13.0, -10.0),
				center + Vector2(side * 13.0, 7.0), center + Vector2(0.0, 10.0)]
		draw_colored_polygon(page, Color(UiPalette.SODIUM, 0.25))
		page.append(page[0])
		draw_polyline(page, UiPalette.SODIUM, 1.6, true)
		for line: float in [-3.0, 1.5]:
			draw_line(center + Vector2(side * 3.5, line - 0.4), center + Vector2(side * 10.0, line - 1.9), UiPalette.SODIUM, 1.4, true)
