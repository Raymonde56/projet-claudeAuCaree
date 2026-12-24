class_name AlertStack
extends VBoxContainer
## Alertes sous le bandeau : celles qui durent (coupure, technicien), puis les derniers messages.
## Un triangle annonce une menace ; un carré, une simple nouvelle.

const WIDTH: float = 520.0
const MESSAGE_SECONDS: float = 7.0
const FADE_SECONDS: float = 0.8
const MAX_MESSAGES: int = 3
const TEXT_SIZE: int = 19

var _lasting: Dictionary[StringName, PanelContainer] = {}
## Du plus ancien au plus récent.
var _messages: Array[PanelContainer] = []
var _left: Array[float] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 6)


## Alerte qui reste tant que son texte n'est pas vide.
func show_lasting(id: StringName, text: String) -> void:
	if text == "":
		if _lasting.has(id):
			_lasting[id].hide()
		return
	if not _lasting.has(id):
		_lasting[id] = _make_alert("", true)
		move_child(_lasting[id], _lasting.size() - 1)
	(_lasting[id].get_meta(&"label") as Label).text = UiTexts.keep_units(text)
	_lasting[id].show()


func show_message(message: String, is_threat: bool) -> void:
	var text: String = UiTexts.keep_units(message)
	# Le même refus répété ne remplit pas l'écran.
	for i: int in _messages.size():
		if (_messages[i].get_meta(&"label") as Label).text == text:
			_left[i] = MESSAGE_SECONDS
			return
	_messages.append(_make_alert(text, is_threat))
	_left.append(MESSAGE_SECONDS)
	if _messages.size() > MAX_MESSAGES:
		_drop(0)


func get_message_count() -> int:
	return _messages.size()


func _process(delta: float) -> void:
	for i: int in range(_messages.size() - 1, -1, -1):
		_left[i] -= delta
		_messages[i].modulate.a = clampf(_left[i] / FADE_SECONDS, 0.0, 1.0)
		if _left[i] <= 0.0:
			_drop(i)


func _drop(index: int) -> void:
	_messages[index].queue_free()
	_messages.remove_at(index)
	_left.remove_at(index)


func _make_alert(text: String, is_threat: bool) -> PanelContainer:
	var accent: Color = UiPalette.SODIUM if is_threat else UiPalette.AI_SIGNAL
	var panel: PanelContainer = UiPalette.make_panel(UiPalette.make_plate(accent, Vector2(14, 8)))
	panel.custom_minimum_size.x = WIDTH
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	row.add_child(Mark.new(is_threat, accent))
	var label: Label = UiPalette.add_label(row, text, TEXT_SIZE, UiPalette.AI_SIGNAL if is_threat else UiPalette.FOG)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.set_meta(&"label", label)
	add_child(panel)
	return panel


class Mark:
	extends Control

	const SIDE: float = 18.0

	var _is_threat: bool
	var _color: Color

	func _init(is_threat: bool, color: Color) -> void:
		_is_threat = is_threat
		_color = color
		custom_minimum_size = Vector2(SIDE, SIDE)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		if not _is_threat:
			draw_rect(Rect2(5, 5, 8, 8), _color)
			return
		var outline: PackedVector2Array = [Vector2(9, 1), Vector2(17.5, 16.5), Vector2(0.5, 16.5)]
		draw_colored_polygon(outline, _color)
		outline.append(outline[0])
		draw_polyline(outline, _color, 1.2, true)
		draw_rect(Rect2(8, 6, 2, 5), UiPalette.SHADOW)
		draw_rect(Rect2(8, 12.5, 2, 2), UiPalette.SHADOW)
