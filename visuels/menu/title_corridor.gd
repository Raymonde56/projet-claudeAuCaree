class_name TitleCorridor
extends Node3D
## Fond de l'écran titre : une caméra avance sans fin dans le couloir de l'usine.
## Les travées dépassées repartent devant, cachées par la brume. L'état du couloir suit le chapitre atteint.

const LOOKS: CorridorLooks = preload("res://visuels/menu/corridor_looks.tres")
const BAY_COUNT: int = 10
const EYE: Vector3 = Vector3(0.0, 2.35, 0.0)
const FIELD_OF_VIEW: float = 52.0
const TILT_DEGREES: float = 1.5
## Plongée vers le jeu : vitesse ajoutée (mètres par seconde) et champ élargi, au plus fort.
const RUSH_SPEED: float = 46.0
const RUSH_FOV: float = 26.0
## Très légère dérive de la caméra, en mètres.
const DRIFT: float = 0.09
const DRIFT_SECONDS: float = 23.0
## Tous les 2 km, tout revient au départ : les textures et les travées s'y raccordent, et les positions restent précises.
const RESET_DISTANCE: float = 2000.0
const SHUTTLE_HEIGHT: float = 8.1
const SHUTTLE_SPEED: float = 5.0
const SUN_ANGLES: Vector3 = Vector3(-68.0, 62.0, 0.0)
const SUN_COLOR: Color = Color("d5dcd8")
## Ciel couvert : des ombres larges et floues.
const SUN_SOFTNESS: float = 5.0
const SHADOW_DISTANCE: float = 45.0
const FOG_BEGIN: float = 6.0
const HAZE_LENGTH: float = 60.0
## Sans la brume des lampes, le fond du couloir serait trop clair. Profondeur de brume, en mètres, qui l'assombrit d'autant.
const HAZE_SHADE: float = 16.0

## Élan de la caméra, de 0 (promenade) à 1 (pleine plongée).
var rush: float = 0.0

var _look: CorridorLook
var _camera: Camera3D
var _sun: DirectionalLight3D
var _environment: Environment
var _bays: Array[CorridorBay] = []
var _shuttles: Array[MeshInstance3D] = []
var _travel: float = 0.0
var _time: float = 0.0
## Lignes fines et lumineuses : elles scintillent sans anticrénelage. Le réglage du jeu revient à la sortie.
var _previous_msaa: Viewport.MSAA


func _init(chapter: int) -> void:
	_look = LOOKS.for_chapter(chapter)
	var pieces: CorridorPieces = CorridorPieces.new(_look)
	for i: int in BAY_COUNT:
		var bay: CorridorBay = CorridorBay.new(i, _look, pieces)
		_bays.append(bay)
		add_child(bay)
	for i: int in _look.shuttles:
		var shuttle: MeshInstance3D = pieces.add(self, &"Shuttle", 1.0, 1.0, true)
		_shuttles.append(shuttle)
	_camera = Camera3D.new()
	_camera.fov = FIELD_OF_VIEW
	_camera.far = BAY_COUNT * CorridorBay.LENGTH
	add_child(_camera)
	_add_daylight()
	show_time(0.0)


func _enter_tree() -> void:
	_previous_msaa = get_viewport().msaa_3d
	GraphicsQuality.level_changed.connect(_apply_quality)
	_apply_quality()


func _exit_tree() -> void:
	GraphicsQuality.level_changed.disconnect(_apply_quality)
	get_viewport().msaa_3d = _previous_msaa


## Suit le palier de qualité du jeu. Les deux premiers donnent la même image, à la définition près.
func _apply_quality() -> void:
	var level: QualityLevel = GraphicsQuality.level
	get_viewport().msaa_3d = level.corridor_msaa
	_environment.ssao_enabled = level.ssao
	_environment.glow_enabled = level.glow
	_environment.volumetric_fog_enabled = level.lamp_effects
	var shade: float = 1.0 if level.lamp_effects else exp(-_look.haze * HAZE_SHADE)
	_environment.fog_light_color = Color(_look.fog_color * shade, 1.0)
	_environment.ssr_enabled = level.lamp_effects and (_look.wetness > 0.0 or _look.polish > 0.0)
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if level.lamp_effects else DirectionalLight3D.SHADOW_ORTHOGONAL
	for bay: CorridorBay in _bays:
		bay.set_lamp_shadows(level.lamp_effects)


func _process(delta: float) -> void:
	show_time(_time + delta)


## Place tout à cet instant, en secondes depuis l'ouverture de l'écran.
func show_time(time: float) -> void:
	_travel = fposmod(_travel + (time - _time) * (_look.speed + RUSH_SPEED * rush), RESET_DISTANCE)
	_time = time
	var sway: float = TAU * time / DRIFT_SECONDS
	_camera.position = EYE + Vector3(sin(sway) * DRIFT, sin(sway * 2.0) * DRIFT * 0.4, -_travel)
	_camera.fov = FIELD_OF_VIEW + RUSH_FOV * rush
	_camera.rotation_degrees = Vector3(TILT_DEGREES, -sin(sway) * 0.5, 0.0)
	for i: int in BAY_COUNT:
		_bays[i].position.z = get_bay_position(i, _travel)
		_bays[i].show_time(time)
	var loop: float = BAY_COUNT * CorridorBay.LENGTH
	for i: int in _shuttles.size():
		var ahead: float = fposmod(time * SHUTTLE_SPEED - _travel + loop * i / _shuttles.size(), loop)
		_shuttles[i].position = Vector3(0.0, SHUTTLE_HEIGHT, -_travel - ahead + CorridorBay.LENGTH)


## Position en z de la travée `index` : la première place libre devant la caméra, une travée dépassée comprise.
static func get_bay_position(index: int, travel: float) -> float:
	var loop: float = BAY_COUNT * CorridorBay.LENGTH
	return -travel + CorridorBay.LENGTH - fposmod(index * CorridorBay.LENGTH - travel + CorridorBay.LENGTH, loop)


func _add_daylight() -> void:
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = SUN_ANGLES
	_sun.light_color = SUN_COLOR
	_sun.light_energy = _look.sun
	_sun.light_angular_distance = SUN_SOFTNESS
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = SHADOW_DISTANCE
	add_child(_sun)
	_environment = Environment.new()
	_environment.background_mode = Environment.BG_COLOR
	_environment.background_color = CorridorPieces.MIST
	_environment.background_energy_multiplier = _look.daylight
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = CorridorPieces.MIST
	_environment.ambient_light_energy = _look.ambient
	_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_environment.tonemap_white = 4.0
	_environment.ssao_radius = 0.9
	_environment.ssao_intensity = 2.0
	_environment.ssr_max_steps = 160
	_environment.ssr_fade_in = 0.05
	_environment.ssr_fade_out = 0.4
	_environment.glow_intensity = 0.4
	_environment.glow_hdr_threshold = 1.1
	_environment.fog_enabled = true
	_environment.fog_mode = Environment.FOG_MODE_DEPTH
	_environment.fog_density = 1.0
	_environment.fog_depth_begin = FOG_BEGIN
	_environment.fog_depth_end = _look.fog_end
	_environment.fog_sky_affect = 1.0
	_environment.volumetric_fog_density = _look.haze
	_environment.volumetric_fog_albedo = CorridorPieces.MIST
	_environment.volumetric_fog_length = HAZE_LENGTH
	_environment.volumetric_fog_ambient_inject = 0.3
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = _environment
	add_child(world)
