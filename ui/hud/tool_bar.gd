class_name ToolBar
extends VBoxContainer
## En bas au centre : ce que montre le curseur, puis l'outil en main et ses commandes.

## Fin de l'identifiant des pièces qui existent en deux tailles.
const DOUBLE: String = "_2"
const TRIPLE: String = "_3"
const ICON_SIDE: float = 52.0
## Écart gardé avec le rappel des touches, à gauche.
const NEIGHBOR_GAP: float = 16.0

var _neighbor: Control
var _hint_panel: PanelContainer
var _hint: Label
var _tool_panel: PanelContainer
var _icon: TextureRect
var _name: Label
var _cost: Label
var _rotate: KeyHint
var _size_double: KeyHint
var _size_triple: KeyHint


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override("separation", 6)
	_hint_panel = _add_plate()
	_hint = UiPalette.add_label(_hint_panel, "", 20, UiPalette.AI_SIGNAL)
	_tool_panel = _add_plate()
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_tool_panel.add_child(row)
	_icon = UiPalette.add_icon(row, &"cable", ICON_SIDE)
	_name = UiPalette.add_title(row)
	_cost = UiPalette.add_label(row)
	_rotate = KeyHint.add_to(row, &"build_rotate", "tourner")
	_size_double = KeyHint.add_to(row, &"switch_size", "passer en double")
	_size_triple = KeyHint.add_to(row, &"switch_size", "passer en triple")
	KeyHint.add_to(row, &"cancel_tool", "ranger")
	show_hint("")
	show_tool(&"", 0)


## Au centre, sauf si l'outil ou le texte est si long qu'il couvrirait `neighbor` : il glisse alors vers la droite.
func keep_clear_of(neighbor: Control) -> void:
	_neighbor = neighbor
	for panel: PanelContainer in [_tool_panel, _hint_panel]:
		panel.minimum_size_changed.connect(_place)
		panel.visibility_changed.connect(_place)
	neighbor.resized.connect(_place)
	get_parent_control().resized.connect(_place)
	_place()


## Glissement vers la droite pour laisser libre ce qui finit à `taken`, dans une fenêtre large de `width`.
func get_shift(width: float, taken: float) -> float:
	var shift: float = 0.0
	for panel: PanelContainer in [_tool_panel, _hint_panel]:
		if panel.visible:
			shift = maxf(shift, taken + NEIGHBOR_GAP - (width - panel.get_combined_minimum_size().x) / 2.0)
	return shift


func show_hint(text: String) -> void:
	_hint.text = text
	_hint_panel.visible = text != ""


func show_tool(id: StringName, cost: int) -> void:
	_tool_panel.visible = id != &""
	if id != &"":
		_icon.texture = UiPalette.get_icon(id)
		_name.text = UiTexts.NAMES[id]
		_size_double.visible = String(id).ends_with(TRIPLE)
		_size_triple.visible = String(id).ends_with(DOUBLE)
		_cost.text = "%d crédits" % cost if cost > 0 else "gratuit"
		_cost.visible = id != RadialMenu.DEMOLISH
		_rotate.visible = not id in [RadialMenu.DEMOLISH, TransportSystem.DOCK, TransportSystem.STATION]


func _place() -> void:
	var shift: float = get_shift(get_parent_area_size().x, _neighbor.get_global_rect().end.x)
	offset_left = shift
	offset_right = shift


func _add_plate() -> PanelContainer:
	var panel: PanelContainer = UiPalette.make_panel(UiPalette.make_plate())
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(panel)
	return panel
