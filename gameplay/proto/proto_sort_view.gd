extends CanvasLayer
## Réglage d'un trieur, en version provisoire : une ligne par côté, un bouton par ressource. Le jeu continue derrière.

const SIDE_NAMES: Dictionary[int, String] = {
	Building.FRONT: "Devant", Building.RIGHT: "Droite", Building.BACK: "Derrière", Building.LEFT: "Gauche",
}
const EDGE: int = 24
const BUTTON_SIDE: int = 60
const ICON_MARGIN: int = 4

var _factory: FactorySystem
var _sorter: Building
var _title: Label
var _rows: GridContainer


func setup(factory: FactorySystem) -> void:
	_factory = factory
	var edge: MarginContainer = MarginContainer.new()
	edge.set_anchors_preset(Control.PRESET_FULL_RECT)
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edge.add_theme_constant_override("margin_right", EDGE)
	add_child(edge)
	var panel: PanelContainer = ProtoUi.make_panel(ProtoUi.AI_SIGNAL, 0.0)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	edge.add_child(panel)
	var box: VBoxContainer = ProtoUi.add_box(panel)
	_title = ProtoUi.add_label(box, "", ProtoUi.TITLE_SIZE - 4, ProtoUi.AI_SIGNAL)
	_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	_rows = GridContainer.new()
	_rows.add_theme_constant_override("h_separation", 8)
	_rows.add_theme_constant_override("v_separation", 8)
	box.add_child(_rows)
	Events.building_removed.connect(func(id: int, _cause: StringName) -> void:
		if _sorter != null and _sorter.id == id:
			hide())
	hide()


func open(sorter: Building) -> void:
	_sorter = sorter
	_title.text = UiTexts.NAMES[sorter.type.id]
	_fill()
	show()


func _fill() -> void:
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	var rules: Array[StringName] = _factory.catalog.prices.keys()
	rules.append_array([JunctionRules.REST, JunctionRules.CLOSED])
	_rows.columns = rules.size() + 1
	for side: int in _sorter.sort_rules:
		var label: Label = ProtoUi.add_label(_rows, SIDE_NAMES[side])
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		for rule: StringName in rules:
			_add_rule(side, rule)


func _add_rule(side: int, rule: StringName) -> void:
	var button: Button = ProtoUi.add_button(_rows, "", _choose.bind(side, rule))
	button.custom_minimum_size = Vector2.ONE * BUTTON_SIDE
	button.icon = UiPalette.get_icon(rule)
	button.expand_icon = true
	for look: StringName in [&"normal", &"hover", &"pressed"]:
		var style: StyleBox = button.get_theme_stylebox(look).duplicate()
		style.set_content_margin_all(ICON_MARGIN)
		button.add_theme_stylebox_override(look, style)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.tooltip_text = UiTexts.NAMES[rule].capitalize()
	# Sans focus : la barre d'espace reste la pause.
	button.focus_mode = Control.FOCUS_NONE
	button.toggle_mode = true
	button.button_pressed = _sorter.sort_rules[side] == rule


func _choose(side: int, rule: StringName) -> void:
	_factory.set_sort_rule(_sorter.id, side, rule)
	_fill()
