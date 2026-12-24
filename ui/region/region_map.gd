class_name RegionMap
extends Control
## Carte de la région : la maquette en 3D (RegionModel) dans sa propre fenêtre, et les noms des lieux par-dessus.
## Un clic choisit un lieu. La fenêtre ne se dessine que lorsqu'elle se voit.

signal place_chosen(place: int)

const FONT: FontFile = UiPalette.TITLE_FONT
const TEXT_FONT: FontFile = preload("res://assets/polices/atkinson_hyperlegible_next.ttf")
const NAME_SIZE: int = 36
const DETAIL_SIZE: int = 20
const OUTLINE: int = 12
## Écart entre un lieu et son nom, sur la feuille ; plus grand là où passe la voie ferrée.
const LABEL_GAP: float = 2.6
const LABEL_GAP_RAIL: float = 7.6
## Le nom d'un lieu à embranchement s'écarte de la voie qui en part.
const LABEL_SHIFT: float = 11.0
## Marge d'un lieu où un clic compte encore, sur la feuille.
const CLICK_MARGIN: float = 3.0

const FOV: float = 32.0
const PITCH_DEGREES: float = 41.0
## Point du sol au milieu de l'écran, et largeur de région que l'image doit montrer.
const CENTER: Vector2 = Vector2(82.0, 42.0)
const SHOWN_WIDTH: float = 139.0
const SHOWN_HEIGHT: float = 70.0
## La vue suit un peu la souris : on sent le relief.
const SWAY: Vector2 = Vector2(5.0, 2.5)
const SWAY_EASE: float = 3.0
## Plongée : la maquette finit vue comme le jeu voit le lieu.
const DIVE_DISTANCE: float = 26.0
const DIVE_PITCH_DEGREES: float = 54.0

const SUN_ANGLES: Vector3 = Vector3(-38.0, 48.0, 0.0)
const SUN_COLOR: Color = Color(0.96, 0.93, 0.86)
const SUN_ENERGY: float = 1.7
const SHADOW_REACH: float = 260.0
const FOG_DENSITY: float = 0.0009
const AMBIENT_ENERGY: float = 0.62

var plan: RegionPlan
## Lieu où se trouve la caméra, et lieu sous le curseur (-1 : aucun).
var current: int = 0
var hovered: int = -1
## 0 : la région entière, 1 : au plus près de `target`.
var dive: float = 0.0
var target: int = 0

var _factory: FactorySystem
var _simulation: Simulation
var _transport: TransportSystem
var _model: RegionModel
var _viewport: SubViewport = SubViewport.new()
var _camera: Camera3D = Camera3D.new()
var _sway: Vector2 = Vector2.ZERO
var _labels: Control = Control.new()


func setup(factory: FactorySystem, network: NetworkSystem, transport: TransportSystem, simulation: Simulation) -> void:
	_factory = factory
	_simulation = simulation
	_transport = transport
	plan = RegionPlan.new(factory.zone)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var window: SubViewportContainer = SubViewportContainer.new()
	window.stretch = true
	window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	window.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(window)
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	window.add_child(_viewport)
	_model = RegionModel.new()
	_viewport.add_child(_model)
	_model.setup(plan, factory, network, transport)
	_add_light()
	_camera.fov = FOV
	_camera.far = 600.0
	_viewport.add_child(_camera)
	_labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_labels.set_anchors_preset(Control.PRESET_FULL_RECT)
	_labels.draw.connect(_draw_labels)
	add_child(_labels)
	GraphicsQuality.level_changed.connect(_apply_quality)
	_apply_quality()


func _add_light() -> void:
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = SUN_ANGLES
	sun.light_color = SUN_COLOR
	sun.light_energy = SUN_ENERGY
	sun.shadow_enabled = true
	sun.shadow_blur = 0.6
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = SHADOW_REACH
	_viewport.add_child(sun)
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = UiPalette.FOG.darkened(0.45)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = UiPalette.FOG
	environment.ambient_light_energy = AMBIENT_ENERGY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_white = 4.0
	environment.fog_enabled = true
	environment.fog_light_color = UiPalette.FOG
	environment.fog_light_energy = 0.55
	environment.fog_density = FOG_DENSITY
	var world: WorldEnvironment = WorldEnvironment.new()
	world.name = "World"
	world.environment = environment
	_viewport.add_child(world)


func _apply_quality() -> void:
	var level: QualityLevel = GraphicsQuality.level
	_viewport.scaling_3d_scale = level.get_scale(get_window().size.y if is_inside_tree() else level.max_lines)
	_viewport.msaa_3d = level.corridor_msaa
	var environment: Environment = (_viewport.get_node("World") as WorldEnvironment).environment
	environment.ssao_enabled = level.ssao
	environment.ssao_radius = 1.6
	environment.ssao_intensity = 2.0
	environment.glow_enabled = level.glow
	environment.glow_intensity = 0.4
	environment.glow_hdr_threshold = 1.1


