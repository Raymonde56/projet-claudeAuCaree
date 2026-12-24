class_name SortFlow
extends Control
## Centre du plan d'un trieur : les trajets entre les côtés.

const LINE_WIDTH: float = 10.0

var _sides: Array[int] = []


func _init(inputs: Array[int], outputs: Array[int], turn: int) -> void:
	for side: int in inputs + outputs:
		_sides.append(side + turn)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var center: Vector2 = size / 2.0
	for side: int in _sides:
		draw_line(center, center + Vector2.UP.rotated(side * PI / 2.0) * center.x, UiPalette.STEEL, LINE_WIDTH)
	draw_rect(Rect2(center - Vector2.ONE * LINE_WIDTH, Vector2.ONE * LINE_WIDTH * 2.0), UiPalette.STEEL)
