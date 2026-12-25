class_name RegionView
extends CanvasLayer
## Ouvre la maquette de la région et fait voyager la caméra : on recule jusqu'à la maquette, puis on plonge dans le lieu.
## Le jeu continue partout pendant ce temps.

const LAYER: int = 5
const OPEN_SECONDS: float = 0.9
const DIVE_SECONDS: float = 1.0
## Part du mouvement pendant laquelle la maquette laisse voir le jeu.
const FADE_START: float = 0.72
const VIEW_DISTANCE: float = 24.0
const TITLE_SIZE: int = 40
const EDGE: int = 28
const TOP: int = 24
const BUTTON_SIZE: int = 26

var map: RegionMap = RegionMap.new()

var _camera: Node3D
var _tween: Tween
var _hint: Label
## Plaque toujours visible en haut de l'écran : le lieu montré, et un clic pour ouvrir la maquette.
var _button: Button = Button.new()


func setup(factory: FactorySystem, network: NetworkSystem, transport: TransportSystem, simulation: Simulation, camera: Node3D) -> void:
	layer = LAYER
	_camera = camera
	map.setup(factory, network, transport, simulation)
	map.theme = preload("res://ui/theme/theme.tres")
	map.place_chosen.connect(travel)
	add_child(map)
	var heading: MarginContainer = MarginContainer.new()
	for side: String in ["left", "top"]:
		heading.add_theme_constant_override("margin_" + side, EDGE)
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map.add_child(heading)
	var plate: PanelContainer = UiPalette.make_panel(UiPalette.make_plate(UiPalette.AI_SIGNAL, Vector2(20, 12)))
	heading.add_child(plate)
	var column: VBoxContainer = VBoxContainer.new()
	plate.add_child(column)
	UiPalette.add_title(column, "Ma région", TITLE_SIZE)
	_hint = UiPalette.add_label(column, "Clic sur un lieu : m'y rendre   %s : rester ici" % UiTexts.get_key(&"open_region"))
	map.visibility_changed.connect(_hide_factory)
	map.hide()
	_button.theme = map.theme
	_button.focus_mode = Control.FOCUS_NONE
	_button.add_theme_font_override("font", UiPalette.TITLE_FONT)
	_button.add_theme_font_size_override("font_size", BUTTON_SIZE)
	for state: String in ["normal", "hover", "pressed"]:
		_button.add_theme_stylebox_override(state, UiPalette.make_plate(UiPalette.AI_SIGNAL if state != "normal" else UiPalette.STEEL, Vector2(22, 10)))
	_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, TOP)
	_button.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_button.pressed.connect(toggle)
	add_child(_button)
	move_child(_button, 0)


func _process(_delta: float) -> void:
	if not is_open():
		_button.text = "%s     %s : ma région" % [map.plan.get_title(_find_place()), UiTexts.get_key(&"open_region")]


func is_open() -> bool:
	return map.visible


func _find_place() -> int:
	return map.plan.find_nearest(Vector2(_camera.position.x, _camera.position.z))


## Ouvre la maquette depuis le lieu que montre la caméra, ou la referme sans bouger.
func toggle() -> void:
	if _tween != null and _tween.is_running():
		return
	if is_open():
		_move(1.0, DIVE_SECONDS).tween_callback(map.hide)
		return
	map.current = _find_place()
	map.target = map.current
	map.hovered = -1
	map.show()
	_show_dive(1.0)
	_move(0.0, OPEN_SECONDS)


## Rend la caméra dans ce lieu. Feuille fermée, elle s'ouvre au passage : on voit d'où l'on part et où l'on va.
func travel(place: int) -> void:
	if _tween != null and _tween.is_running():
		return
	if not is_open():
		toggle()
		_tween.tween_callback(_dive_into.bind(place))
	else:
		_dive_into(place)


func _dive_into(place: int) -> void:
	map.target = place
	map.current = place
	place_camera(place)
	_move(1.0, DIVE_SECONDS).tween_callback(map.hide)


## Place la caméra sans animation, au début d'une partie par exemple.
func place_camera(place: int) -> void:
	var center: Vector2 = Rect2(map.plan.get_site(place)).get_center() - Vector2.ONE * 0.5
	_camera.jump_to(Vector3(center.x, 0.0, center.y), VIEW_DISTANCE, map.plan.get_view_bounds(place))


func _exit_tree() -> void:
	get_viewport().disable_3d = false


func _move(goal: float, seconds: float) -> Tween:
	_tween = create_tween()
	_tween.tween_method(_show_dive, map.dive, goal, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN if goal > 0.0 else Tween.EASE_OUT)
	return _tween


func _show_dive(dive: float) -> void:
	map.dive = dive
	map.place_camera()
	map.modulate.a = 1.0 - smoothstep(FADE_START, 1.0, dive)
	_hide_factory()


# Derrière la carte pleine, inutile de dessiner aussi l'usine.
func _hide_factory() -> void:
	if is_inside_tree():
		get_viewport().disable_3d = map.visible and map.dive < FADE_START
