class_name MistrustGauge
extends Control
## Jauge de méfiance : un village la nuit. Chaque fenêtre qui s'allume est quelqu'un qui ne dort plus.
## Puis des silhouettes s'y postent, et suivent le curseur des yeux.
##
## Se lit sans la couleur : nombre de fenêtres, pourcentage, mot du palier, seuils écrits sous les maisons.

## Pas des fenêtres et marges d'une façade, en pixels.
const PITCH: Vector2 = Vector2(27, 31)
const WINDOW: Vector2 = Vector2(19, 23)
const FACADE_SIDE: float = 9.0
const FACADE_FOOT: float = 8.0
const FACADE_HEAD: float = 7.0
const HOUSE_GAP: float = 13.0
const ROOF_HEIGHTS: Array[float] = [20.0, 7.0, 24.0, 30.0]
const SKY_HEIGHT: float = 142.0
const GROUND_HEIGHT: float = 32.0
const FIGURE_WIDTH: float = 138.0
const FIGURE_LEFT: float = 16.0
const WORD_SIZE: int = 16
const NUMBER_SIZE: int = 44
const WORDS: Array[String] = ["ils dorment", "ils parlent", "ils cherchent", "ils viennent"]

## Part des fenêtres allumées où quelqu'un se tient, selon le palier.
const WATCHERS: Array[float] = [0.0, 0.34, 0.7, 1.0]
const EYES_LEVEL: int = 3
const GAZE_REACH: Vector2 = Vector2(3.4, 1.4)
## Distance du curseur, en pixels, à laquelle les têtes sont tournées à fond.
const GAZE_DISTANCE: float = 260.0
## Chacun réagit avec son propre retard.
const GAZE_SPEED: Vector2 = Vector2(1.6, 5.0)
const BLINK_EVERY: float = 5.3
const BLINK_SECONDS: float = 0.13
const LIGHT_SPEED: float = 3.5
## Au passage d'un seuil, tout s'éteint d'un coup, puis se rallume.
const HUSH_SECONDS: float = 0.55
const CHANGE_SECONDS: float = 2.6
const NOTABLE_CHANGE: float = 0.5

const WALL: Color = Color(0.125, 0.14, 0.155)
const ROOF: Color = Color(0.085, 0.095, 0.105)
const DARK_GLASS: Color = Color(0.2, 0.245, 0.25)
const LIGHT_TOP: Color = Color("f0b45c")
const LIGHT_FOOT: Color = Color("c97a2b")
const PERSON: Color = Color(0.07, 0.055, 0.045)
const FRAME: Color = Color(0.06, 0.066, 0.073)
const EYES: Color = Color("ffd9a0")

var _village: MistrustVillage
var _facades: Control = Control.new()
var _value: float = 0.0
var _scar: float = 0.0
var _level: int = 0
## Par fenêtre, dans l'ordre des maisons.
var _places: Array[Rect2] = []
var _houses: Array[Rect2] = []
var _lights: PackedFloat32Array = []
var _gazes: PackedVector2Array = []
var _watchers: PackedFloat32Array = []
var _clock: float = 0.0
var _hush_left: float = 0.0
var _change: float = 0.0
var _change_left: float = 0.0


func setup(thresholds: Array[float], value: float, scar: float) -> void:
	_village = MistrustVillage.new(thresholds)
	if not _village.is_valid():
		push_error("La jauge de méfiance attend %d seuils." % (MistrustVillage.HOUSES.size() - 1))
		hide()
		set_process(false)
		return
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place_windows()
	custom_minimum_size = Vector2(_houses.back().end.x + HOUSE_GAP, SKY_HEIGHT + GROUND_HEIGHT)
	_value = value
	_scar = scar
	_level = _village.get_level(value)
	var index: int = 0
	for house: int in _houses.size():
		for window: int in MistrustVillage.HOUSES[house].size():
			_lights[index] = _village.get_light(house, window, value)
			_watchers[index] = 1.0 if _is_watched(index) else 0.0
			index += 1
	_facades.show_behind_parent = true
	_facades.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wear: ShaderMaterial = ShaderMaterial.new()
	wear.shader = preload("res://ui/hud/facade.gdshader")
	wear.set_shader_parameter("wear_noise", FactoryMaterials.NOISE)
	_facades.material = wear
	_facades.draw.connect(_draw_facades)
	add_child(_facades)
	Events.mistrust_changed.connect(_on_mistrust_changed)
	Events.mistrust_threshold_crossed.connect(_on_threshold_crossed)


## À appeler à chaque image : une partie reprise ou une part définitive qui monte n'envoie pas de signal.
func show_mistrust(value: float, scar: float) -> void:
	_value = value
	_scar = scar
	_level = _village.get_level(value) if _village.is_valid() else 0


