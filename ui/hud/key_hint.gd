class_name KeyHint
extends HBoxContainer
## Une touche et ce qu'elle fait. Le nom vient des réglages en cours : il suit un remappage.

const KEY_EDGE: Color = Color(0.725, 0.741, 0.722, 0.6)


static func add_to(parent: Node, action: StringName, text: String) -> KeyHint:
	return add_keys(parent, UiTexts.get_key(action), text)


static func add_keys(parent: Node, keys: String, text: String) -> KeyHint:
	var hint: KeyHint = KeyHint.new()
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_theme_constant_override("separation", 8)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, 0.05)
	style.border_color = KEY_EDGE
	style.set_border_width_all(1)
	style.border_width_bottom = 3
	style.set_corner_radius_all(3)
	style.content_margin_left = 8
	style.content_margin_right = 8
	var cap: PanelContainer = UiPalette.make_panel(style)
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiPalette.add_label(cap, keys, 17, UiPalette.AI_SIGNAL)
	hint.add_child(cap)
	UiPalette.add_label(hint, text, 18)
	parent.add_child(hint)
	return hint
