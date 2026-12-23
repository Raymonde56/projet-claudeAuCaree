extends Node3D
## Banc d'essai des personnages : 2 000 machines, moitié ouvriers, moitié robots.
##   godot --path . res://tests/bench_figures.tscn
## Affiche le temps passé par le processeur, puis quitte. Les images par seconde n'ont de sens que
## sur un PC avec une vraie carte graphique.

const SIZE: Vector2i = Vector2i(102, 82)
const ROWS: int = 40
const COLUMNS: int = 50
const WARMUP_FRAMES: int = 30
const MEASURED_FRAMES: int = 150
const FRAME: float = 1.0 / 60.0
const USEC_PER_MSEC: float = 1000.0

var _view: OperatorsView = OperatorsView.new()
var _frame: int = 0
var _times: PackedFloat32Array = []
var _elapsed: float = 0.0


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var zone: Zone = Zone.new()
	zone.size = SIZE
	zone.start_credits = 10000000
	zone.buildings = [{"type": &"core", "cell": Vector2i.ZERO, "rotation": 0}]
	var factory: FactorySystem = FactorySystem.new(FactoryCatalog.load_from_file(), zone)
	var network: NetworkSystem = NetworkSystem.new(factory)
	for i: int in ROWS * COLUMNS:
		var building: Building = factory.place(&"smelter", Vector2i(1 + i % COLUMNS * 2, 1 + i / COLUMNS * 2), 0)
		building.operator = Building.ROBOT if i % 2 == 0 else Building.HUMAN
		building.state = Building.RUNNING
	add_child(_view)
	var start: int = Time.get_ticks_usec()
	_view.setup(factory, network, SabotageSystem.new(factory, network, MistrustSystem.new(), 1),
			AABB(Vector3.ZERO, Vector3(SIZE.x, 3.0, SIZE.y)))
	print("Mise en place : %.1f ms" % ((Time.get_ticks_usec() - start) / USEC_PER_MSEC))
	$Camera.look_at(Vector3(SIZE.x / 2.0, 0.0, SIZE.y / 2.0))


func _process(delta: float) -> void:
	_frame += 1
	var start: int = Time.get_ticks_usec()
	_view.refresh(_frame * FRAME)
	var spent: float = (Time.get_ticks_usec() - start) / USEC_PER_MSEC
	if _frame <= WARMUP_FRAMES:
		return
	_elapsed += delta
	_times.append(spent)
	if _times.size() == MEASURED_FRAMES:
		_times.sort()
		print("%d personnages, %d appels de dessin" % [_view.workers.get_count() + _view.robots.get_count(),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		print("Processeur : médiane %.3f ms, pire %.3f ms par image" % [_times[MEASURED_FRAMES / 2], _times[-1]])
		print("%.0f images par seconde" % (MEASURED_FRAMES / _elapsed))
		get_tree().quit()
