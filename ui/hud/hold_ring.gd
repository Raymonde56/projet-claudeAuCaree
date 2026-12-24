class_name HoldRing
extends Control
## Anneau autour du curseur qui se remplit tant que l'on tient le clic.

const RADIUS: float = 26.0
const WIDTH: float = 6.0
const POINTS: int = 48

var _progress: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_progress(progress: float) -> void:
	_progress = progress
	queue_redraw()


func _draw() -> void:
	if _progress <= 0.0:
		return
	draw_arc(Vector2.ZERO, RADIUS, 0.0, TAU, POINTS, Color(UiPalette.SHADOW, 0.8), WIDTH + 4.0, true)
	draw_arc(Vector2.ZERO, RADIUS, -PI / 2.0, -PI / 2.0 + TAU * _progress, POINTS, UiPalette.SODIUM, WIDTH, true)
