class_name LinePanel
extends PanelContainer
## Fenêtre de la ligne de camion : trajet, camion, débit, et prochaine étape. Ne modifie rien elle-même.

signal buy_pressed
signal sell_pressed
signal close_pressed
## Rang du site à montrer.
signal place_pressed(index: int)

const WIDTH: float = 372.0
const GAP: int = 10
const SMALL_GAP: int = 6
const BAR_SIZE: Vector2 = Vector2(0.0, 12.0)
const TITLE_SIZE: int = 28
const VALUE_SIZE: int = 26
const BUTTON_MARGIN: Vector2 = Vector2(12, 7)
const HOVER_LIGHT: float = 0.09
const DISABLED_OPACITY: float = 0.45

var _advice: Label
var _line_box: VBoxContainer
var _route: Label
var _state: Label
var _cargo: Label
var _cargo_bar: ProgressBar
var _rate: Label
var _source_stock: Label
var _target_stock: Label
var _buy: Button
var _sell: Button


func setup(place_names: Array[String], truck_cost: int) -> void:
	add_theme_stylebox_override("panel", UiPalette.make_plate(UiPalette.AI_SIGNAL, Vector2(20, 16)))
	custom_minimum_size.x = WIDTH
	var column: VBoxContainer = _add_column(self, GAP)
	UiPalette.add_title(column, "Ligne de camion", TITLE_SIZE)
	_advice = UiPalette.add_label(column, "", 19, UiPalette.SODIUM)
	_advice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_advice.custom_minimum_size.x = WIDTH - 44.0
	_line_box = _add_column(column, SMALL_GAP)
	_route = UiPalette.add_title(_line_box, "", 22)
	_state = UiPalette.add_label(_line_box, "", 18)
	_cargo_bar = ProgressBar.new()
	_cargo_bar.show_percentage = false
	_cargo_bar.custom_minimum_size = BAR_SIZE
	_cargo_bar.add_theme_stylebox_override("background", _make_fill(UiPalette.SHADOW))
	_cargo_bar.add_theme_stylebox_override("fill", _make_fill(UiPalette.AI_SIGNAL))
	_line_box.add_child(_cargo_bar)
	_cargo = _add_row(_line_box, "À bord")
	_rate = _add_row(_line_box, "Dernier voyage")
	_source_stock = _add_row(_line_box, "Quai de chargement")
	_target_stock = _add_row(_line_box, "Quai d'arrivée")
	_buy = _add_button(_line_box, "Acheter le camion   %d crédits" % truck_cost, buy_pressed.emit)
	_sell = _add_button(_line_box, "Revendre le camion   %d crédits" % truck_cost, sell_pressed.emit)
	_add_button(_line_box, "Fermer la ligne", close_pressed.emit)
	var places: HBoxContainer = HBoxContainer.new()
	places.add_theme_constant_override("separation", GAP)
	column.add_child(places)
	for i: int in place_names.size():
		var button: Button = _add_button(places, "Voir : %s" % place_names[i], place_pressed.emit.bind(i))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Prochaine étape conseillée, vide quand tout tourne.
func show_advice(text: String) -> void:
	_advice.text = text
	_advice.visible = text != ""


func show_line(route: String, source_stock: int, target_stock: int, dock_capacity: int) -> void:
	_line_box.show()
	_route.text = route
	_source_stock.text = "%d / %d" % [source_stock, dock_capacity]
	_target_stock.text = "%d / %d" % [target_stock, dock_capacity]


func hide_line() -> void:
	_line_box.hide()


## `items_per_minute` : 0 tant qu'aucun voyage complet n'a été mesuré.
func show_truck(state: String, load_size: int, capacity: int, cargo_names: String, items_per_minute: float, can_sell: bool) -> void:
	_state.text = state
	_cargo_bar.show()
	_cargo_bar.max_value = capacity
	_cargo_bar.value = load_size
	_cargo.text = ("%d / %d   %s" % [load_size, capacity, cargo_names]).strip_edges()
	_rate.text = "%d items / min" % roundi(items_per_minute) if items_per_minute > 0.0 else "pas encore mesuré"
	_buy.hide()
	_sell.visible = can_sell


func show_no_truck(can_pay: bool) -> void:
	_state.text = "Aucun camion sur cette ligne"
	_cargo_bar.hide()
	_cargo.text = "0"
	_rate.text = "0 item / min"
	_buy.show()
	_buy.disabled = not can_pay
	_buy.modulate.a = 1.0 if can_pay else DISABLED_OPACITY
	_sell.hide()


func _add_column(parent: Node, gap: int) -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", gap)
	parent.add_child(column)
	return column


func _add_row(parent: Node, title: String) -> Label:
	var row: HBoxContainer = HBoxContainer.new()
	parent.add_child(row)
	var name_label: Label = UiPalette.add_label(row, title, 18)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return UiPalette.add_label(row, "", 18, UiPalette.AI_SIGNAL)


func _add_button(parent: Node, text: String, action: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 18)
	button.add_theme_color_override("font_color", UiPalette.AI_SIGNAL)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var style: StyleBoxFlat = UiPalette.make_plate(Color.TRANSPARENT, BUTTON_MARGIN)
		style.set_border_width_all(1)
		if state == "hover":
			style.bg_color = style.bg_color.lightened(HOVER_LIGHT)
			style.border_color = UiPalette.AI_SIGNAL
		button.add_theme_stylebox_override(state, style)
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _make_fill(color: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	return style