func _gui_input(event: InputEvent) -> void:
	if dive > 0.0:
		return
	if event is InputEventMouseMotion:
		hovered = find_place_at((event as InputEventMouseMotion).position)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hovered >= 0 else Control.CURSOR_ARROW
	elif event is InputEventMouseButton and event.is_pressed() and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var place: int = find_place_at((event as InputEventMouseButton).position)
		if place >= 0:
			place_chosen.emit(place)
			accept_event()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var mouse: Vector2 = (get_local_mouse_position() / size.max(Vector2.ONE)).clampf(0.0, 1.0) * 2.0 - Vector2.ONE
	_sway = _sway.lerp(mouse * SWAY, 1.0 - exp(-SWAY_EASE * delta))
	place_camera()
	_model.refresh(_simulation.get_interpolation(), current, hovered)
	_labels.queue_redraw()


## Lieu sous un point de l'écran, ou -1.
func find_place_at(point: Vector2) -> int:
	var hit: Variant = Plane.PLANE_XZ.intersects_ray(_camera.project_ray_origin(_to_viewport(point)), _camera.project_ray_normal(_to_viewport(point)))
	return _model.find_place(Vector2(hit.x, hit.z), CLICK_MARGIN) if hit is Vector3 else -1


## Point de l'écran où se voit ce point de la maquette.
func to_screen(point: Vector3) -> Vector2:
	return _camera.unproject_position(point) * size / Vector2(_viewport.size)


func _to_viewport(point: Vector2) -> Vector2:
	return point * Vector2(_viewport.size) / size


func place_camera() -> void:
	var share: float = smoothstep(0.0, 1.0, dive)
	var site: Vector2 = plan.get_frame(target).get_center()
	var center: Vector2 = CENTER.lerp(site, share)
	var pitch: float = deg_to_rad(lerpf(PITCH_DEGREES, DIVE_PITCH_DEGREES, share) - _sway.y * (1.0 - share))
	# En logarithme : on fond sur le lieu à vitesse égale, sans à-coup près du sol.
	var distance: float = exp(lerpf(log(_get_full_distance()), log(DIVE_DISTANCE), share))
	var basis: Basis = Basis.from_euler(Vector3(-pitch, deg_to_rad(_sway.x * (1.0 - share)), 0.0))
	_camera.transform = Transform3D(basis, Vector3(center.x, 0.0, center.y) + basis.z * distance)


# Assez loin pour voir toute la région, quelle que soit la forme de la fenêtre.
func _get_full_distance() -> float:
	var half: float = tan(deg_to_rad(FOV) / 2.0)
	var aspect: float = size.x / maxf(size.y, 1.0)
	return maxf(SHOWN_WIDTH / (2.0 * half * aspect), SHOWN_HEIGHT * sin(deg_to_rad(PITCH_DEGREES)) / (2.0 * half)) + SHOWN_HEIGHT * 0.18


# --- Noms ---

func _draw_labels() -> void:
	var opacity: float = clampf(1.0 - dive * 3.0, 0.0, 1.0)
	if opacity == 0.0:
		return
	for place: int in plan.places.size():
		var frame: Rect2 = plan.get_frame(place)
		var under: Vector2 = to_screen(Vector3(frame.get_center().x - (LABEL_SHIFT if plan.has_branch(place) else 0.0), 0.0, frame.end.y + (LABEL_GAP if plan.is_quarry(place) else LABEL_GAP_RAIL))) + Vector2(0.0, NAME_SIZE)
		var color: Color = UiPalette.AI_SIGNAL if place == hovered or place == current else UiPalette.FOG
		_write(under, plan.get_title(place), NAME_SIZE, Color(color, opacity), FONT)
		_write(under + Vector2(0.0, DETAIL_SIZE + 8.0), describe(place), DETAIL_SIZE, Color(UiPalette.FOG, opacity), TEXT_FONT)
	if not plan.rails.is_empty() and not _transport.is_rail_restored:
		var spot: Vector2 = RegionPlan.walk(plan.rails[0], 0.5).origin
		_write(to_screen(Vector3(spot.x, 0.0, spot.y + 2.5)) + Vector2(0.0, DETAIL_SIZE), "Voie ferrée à l'abandon", DETAIL_SIZE, Color(UiPalette.SODIUM, opacity), TEXT_FONT)


func describe(place: int) -> String:
	var site: Rect2i = plan.get_site(place)
	var machines: int = 0
	var docks: int = 0
	var stations: int = 0
	var houses: int = 0
	var lit: int = 0
	for building: Building in _factory.buildings.values():
		if not site.has_point(building.cell):
			continue
		if building.type.id == VillageSystem.HOUSE:
			houses += 1
			lit += 1 if _model.is_house_lit(building) else 0
		elif building.type.id == TransportSystem.STATION:
			stations += 1
		elif building.is_dock():
			docks += 1
		elif building.is_machine():
			machines += 1
	var stops: String = _count(docks, "quai") + ("   " + _count(stations, "gare") if stations > 0 else "")
	if houses > 0:
		return "%d maisons, %d éclairées   %s" % [houses, lit, stops]
	return "%s   %s" % [_count(machines, "machine"), stops]


static func _count(amount: int, word: String) -> String:
	return "%d %s%s" % [amount, word, "s" if amount > 1 else ""]


# Texte centré sur `base`, cerné de sombre pour rester lisible sur le relief.
func _write(base: Vector2, text: String, font_size: int, color: Color, font: Font) -> void:
	var from: Vector2 = base - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x / 2.0, 0.0)
	_labels.draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, OUTLINE, Color(UiPalette.SHADOW, color.a * 0.8))
	_labels.draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
