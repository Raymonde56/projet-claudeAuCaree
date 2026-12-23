class_name ProtoUi
extends RefCounted
## Briques communes des écrans provisoires, aux couleurs de la direction artistique (CLAUDE.md §2).
## L'interface définitive est au rôle B.

const SHADOW: Color = Color("#22262A")
const FOG: Color = Color("#B9BDB8")
const AI_SIGNAL: Color = Color("#E8F1EA")
const SODIUM: Color = Color("#E39B3B")
const PANEL: Color = Color(0.1, 0.115, 0.125, 0.94)
const TITLE_SIZE: int = 30
const TEXT_SIZE: int = 21
const BUTTON_SIZE: Vector2 = Vector2(420, 54)
const MARGIN: int = 26
const ACCENT_WIDTH: int = 3


## Panneau sombre avec un liseré à gauche : blanc froid pour l'IA, sodium pour les humains.
static func make_panel(accent: Color, width: float) -> PanelContainer:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = PANEL
	style.border_color = accent
	style.border_width_left = ACCENT_WIDTH
	style.set_content_margin_all(MARGIN)
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size.x = width
	return panel


static func add_box(parent: Control, separation: int = 12) -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	parent.add_child(box)
	return box


static func add_label(parent: Control, text: String, size: int = TEXT_SIZE, color: Color = FOG) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


static func add_button(parent: Control, text: String, action: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = BUTTON_SIZE
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", TEXT_SIZE)
	button.add_theme_color_override("font_color", FOG)
	button.add_theme_color_override("font_hover_color", AI_SIGNAL)
	button.add_theme_color_override("font_focus_color", AI_SIGNAL)
	button.add_theme_stylebox_override("normal", _make_button_style(Color(1, 1, 1, 0.04), Color(1, 1, 1, 0.12)))
	button.add_theme_stylebox_override("hover", _make_button_style(Color(1, 1, 1, 0.1), AI_SIGNAL))
	button.add_theme_stylebox_override("pressed", _make_button_style(Color(1, 1, 1, 0.16), AI_SIGNAL))
	button.add_theme_stylebox_override("focus", _make_button_style(Color(1, 1, 1, 0.06), AI_SIGNAL))
	if action.is_valid():
		button.pressed.connect(action)
	parent.add_child(button)
	return button


## Voile plein écran qui arrête les clics, avec son contenu au centre.
static func add_screen(parent: Node, shade: Color) -> CenterContainer:
	var veil: ColorRect = ColorRect.new()
	veil.color = shade
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(veil)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.add_child(center)
	return center


static func _make_button_style(fill: Color, accent: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = accent
	style.border_width_left = ACCENT_WIDTH
	style.content_margin_left = 20
	style.content_margin_right = 20
	return style