func _process(delta: float) -> void:
	if _village == null:
		return
	_clock += delta
	_hush_left = maxf(_hush_left - delta, 0.0)
	_change_left = maxf(_change_left - delta, 0.0)
	if _change_left == 0.0:
		_change = 0.0
	var mouse: Vector2 = get_local_mouse_position()
	var index: int = 0
	for house: int in _houses.size():
		for window: int in MistrustVillage.HOUSES[house].size():
			var target: float = 0.0 if _hush_left > 0.0 else _village.get_light(house, window, _value)
			# La nuit tombe d'un coup, la lumière revient en douceur.
			_lights[index] = 0.0 if _hush_left > 0.0 else lerpf(target, _lights[index], exp(-LIGHT_SPEED * delta))
			_watchers[index] = move_toward(_watchers[index], 1.0 if _is_watched(index) else 0.0, delta)
			var toward: Vector2 = (mouse - _places[index].get_center()) / GAZE_DISTANCE
			var speed: float = lerpf(GAZE_SPEED.x, GAZE_SPEED.y, _get_chance(index + 50))
			_gazes[index] = toward.limit_length().lerp(_gazes[index], exp(-speed * delta))
			index += 1
	queue_redraw()


func _draw() -> void:
	if _village == null:
		return
	var index: int = 0
	for house: int in _houses.size():
		for window: int in MistrustVillage.HOUSES[house].size():
			_draw_window(index, _village.is_scarred(house, window, _scar))
			index += 1
	_draw_ground()


func _draw_window(index: int, scarred: bool) -> void:
	var place: Rect2 = _places[index]
	var light: float = _lights[index]
	var top: Color = DARK_GLASS.lerp(LIGHT_TOP, light)
	var foot: Color = DARK_GLASS.darkened(0.3).lerp(LIGHT_FOOT, light)
	draw_polygon(_get_corners(place), [top, top, foot, foot])
	var presence: float = _watchers[index] * light
	if presence > 0.01:
		_draw_person(place, _gazes[index], presence)
	# Croisillon, devant la personne.
	if presence < 0.5:
		draw_rect(Rect2(place.get_center().x - 0.75, place.position.y, 1.5, place.size.y), FRAME)
		draw_rect(Rect2(place.position.x, place.position.y + place.size.y * 0.4, place.size.x, 1.5), FRAME)
	draw_rect(place, FRAME, false, 2.0)
	# Barreau cloué : cette fenêtre-là ne s'éteindra plus.
	if scarred:
		var y: float = place.end.y + 1.0
		draw_rect(Rect2(place.position.x - 3.0, y, place.size.x + 6.0, 3.0), UiPalette.SODIUM)


func _draw_person(place: Rect2, gaze: Vector2, presence: float) -> void:
	var color: Color = Color(PERSON, presence)
	var foot: float = place.end.y - 1.0
	var middle: float = place.get_center().x
	var shoulders: float = foot - 6.0 + (1.0 - presence) * 4.0
	var lean: Vector2 = gaze * GAZE_REACH
	draw_colored_polygon(PackedVector2Array([
			Vector2(middle - 7.0, foot), Vector2(middle - 6.0 + lean.x * 0.3, shoulders + 1.5),
			Vector2(middle - 2.5 + lean.x * 0.5, shoulders - 1.0), Vector2(middle + 2.5 + lean.x * 0.5, shoulders - 1.0),
			Vector2(middle + 6.0 + lean.x * 0.3, shoulders + 1.5), Vector2(middle + 7.0, foot)]), color)
	var head: Vector2 = Vector2(middle + lean.x, shoulders - 4.5 + lean.y * 0.6)
	draw_circle(head, 4.3, color, true, -1.0, true)
	# Tous clignent en même temps.
	if _level >= EYES_LEVEL and fposmod(_clock, BLINK_EVERY) > BLINK_SECONDS:
		for side: float in [-1.6, 1.6]:
			draw_circle(head + Vector2(side, -0.4) + lean * 0.45, 0.85, Color(EYES, presence), true, -1.0, true)


func _draw_ground() -> void:
	var font: Font = get_theme_default_font()
	var baseline: float = SKY_HEIGHT + 21.0
	var word_color: Color = UiPalette.SODIUM if _level > 0 else UiPalette.AI_SIGNAL
	draw_string(font, Vector2(FIGURE_LEFT, baseline), WORDS[_level], HORIZONTAL_ALIGNMENT_LEFT, -1, WORD_SIZE + 2, word_color)
	for house: int in range(1, _houses.size()):
		var left: float = _houses[house].position.x
		var color: Color = UiPalette.SODIUM if house <= _level else UiPalette.FOG
		draw_rect(Rect2(left, SKY_HEIGHT + 4.0, 2.0, GROUND_HEIGHT - 10.0), color)
		draw_string(font, Vector2(left + 7.0, baseline), str(roundi(_village.get_threshold(house))), HORIZONTAL_ALIGNMENT_LEFT, -1, WORD_SIZE, color)
	var number: String = "%d %%" % roundi(_value)
	draw_string(UiPalette.TITLE_FONT, Vector2(FIGURE_LEFT, SKY_HEIGHT - 26.0), number, HORIZONTAL_ALIGNMENT_LEFT, -1, NUMBER_SIZE, UiPalette.AI_SIGNAL)
	draw_string(UiPalette.TITLE_FONT, Vector2(FIGURE_LEFT, SKY_HEIGHT - 68.0), "MÉFIANCE", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UiPalette.FOG)
	if absf(_change) >= NOTABLE_CHANGE:
		var shown: Color = Color(UiPalette.SODIUM if _change > 0.0 else UiPalette.FOG, minf(_change_left, 1.0))
		draw_string(UiPalette.TITLE_FONT, Vector2(FIGURE_LEFT, SKY_HEIGHT - 4.0), "%+d" % roundi(_change), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, shown)
	elif _scar >= 0.5:
		draw_string(font, Vector2(FIGURE_LEFT, SKY_HEIGHT - 6.0), "dont %d %% à vie" % roundi(_scar), HORIZONTAL_ALIGNMENT_LEFT, -1, WORD_SIZE, UiPalette.FOG)


