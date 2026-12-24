class_name RegionMap
extends Control
## Feuille de la région, dessinée comme une carte d'état-major : relief, autoroute, voie ferrée et les lieux, avec les
## bâtiments qui s'y trouvent vraiment et les camions là où ils roulent. Un clic choisit un lieu.

signal place_chosen(place: int)

const LAND: Color = Color("2b2f30")
const CONTOUR: Color = Color(0.725, 0.741, 0.722, 0.13)
const ASPHALT: Color = Color("4a4f50")
const PLATE: Color = Color("363b3c")
const VILLAGE_PLATE: Color = Color("3d4034")
const QUARRY_PLATE: Color = Color("3b3835")
const DEPOSIT: Color = Color("a85a36")
const FONT: FontFile = UiPalette.TITLE_FONT
const TEXT_FONT: FontFile = preload("res://assets/polices/atkinson_hyperlegible_next.ttf")

## Tout ce qui suit est en unités de la feuille.
const ROAD_WIDTH: float = 2.3
const EDGE_INSET: float = 0.28
const LINE_WIDTH: float = 0.13
const DASH: Vector2 = Vector2(1.3, 1.5)
const RAIL_GAUGE: float = 0.72
const TIE: Vector2 = Vector2(0.95, 1.5)
const TRUCK: Vector2 = Vector2(2.0, 0.95)
const CONTOUR_STEP: float = 2.0
const CONTOUR_LEVELS: PackedFloat32Array = [-0.3, -0.16, -0.02, 0.12, 0.26, 0.4]
## Grossissement quand on plonge dans un lieu.
const DIVE_ZOOM: float = 5.5

const NAME_SIZE: int = 34
const DETAIL_SIZE: int = 19

var plan: RegionPlan
## Lieu où se trouve la caméra, et lieu sous le curseur (-1 : aucun).
var current: int = 0
var hovered: int = -1
## 0 : la feuille entière, 1 : au plus près de `target`.
var dive: float = 0.0
var target: int = 0

var _factory: FactorySystem
var _network: NetworkSystem
var _transport: TransportSystem
var _contours: PackedVector2Array = []


func setup(factory: FactorySystem, network: NetworkSystem, transport: TransportSystem) -> void:
	_factory = factory
	_network = network
	_transport = transport
	plan = RegionPlan.new(factory.zone)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	_contours = _trace_contours()


func _gui_input(event: InputEvent) -> void:
	if dive > 0.0:
		return
	if event is InputEventMouseMotion:
		hovered = plan.find_place(_to_sheet((event as InputEventMouseMotion).position))
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hovered >= 0 else Control.CURSOR_ARROW
	elif event is InputEventMouseButton and event.is_pressed() and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var place: int = plan.find_place(_to_sheet((event as InputEventMouseButton).position))
		if place >= 0:
			place_chosen.emit(place)
			accept_event()


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), LAND)
	var sheet: Transform2D = _get_sheet()
	draw_set_transform_matrix(sheet)
	draw_multiline(_contours, CONTOUR, 0.16)
	for rail: PackedVector2Array in plan.rails:
		_draw_rail(rail)
	for road: PackedVector2Array in plan.roads:
		draw_polyline(road, ASPHALT, ROAD_WIDTH, true)
	for road: PackedVector2Array in plan.roads:
		_draw_lanes(road)
	_draw_trucks()
	for place: int in plan.places.size():
		_draw_place(place)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	for rail: PackedVector2Array in plan.rails:
		_write(sheet * (RegionPlan.walk(rail, 0.5).origin + Vector2(0.0, 2.4)), "Voie ferrée à l'abandon", DETAIL_SIZE, UiPalette.SODIUM, TEXT_FONT)
	for road: PackedVector2Array in plan.roads:
		_write(sheet * (RegionPlan.walk(road, 0.5).origin + Vector2(ROAD_WIDTH + 4.2, 0.0)), "Autoroute", DETAIL_SIZE, UiPalette.FOG, TEXT_FONT)
	for place: int in plan.places.size():
		_write_place(sheet, place)


# --- Repères ---

func _get_scale() -> float:
	return minf(size.x / RegionPlan.SHEET.x, size.y / RegionPlan.SHEET.y)


# Feuille vers écran, plongée comprise : le lieu visé glisse vers le milieu de l'écran en grossissant.
func _get_sheet() -> Transform2D:
	var zoom: float = _get_scale() * lerpf(1.0, DIVE_ZOOM, dive * dive)
	var share: float = 1.0 - pow(1.0 - dive, 2.0)
	var center: Vector2 = (RegionPlan.SHEET / 2.0).lerp(plan.places[target], share)
	return Transform2D(0.0, Vector2.ONE * zoom, 0.0, size / 2.0 - center * zoom)


