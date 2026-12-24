class_name ResourceStrip
extends PanelContainer
## Bandeau du haut : crédits, énergie, plaques livrées, main-d'œuvre et vitesse.

const ICON_SIDE: float = 38.0
const NUMBER_SIZE: int = 28
const GAP: int = 18

var _credits: Label
var _energy: Label
var _energy_word: Label
var _plates: Label
var _shows_overload: bool = false
var _workers: Label
var _robots: Label
var _speed_sign: SpeedSign
var _speed_word: Label


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", UiPalette.make_plate())
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", GAP)
	add_child(row)
	_credits = _add_figure(row, &"", "crédits")
	_energy = _add_figure(row, &"generator", "énergie")
	_energy_word = _energy.get_parent().get_child(1)
	_plates = _add_figure(row, &"plate", "plaques")
	_workers = _add_figure(row, &"worker", "ouvriers")
	_robots = _add_figure(row, &"robot", "robots")
	_speed_sign = SpeedSign.new()
	_speed_word = _add_figure(row, &"", "").get_parent().get_child(1)
	var column: Node = _speed_word.get_parent()
	column.get_child(0).free()
	column.add_child(_speed_sign)
	column.move_child(_speed_sign, 0)


func show_status(factory: FactorySystem, speed: float) -> void:
	_credits.text = UiTexts.format_number(factory.credits)
	_plates.text = UiTexts.format_number(factory.delivered.get(&"plate", 0))
	_workers.text = str(factory.count_operators(Building.HUMAN))
	_robots.text = str(factory.count_operators(Building.ROBOT))
	(_workers.get_parent().get_child(1) as Label).text = "ouvrier" if factory.count_operators(Building.HUMAN) <= 1 else "ouvriers"
	(_robots.get_parent().get_child(1) as Label).text = "robot" if factory.count_operators(Building.ROBOT) <= 1 else "robots"
	_speed_sign.show_speed(speed)
	_speed_word.text = "pause" if speed == 0.0 else "vitesse ×%d" % roundi(speed)


func show_energy(network: NetworkSystem) -> void:
	var overloaded: bool = network.get_energy_ratio() < 1.0
	var balance: Vector2i = network.get_energy_balance()
	_energy.text = "%d / %d" % [balance.x, balance.y]
	_energy_word.text = "surcharge" if overloaded else "énergie"
	if overloaded == _shows_overload:
		return
	_shows_overload = overloaded
	var color: Color = UiPalette.SODIUM if overloaded else UiPalette.AI_SIGNAL
	_energy.add_theme_color_override("font_color", color)
	_energy_word.add_theme_color_override("font_color", UiPalette.SODIUM if overloaded else UiPalette.FOG)


func _add_figure(row: HBoxContainer, icon: StringName, word: String) -> Label:
	var cell: HBoxContainer = HBoxContainer.new()
	cell.add_theme_constant_override("separation", 9)
	row.add_child(cell)
	if icon != &"":
		UiPalette.add_icon(cell, icon, ICON_SIDE)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", -4)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	cell.add_child(column)
	var number: Label = UiPalette.add_title(column, "0", NUMBER_SIZE)
	UiPalette.add_label(column, word, UiPalette.SMALL_SIZE)
	return number


## Chevrons de la vitesse, ou deux barres en pause.
class SpeedSign:
	extends Control

	const STEP: float = 13.0
	const SIDE: float = 16.0
	const TOP: float = 10.0
	const MAXIMUM: int = 5

	var _shown: int = -1

	func _init() -> void:
		custom_minimum_size = Vector2(76, 34)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_speed(speed: float) -> void:
		if roundi(speed) != _shown:
			_shown = roundi(speed)
			queue_redraw()

	func _draw() -> void:
		if _shown == 0:
			for x: float in [1.0, 10.0]:
				draw_rect(Rect2(x, TOP, 5.0, SIDE), UiPalette.SODIUM)
			return
		for i: int in mini(_shown, MAXIMUM):
			var x: float = 2.0 + i * STEP
			draw_polyline([Vector2(x, TOP), Vector2(x + SIDE / 2.0, TOP + SIDE / 2.0), Vector2(x, TOP + SIDE)], UiPalette.AI_SIGNAL, 3.0, true)
