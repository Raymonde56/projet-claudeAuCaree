class_name SmoothnessTest
extends Node
## Mesure la fluidité sur le PC de la personne qui joue : chaque palier de qualité tourne quelques secondes sur
## l'usine affichée, sans attendre l'écran. Le résultat est un texte à coller dans un message, rien n'est envoyé.

signal finished(report: String)

const SETTLE_SECONDS: float = 1.2
const MEASURE_SECONDS: float = 2.0
const MSEC: float = 1000.0
const TOTAL_SECONDS: float = SETTLE_SECONDS + MEASURE_SECONDS

var _lines: PackedStringArray = []
var _index: int = 0
var _time: float = 0.0
var _frames: PackedFloat32Array = []
var _gpu_time: float = 0.0
var _previous_choice: int
var _previous_vsync: DisplayServer.VSyncMode


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_previous_choice = GraphicsQuality.choice
	_previous_vsync = DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var window: Vector2i = get_window().size
	_lines.append("Fluidité, version %s" % ProjectSettings.get_setting("application/config/version"))
	_lines.append("%s, %s" % [RenderingServer.get_video_adapter_name(), OS.get_processor_name()])
	_lines.append("Fenêtre %d x %d, écran à %.0f Hz, %d bâtiments" % [window.x, window.y,
			DisplayServer.screen_get_refresh_rate(), SimulationRunner.factory.buildings.size()])
	GraphicsQuality.choose(_index, false)


func _process(delta: float) -> void:
	_time += delta
	if _time < SETTLE_SECONDS:
		return
	_frames.append(delta)
	_gpu_time += GraphicsQuality.get_gpu_time()
	if _time < TOTAL_SECONDS:
		return
	_lines.append(describe(GraphicsQuality.level.title, _frames, _gpu_time / _frames.size()))
	_time = 0.0
	_frames.clear()
	_gpu_time = 0.0
	_index += 1
	if _index < GraphicsQuality.LEVELS.size():
		GraphicsQuality.choose(_index, false)
		return
	set_process(false)
	finished.emit("\n".join(_lines))
	queue_free()


# Remet tout comme avant, même si la scène est quittée pendant la mesure.
func _exit_tree() -> void:
	DisplayServer.window_set_vsync_mode(_previous_vsync)
	GraphicsQuality.choose(_previous_choice, false)


## Durée de la mesure entière, en secondes.
static func get_duration() -> int:
	return ceili(TOTAL_SECONDS * GraphicsQuality.LEVELS.size())


## `frames` : durée de chaque image, en secondes. `gpu_time` : moyenne de la carte graphique, en millisecondes.
static func describe(title: String, frames: PackedFloat32Array, gpu_time: float) -> String:
	var sorted: PackedFloat32Array = frames.duplicate()
	sorted.sort()
	var total: float = 0.0
	for frame: float in sorted:
		total += frame
	# Une image sur cent est plus longue que celle-ci : ce sont les saccades.
	var worst: float = sorted[floori((sorted.size() - 1) * 0.99)]
	return "%s : %d images/s, saccades %.1f ms, carte graphique %.1f ms" % [title, roundi(sorted.size() / total), worst * MSEC, gpu_time]