func _to_sheet(point: Vector2) -> Vector2:
	return _get_sheet().affine_inverse() * point


# --- Dessin ---

func _draw_lanes(road: PackedVector2Array) -> void:
	for side: float in [-1.0, 1.0]:
		draw_polyline(_shift(road, side * (ROAD_WIDTH / 2.0 - EDGE_INSET)), Color(UiPalette.FOG, 0.55), LINE_WIDTH, true)
	var length: float = RegionPlan.get_length(road)
	var at: float = 0.0
	while at + DASH.x < length:
		draw_line(RegionPlan.walk(road, at / length).origin, RegionPlan.walk(road, (at + DASH.x) / length).origin, UiPalette.FOG, LINE_WIDTH, true)
		at += DASH.x + DASH.y


# Deux rails et leurs traverses, avec des manques : aucun train n'y roule encore.
func _draw_rail(rail: PackedVector2Array) -> void:
	var length: float = RegionPlan.get_length(rail)
	for i: int in int(length / TIE.y):
		if i % 7 == 4:
			continue
		var tie: Transform2D = RegionPlan.walk(rail, i * TIE.y / length)
		draw_line(tie * Vector2(0.0, -TIE.x), tie * Vector2(0.0, TIE.x), Color(UiPalette.RUST, 0.75), 0.34, true)
	for side: float in [-1.0, 1.0]:
		draw_polyline(_shift(rail, side * RAIL_GAUGE / 2.0), UiPalette.STEEL, LINE_WIDTH, true)


# Un camion plein est un rectangle plein, un camion vide un contour : la forme se lit sans la couleur.
func _draw_trucks() -> void:
	for line: TransportLine in _transport.lines:
		for truck: Truck in line.trucks:
			if truck.state == Truck.WAITING:
				continue
			var length: float = line.get_length()
			var is_back: bool = truck.position > length
			var at: float = 2.0 * length - truck.position if is_back else truck.position
			var index: int = clampi(int(at), 0, line.road.size() - 1)
			var next: Vector2i = line.road[mini(index + 1, line.road.size() - 1)]
			var cell: Vector2 = Vector2(line.road[index]).lerp(Vector2(next), at - index)
			var place: Transform2D = plan.find_road_place(cell)
			if place == Transform2D.IDENTITY:
				continue
			var goes_west: bool = (next.x < line.road[index].x) != is_back
			var lane: Vector2 = place * Vector2(0.0, -ROAD_WIDTH / 4.0 if goes_west else ROAD_WIDTH / 4.0)
			var body: PackedVector2Array = Transform2D(place.get_rotation(), lane) * PackedVector2Array([
				-TRUCK / 2.0, Vector2(TRUCK.x, -TRUCK.y) / 2.0, TRUCK / 2.0, Vector2(-TRUCK.x, TRUCK.y) / 2.0, -TRUCK / 2.0])
			if truck.count_cargo() > 0:
				draw_colored_polygon(body.slice(0, 4), UiPalette.AI_SIGNAL)
			else:
				draw_colored_polygon(body.slice(0, 4), LAND)
				draw_polyline(body, UiPalette.AI_SIGNAL, 0.18, true)


func _draw_place(place: int) -> void:
	var frame: Rect2 = plan.get_frame(place)
	var site: Rect2i = plan.get_site(place)
	var kind: StringName = _factory.zone.site_kinds[plan.sites[place]]
	draw_rect(Rect2(frame.position + Vector2(0.5, 0.7), frame.size), Color(0.0, 0.0, 0.0, 0.35))
	draw_rect(frame, {Zone.QUARRY_KIND: QUARRY_PLATE, Zone.VILLAGE_KIND: VILLAGE_PLATE}.get(kind, PLATE))
	for deposits: Dictionary[Vector2i, bool] in [_factory.zone.deposits, _factory.zone.silicon_deposits]:
		var color: Color = DEPOSIT if deposits == _factory.zone.deposits else UiPalette.GLASS
		for cell: Vector2i in deposits:
			if site.has_point(cell):
				draw_circle(plan.get_spot(place, cell), RegionPlan.CELL * 0.42, color, true, -1.0, true)
	for building: Building in _factory.buildings.values():
		if site.has_point(building.cell):
			_draw_building(plan.get_spot(place, building.cell), building)
	var is_near: bool = place == hovered
	draw_rect(frame, UiPalette.AI_SIGNAL if is_near else UiPalette.STEEL, false, 0.34 if is_near else 0.18, true)
	if place == current:
		_draw_corners(frame.grow(1.1))


