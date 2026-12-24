class_name LinePanel
extends PanelContainer
## Fenêtre d'une ligne, camions ou train : trajet, véhicules, débit, et prochaine étape. Ne modifie rien elle-même.

signal buy_pressed
signal close_pressed
## Confier un camion à l'IA, ou rendre un volant à un humain.
signal replace_pressed
signal rehire_pressed
signal repair_pressed
## Rang du site à montrer.
signal place_pressed(index: int)

const WIDTH: float = 372.0
const GAP: int = 10
const SMALL_GAP: int = 6
const TITLE_SIZE: int = 28
const BUTTON_MARGIN: Vector2 = Vector2(12, 7)
const HOVER_LIGHT: float = 0.09
const DISABLED_OPACITY: float = 0.45

var _self_driving_cost: int
var _title: Label
var _advice: Label
var _line_box: VBoxContainer
## Chiffres et achats : repliés d'ordinaire, pour ne pas couvrir l'usine.
var _details: VBoxContainer
var _toggle: Button
var _route: Label
var _problem: Label
var _trucks: Label
var _rate: Label
var _source_stock: Label
var _target_stock: Label
var _drivers: Label
var _repair: Button
var _buy: Button
var _replace: Button
var _rehire: Button
var _close: Button


func setup(place_names: Array[String], self_driving_cost: int) -> void:
	_self_driving_cost = self_driving_cost
	add_theme_stylebox_override("panel", UiPalette.make_plate(UiPalette.AI_SIGNAL, Vector2(20, 16)))
	custom_minimum_size.x = WIDTH
	var column: VBoxContainer = _add_column(self, GAP)
	var head: HBoxContainer = HBoxContainer.new()
	column.add_child(head)
	_title = UiPalette.add_title(head, "Ligne de camions", TITLE_SIZE)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_toggle = _add_button(head, "", func() -> void: set_open(not _details.visible))
	_toggle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_advice = UiPalette.add_label(column, "", 19, UiPalette.SODIUM)
	_advice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_advice.custom_minimum_size.x = WIDTH - 44.0
	_line_box = _add_column(column, SMALL_GAP)
	_route = UiPalette.add_title(_line_box, "", 22)
	_problem = UiPalette.add_label(_line_box, "", 18, UiPalette.SODIUM)
	_problem.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_problem.custom_minimum_size.x = WIDTH - 44.0
	_repair = _add_button(_line_box, "", repair_pressed.emit)
	_details = _add_column(_line_box, SMALL_GAP)
	_trucks = _add_row(_details, "Camions")
	_drivers = _add_row(_details, "Au volant")
	_rate = _add_row(_details, "Débit au mieux")
	_source_stock = _add_row(_details, "Quai de chargement")
	_target_stock = _add_row(_details, "Quai d'arrivée")
	_buy = _add_button(_details, "", buy_pressed.emit)
	_replace = _add_button(_details, "", replace_pressed.emit)
	_rehire = _add_button(_details, "", rehire_pressed.emit)
	_close = _add_button(_details, "", close_pressed.emit)
	var places: HBoxContainer = HBoxContainer.new()
	places.add_theme_constant_override("separation", GAP)
	column.add_child(places)
	for i: int in place_names.size():
		var button: Button = _add_button(places, "Voir : %s" % place_names[i], place_pressed.emit.bind(i))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hide_line()
	set_open(false)


func set_open(is_open: bool) -> void:
	_details.visible = is_open
	_toggle.text = "Réduire" if is_open else "Détails"


func is_open() -> bool:
	return _details.visible


## Prochaine étape conseillée, vide quand tout tourne.
func show_advice(text: String) -> void:
	_advice.text = text
	_advice.visible = text != ""


## `problem` : ce qui bloque la ligne, ou une chaîne vide.
func show_line(route: String, problem: String, is_rail: bool) -> void:
	_title.text = "Ligne de train" if is_rail else "Ligne de camions"
	_get_name(_trucks).text = "À bord" if is_rail else "Camions"
	_get_name(_drivers).text = "Aux commandes" if is_rail else "Au volant"
	_get_name(_source_stock).text = "Gare de chargement" if is_rail else "Quai de chargement"
	_get_name(_target_stock).text = "Gare d'arrivée" if is_rail else "Quai d'arrivée"
	_replace.text = "Confier %s à l'IA   %d crédits" % ["le train" if is_rail else "un camion", _self_driving_cost]
	_rehire.text = "Rendre le train à un humain" if is_rail else "Rendre un volant à un humain"
	_line_box.show()
	_toggle.show()
	_route.text = route
	_problem.text = problem
	_problem.visible = problem != ""


func show_stocks(source_stock: String, target_stock: String) -> void:
	_source_stock.text = source_stock
	_target_stock.text = target_stock


## `refund` : crédits rendus si la ligne ferme.
func show_trucks(count: int, max_count: int, cost: int, items_per_minute: int, can_pay: bool, refund: int) -> void:
	_buy.text = "Ajouter un camion   %d crédits" % cost
	_trucks.text = "%d / %d" % [count, max_count]
	_rate.text = "%d items / min" % items_per_minute
	_buy.visible = count < max_count
	_buy.disabled = not can_pay
	_buy.modulate.a = 1.0 if can_pay else DISABLED_OPACITY
	_close.text = "Fermer la ligne   rend %d crédits" % refund


## `load_text` : chargement à bord, sur la place disponible.
func show_train(load_text: String, items_per_minute: int, refund: int) -> void:
	_trucks.text = load_text
	_rate.text = "%d items / min" % items_per_minute
	_buy.hide()
	_close.text = "Fermer la ligne   rend %d crédits" % refund


## `count` : camions en panne sur la ligne. Le bouton reste visible même quand la fenêtre est réduite.
func show_breakdowns(count: int, cost: int, can_pay: bool) -> void:
	_repair.visible = count > 0
	_repair.text = "Réparer un camion   %d crédits" % cost
	_repair.disabled = not can_pay
	_repair.modulate.a = 1.0 if can_pay else DISABLED_OPACITY


func show_drivers(humans: int, self_driven: int, can_pay: bool) -> void:
	var parts: Array[String] = []
	if humans > 0:
		parts.append("%d %s" % [humans, "humains" if humans > 1 else "humain"])
	if self_driven > 0:
		parts.append("%d par l'IA" % self_driven)
	_drivers.text = ", ".join(parts)
	_replace.visible = humans > 0
	_replace.disabled = not can_pay
	_replace.modulate.a = 1.0 if can_pay else DISABLED_OPACITY
	_rehire.visible = self_driven > 0


func hide_line() -> void:
	_line_box.hide()
	_toggle.hide()


# Intitulé de la ligne où se trouve cette valeur.
static func _get_name(value: Label) -> Label:
	return value.get_parent().get_child(0)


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
