extends CanvasLayer
## Passage animé d'une scène à l'autre, commun à tout le jeu (autoload).
##
## La scène quittée s'assombrit, la suivante se charge derrière le noir, puis se découvre. Pendant ce temps, `level`
## va de 0 (scène visible) à 1 (noir), puis revient à 0 : caméras et interfaces le lisent pour bouger avec le voile.
## Une touche ou un clic accélère le passage, sans jamais le couper.

enum Phase { IDLE, COVERING, DARK, OPENING }

const VEIL: Shader = preload("res://visuels/transitions/passage.gdshader")
const LAYER: int = 100
const OPEN_SECONDS: float = 1.9
const HURRY: float = 5.0
## Une image très longue (chargement) ne fait pas sauter l'animation.
const MAX_DELTA: float = 0.05
## Images dessinées dans le noir : avant un chargement, puis pour laisser les matières se compiler.
const DARK_FRAMES: int = 2
const WARM_FRAMES: int = 4
const SOFTNESS: float = 0.5
## Au-delà, le voile a passé les coins de l'écran.
const CORNER: float = 1.2
## Le voile n'agit que sur la fin du départ et le début de l'arrivée : le mouvement se voit.
const COVER_START: float = 0.35
const OPEN_END: float = 0.4
const OPEN_CURVE: float = 1.25

var level: float = 0.0
var phase: Phase = Phase.IDLE

var _veil: ColorRect = ColorRect.new()
var _material: ShaderMaterial = ShaderMaterial.new()
var _action: Callable
var _seconds: float = 1.0
var _is_plunge: bool = false
var _is_hurried: bool = false
var _frames: int = 0
var _scene: Node = null


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_material.shader = VEIL
	_material.set_shader_parameter("shade", UiPalette.SHADOW.darkened(0.55))
	_material.set_shader_parameter("softness", SOFTNESS)
	_veil.material = _material
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_veil)
	hide()


## Quitte la scène en `seconds`, puis appelle `action` dans le noir : elle change de scène, ou ferme le jeu.
## `is_plunge` : la caméra avance vers le noir ; sinon elle recule et le jour se resserre.
func leave(action: Callable, seconds: float, is_plunge: bool = false) -> void:
	if phase == Phase.COVERING or phase == Phase.DARK:
		return
	_action = action
	_seconds = seconds
	_is_plunge = is_plunge
	_start(Phase.COVERING)


## Découvre depuis le noir la scène qui vient de s'ouvrir, si aucun passage n'est déjà en cours.
func open() -> void:
	if phase == Phase.IDLE:
		level = 1.0
		_start(Phase.DARK)
		_show_veil()


## Retire le voile d'un coup, pour une scène qui s'ouvre avec le sien.
func clear() -> void:
	phase = Phase.IDLE
	level = 0.0
	hide()


func is_busy() -> bool:
	return phase != Phase.IDLE


func _start(new_phase: Phase) -> void:
	phase = new_phase
	_frames = 0
	_is_hurried = false
	show()


func _process(delta: float) -> void:
	if phase != Phase.IDLE:
		advance(minf(delta, MAX_DELTA) * (HURRY if _is_hurried else 1.0))


func advance(step: float) -> void:
	match phase:
		Phase.COVERING:
			level = minf(level + step / _seconds, 1.0)
			if level >= 1.0:
				phase = Phase.DARK
				_frames = 0
		Phase.DARK:
			_wait_in_dark()
		Phase.OPENING:
			level = maxf(level - step / OPEN_SECONDS, 0.0)
			if level <= 0.0:
				clear()
	_show_veil()


func _wait_in_dark() -> void:
	_frames += 1
	if _action.is_valid():
		if _frames >= DARK_FRAMES:
			var action: Callable = _action
			_action = Callable()
			_frames = 0
			action.call()
		return
	# Un écran peut en ouvrir un autre aussitôt : on attend que la dernière scène soit en place.
	if get_tree().current_scene == null or get_tree().current_scene != _scene:
		_scene = get_tree().current_scene
		_frames = 0
	elif _frames >= WARM_FRAMES:
		phase = Phase.OPENING


func _input(event: InputEvent) -> void:
	if phase == Phase.IDLE or event is InputEventMouseMotion:
		return
	if event.is_pressed() and not event.is_echo():
		_is_hurried = true
	get_viewport().set_input_as_handled()


func _show_veil() -> void:
	var core: float = 0.0
	var hole: float = CORNER
	if phase == Phase.OPENING:
		var shown: float = clampf((1.0 - level) / (1.0 - OPEN_END), 0.0, 1.0)
		hole = lerpf(-SOFTNESS, CORNER, pow(shown, OPEN_CURVE))
	else:
		var hidden: float = clampf((level - COVER_START) / (1.0 - COVER_START), 0.0, 1.0)
		if _is_plunge or phase == Phase.DARK:
			core = (CORNER + SOFTNESS) * hidden * hidden
		else:
			hole = lerpf(CORNER, -SOFTNESS, hidden * (2.0 - hidden))
	_material.set_shader_parameter("core", core)
	_material.set_shader_parameter("hole", hole)