# Maison : losange ambre, blanc une fois éclairée par l'usine. Le reste : carré, plein s'il est relié au noyau.
func _draw_building(spot: Vector2, building: Building) -> void:
	var half: float = RegionPlan.CELL * 0.36
	var is_online: bool = _network.is_online(building)
	if building.type.id == VillageSystem.HOUSE:
		is_online = _is_lit(building)
		draw_colored_polygon(PackedVector2Array([spot + Vector2(0, -half * 1.3), spot + Vector2(half * 1.3, 0), spot + Vector2(0, half * 1.3), spot + Vector2(-half * 1.3, 0)]),
				UiPalette.AI_SIGNAL if is_online else UiPalette.SODIUM)
		return
	draw_rect(Rect2(spot - Vector2.ONE * half, Vector2.ONE * half * 2.0), UiPalette.AI_SIGNAL if is_online else UiPalette.STEEL)


func _draw_corners(frame: Rect2) -> void:
	const ARM: float = 2.2
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
		var point: Vector2 = frame.position + frame.size * corner
		var inward: Vector2 = Vector2.ONE - corner * 2.0
		draw_polyline(PackedVector2Array([point + Vector2(inward.x * ARM, 0), point, point + Vector2(0, inward.y * ARM)]), UiPalette.AI_SIGNAL, 0.4, true)


# Les textes gardent leur taille pendant la plongée et s'effacent.
func _write_place(sheet: Transform2D, place: int) -> void:
	var frame: Rect2 = sheet * plan.get_frame(place)
	var under: Vector2 = Vector2(frame.get_center().x, frame.end.y + NAME_SIZE + 12.0)
	_write(under, plan.get_title(place), NAME_SIZE, UiPalette.AI_SIGNAL, FONT)
	_write(under + Vector2(0.0, DETAIL_SIZE + 9.0), describe(place), DETAIL_SIZE, UiPalette.FOG, TEXT_FONT)


func describe(place: int) -> String:
	var site: Rect2i = plan.get_site(place)
	var machines: int = 0
	var docks: int = 0
	var houses: int = 0
	var lit: int = 0
	for building: Building in _factory.buildings.values():
		if not site.has_point(building.cell):
			continue
		if building.type.id == VillageSystem.HOUSE:
			houses += 1
			lit += 1 if _is_lit(building) else 0
		elif building.is_dock():
			docks += 1
		elif building.is_machine():
			machines += 1
	if houses > 0:
		return "%d maisons, %d éclairées   %s" % [houses, lit, _count(docks, "quai")]
	return "%s   %s" % [_count(machines, "machine"), _count(docks, "quai")]


# Même règle que VillageSystem : un réseau en surcharge n'éclaire personne.
func _is_lit(house: Building) -> bool:
	return _network.is_online(house) and _network.get_energy_ratio() >= 1.0


static func _count(amount: int, word: String) -> String:
	return "%d %s%s" % [amount, word, "s" if amount > 1 else ""]


# Texte centré sur `base`, avec un contour couleur de terre pour rester lisible au-dessus d'une route.
func _write(base: Vector2, text: String, font_size: int, color: Color, font: Font) -> void:
	var opacity: float = clampf(1.0 - dive * 3.0, 0.0, 1.0)
	if opacity == 0.0:
		return
	var from: Vector2 = base - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x / 2.0, 0.0)
	draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 10, Color(LAND, opacity))
	draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(color, opacity))


static func _shift(path: PackedVector2Array, offset: float) -> PackedVector2Array:
	var moved: PackedVector2Array = []
	for i: int in path.size():
		var way: Vector2 = path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]
		moved.append(path[i] + way.orthogonal().normalized() * offset)
	return moved


# Courbes de niveau d'un relief tiré d'un bruit, calculées une fois : segments d'égale hauteur, carreau par carreau.
static func _trace_contours() -> PackedVector2Array:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = 4
	noise.frequency = 0.016
	var lines: PackedVector2Array = []
	var margin: Vector2 = RegionPlan.SHEET * 0.3
	var count: Vector2i = Vector2i((RegionPlan.SHEET + margin * 2.0) / CONTOUR_STEP)
	for x: int in count.x:
		for y: int in count.y:
			var origin: Vector2 = Vector2(x, y) * CONTOUR_STEP - margin
			var corners: PackedVector2Array = [origin, origin + Vector2(CONTOUR_STEP, 0), origin + Vector2.ONE * CONTOUR_STEP, origin + Vector2(0, CONTOUR_STEP)]
			for level: float in CONTOUR_LEVELS:
				var crossings: PackedVector2Array = []
				for i: int in 4:
					var a: float = noise.get_noise_2dv(corners[i]) - level
					var b: float = noise.get_noise_2dv(corners[(i + 1) % 4]) - level
					if (a < 0.0) != (b < 0.0):
						crossings.append(corners[i].lerp(corners[(i + 1) % 4], a / (a - b)))
				if crossings.size() == 2:
					lines.append_array(crossings)
	return lines