func _draw_facades() -> void:
	var width: float = custom_minimum_size.x
	_facades.draw_rect(Rect2(0, SKY_HEIGHT, width, GROUND_HEIGHT), UiPalette.PLATE)
	_facades.draw_rect(Rect2(0, SKY_HEIGHT - 86.0, FIGURE_WIDTH, 86.0), UiPalette.PLATE)
	for house: int in _houses.size():
		var wall: Rect2 = _houses[house]
		_facades.draw_rect(wall, WALL)
		var roof: PackedVector2Array = _get_roof(house, wall)
		_facades.draw_colored_polygon(roof, ROOF)
		roof.append(roof[0])
		_facades.draw_polyline(roof, ROOF, 1.5, true)
		_facades.draw_rect(Rect2(wall.position.x, wall.end.y - 3.0, wall.size.x, 3.0), ROOF)


func _get_roof(house: int, wall: Rect2) -> PackedVector2Array:
	var left: float = wall.position.x - 4.0
	var right: float = wall.end.x + 4.0
	var eaves: float = wall.position.y
	var top: float = eaves - ROOF_HEIGHTS[house]
	match house:
		0:
			return [Vector2(left, eaves), Vector2(wall.get_center().x, top), Vector2(right, eaves)]
		1:
			# Toit plat et cheminée.
			var stack: float = wall.end.x - 26.0
			return [Vector2(left, eaves), Vector2(left, top), Vector2(stack, top), Vector2(stack, top - 15.0),
					Vector2(stack + 11.0, top - 15.0), Vector2(stack + 11.0, top), Vector2(right, top), Vector2(right, eaves)]
		2:
			return [Vector2(left, eaves), Vector2(left + 24.0, top), Vector2(right - 24.0, top), Vector2(right, eaves)]
	return [Vector2(left, eaves), Vector2(wall.get_center().x, top), Vector2(right, eaves)]


func _place_windows() -> void:
	var left: float = FIGURE_WIDTH + HOUSE_GAP
	for windows: Array in MistrustVillage.HOUSES:
		var extent: Vector2 = Vector2.ZERO
		for window: Vector2 in windows:
			extent = extent.max(window)
		var size_px: Vector2 = extent * PITCH + WINDOW + Vector2(FACADE_SIDE * 2.0, FACADE_FOOT + FACADE_HEAD)
		var wall: Rect2 = Rect2(Vector2(left, SKY_HEIGHT - size_px.y), size_px)
		_houses.append(wall)
		for window: Vector2 in windows:
			_places.append(Rect2(Vector2(wall.position.x + FACADE_SIDE + window.x * PITCH.x,
					wall.end.y - FACADE_FOOT - WINDOW.y - window.y * PITCH.y), WINDOW))
		left = wall.end.x + HOUSE_GAP
	_lights.resize(_places.size())
	_watchers.resize(_places.size())
	_gazes.resize(_places.size())


func _is_watched(index: int) -> bool:
	return _lights[index] > MistrustVillage.FIRST_GLOW and _get_chance(index) < WATCHERS[_level]


# Hasard fixe : la même fenêtre garde le même habitant.
func _get_chance(index: int) -> float:
	return fposmod(sin(index * 12.9898 + 4.1) * 43758.5453, 1.0)


func _get_corners(place: Rect2) -> PackedVector2Array:
	return [place.position, Vector2(place.end.x, place.position.y), place.end, Vector2(place.position.x, place.end.y)]


func _on_mistrust_changed(_scope: StringName, old_value: float, new_value: float) -> void:
	# Les livraisons font baisser la jauge à petits pas : seuls les vrais événements s'annoncent.
	if absf(new_value - old_value) >= NOTABLE_CHANGE:
		_change += new_value - old_value
		_change_left = CHANGE_SECONDS


func _on_threshold_crossed(_threshold: float, rising: bool) -> void:
	if rising:
		_hush_left = HUSH_SECONDS
