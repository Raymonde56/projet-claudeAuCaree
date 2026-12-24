extends Node
## Qualité de l'image, commune à tout le jeu : choisie par la personne qui joue, ou réglée toute seule.
##
## En automatique, on part d'un palier selon la carte graphique, puis on descend d'un cran chaque fois que le jeu
## reste lent et que c'est l'image qui le retient. On ne remonte pas en cours de partie : l'image ne clignote jamais
## entre deux paliers.

signal level_changed

const AUTO: int = -1
## Du plus beau au plus léger.
static var LEVELS: Array[QualityLevel] = [
	QualityLevel.new("haute", 0, true, true, 4096, RenderingServer.SHADOW_QUALITY_SOFT_LOW, 1.0, true, Viewport.MSAA_4X),
	QualityLevel.new("moyenne", 1080, true, true, 4096, RenderingServer.SHADOW_QUALITY_SOFT_LOW, 1.5, true, Viewport.MSAA_4X),
	QualityLevel.new("basse", 810, false, true, 4096, RenderingServer.SHADOW_QUALITY_HARD, 2.0, false, Viewport.MSAA_2X),
	QualityLevel.new("minimale", 600, false, false, 2048, RenderingServer.SHADOW_QUALITY_HARD, 3.0, false, Viewport.MSAA_DISABLED),
]
const DISCRETE_START: int = 0
const INTEGRATED_START: int = 1
## Durée moyenne d'une image à partir de laquelle le jeu est trop lent : 50 images par seconde.
const SLOW_FRAME: float = 0.02
## Part de l'image dans cette durée : en dessous, baisser la qualité ne servirait à rien.
const RENDER_SHARE: float = 0.6
const WATCH_SECONDS: float = 2.0
## Après un changement de scène ou de palier, le moteur prépare ses matières : on ne juge pas ces images-là.
const SETTLE_SECONDS: float = 3.0
## Une image plus longue est un chargement, pas une lenteur.
const LOADING_FRAME: float = 0.25

## Netteté ajoutée quand l'image est agrandie : 0 = la plus forte, 2 = aucune. Trop forte, elle fait ressortir le grain des ombres.
const UPSCALE_SHARPNESS: float = 0.8

## Choix de la personne : AUTO ou un numéro de LEVELS.
var choice: int = AUTO
var level: QualityLevel:
	get:
		return LEVELS[_index]

var _index: int = 0
var _watched: float = 0.0
var _render_time: float = 0.0
var _frames: int = 0
var _settling: float = SETTLE_SECONDS
var _scene: Node = null
## Fichier de scène -> palier où elle tourne bien : l'écran titre et l'usine n'ont pas le même poids.
var _found: Dictionary[String, int] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	get_window().size_changed.connect(_apply_scale)
	choose(clampi(PlayerOptions.get_quality(), AUTO, LEVELS.size() - 1), false)


func _process(delta: float) -> void:
	if get_tree().current_scene != _scene:
		_scene = get_tree().current_scene
		_settling = SETTLE_SECONDS
		if choice == AUTO:
			_show_level(_get_start())
	if choice == AUTO:
		watch(delta, get_gpu_time() / 1000.0)


## Règle la qualité. `is_kept` : retenue pour les prochaines parties.
func choose(new_choice: int, is_kept: bool = true) -> void:
	choice = new_choice
	if is_kept:
		PlayerOptions.set_quality(choice)
	_show_level(_get_start() if choice == AUTO else choice)


## Choix suivant, en boucle : automatique, haute, moyenne, basse, minimale.
func choose_next() -> void:
	choose(AUTO if choice == LEVELS.size() - 1 else choice + 1)


func get_label() -> String:
	return "Image : automatique (%s)" % level.title if choice == AUTO else "Image : %s" % level.title


## Temps de la carte graphique pour la dernière image, en millisecondes. 0 si elle ne sait pas le mesurer.
func get_gpu_time() -> float:
	return RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())


## Surveille la fluidité. `delta` et `render_time` en secondes.
func watch(delta: float, render_time: float) -> void:
	if _settling > 0.0:
		_settling -= minf(delta, LOADING_FRAME)
		return
	if delta > LOADING_FRAME:
		return
	_watched += delta
	_render_time += render_time
	_frames += 1
	if _watched < WATCH_SECONDS:
		return
	var is_slow: bool = _watched / _frames > SLOW_FRAME and _render_time > _watched * RENDER_SHARE
	_restart_watch()
	if is_slow and _index < LEVELS.size() - 1:
		_show_level(_index + 1)
		_found[_get_scene_path()] = _index


func _show_level(index: int) -> void:
	_index = index
	_settling = SETTLE_SECONDS
	_restart_watch()
	_apply_scale()
	get_viewport().mesh_lod_threshold = level.lod_pixels
	RenderingServer.directional_shadow_atlas_set_size(level.shadow_size, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(level.shadow_filter)
	level_changed.emit()


func _restart_watch() -> void:
	_watched = 0.0
	_render_time = 0.0
	_frames = 0


func _apply_scale() -> void:
	var viewport: Viewport = get_viewport()
	var scale: float = level.get_scale(get_window().size.y)
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if scale == 1.0 else Viewport.SCALING_3D_MODE_FSR
	viewport.scaling_3d_scale = scale
	viewport.fsr_sharpness = UPSCALE_SHARPNESS


func _get_scene_path() -> String:
	return _scene.scene_file_path if is_instance_valid(_scene) else ""


func _get_start() -> int:
	if _found.has(_get_scene_path()):
		return _found[_get_scene_path()]
	var is_discrete: bool = RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU
	return DISCRETE_START if is_discrete else INTEGRATED_START
