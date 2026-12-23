extends Node3D
## Banc d'essai du rendu : plus de 2 000 items sur des boucles fermées, qui tournent sans fin.
##   godot --path . res://tests/bench_conveyors.tscn
## Affiche le temps passé par le processeur, puis quitte. Les images par seconde n'ont de sens que
## sur un PC avec une vraie carte graphique.

const SIZE: Vector2i = Vector2i(60, 40)
const RINGS: int = 6
const ITEM_GAP: int = 45
const WARMUP_FRAMES: int = 60
const MEASURED_FRAMES: int = 600
const USEC_PER_MSEC: float = 1000.0

var _factory: FactorySystem
var _simulation: Simulation
var _view: ConveyorsView = ConveyorsView.new()
var _frame: int = 0
var _tick_times: PackedFloat32Array = []
var _idle_times: PackedFloat32Array = []
var _elapsed: float = 0.0


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var zone: Zone = Zone.new()
	zone.size = SIZE
	zone.start_credits = 1000000
	_factory = FactorySystem.new(FactoryCatalog.load_from_file(), zone)
	for ring: int in RINGS:
		_build_ring(Rect2i(Vector2i.ONE * ring * 2, SIZE - Vector2i.ONE * ring * 4))
	_factory.update_layout()
	for segment: ConveyorSegment in _factory.segments:
		_fill(segment)
	_simulation = Simulation.new(SimulationRunner.config)
	_simulation.add_system(_factory)
	add_child(_view)
	_view.setup(_factory)
	$Camera.look_at(Vector3(SIZE.x / 2.0, 0.0, SIZE.y / 2.0))


func _process(delta: float) -> void:
	var ticks: int = _simulation.advance(delta)
	var start: int = Time.get_ticks_usec()
	_view.refresh(_simulation.tick, _simulation.get_interpolation(), false)
	var spent: float = (Time.get_ticks_usec() - start) / USEC_PER_MSEC
	_frame += 1
	if _frame <= WARMUP_FRAMES:
		return
	_elapsed += delta
	if ticks > 0:
		_tick_times.append(spent)
	else:
		_idle_times.append(spent)
	if _frame == WARMUP_FRAMES + MEASURED_FRAMES:
		_report()
		get_tree().quit()


func _build_ring(area: Rect2i) -> void:
	var last: Vector2i = area.end - Vector2i.ONE
	var corners: Array[Vector2i] = [area.position, Vector2i(last.x, area.position.y), last, Vector2i(area.position.x, last.y)]
	for side: int in corners.size():
		var length: int = area.size.x - 1 if side % 2 == 0 else area.size.y - 1
		for i: int in length:
			_factory.place(&"conveyor", corners[side] + Building.DIRECTIONS[side] * i, side)


func _fill(segment: ConveyorSegment) -> void:
	var item: int = 0
	for place: int in range(segment.length - ITEM_GAP, ITEM_GAP, -ITEM_GAP):
		segment.restore_item(&"plate" if item % 4 == 0 else &"metal", place)
		item += 1


func _report() -> void:
	print("items : %d, convoyeurs : %d" % [_view.count_items(), _factory.buildings.size()])
	print("rendu, image avec tick : %s" % _describe(_tick_times))
	print("rendu, image sans tick : %s" % _describe(_idle_times))
	print("images par seconde : %.0f (%s)" % [MEASURED_FRAMES / _elapsed, RenderingServer.get_video_adapter_name()])


func _describe(times: PackedFloat32Array) -> String:
	if times.is_empty():
		return "aucune mesure"
	var total: float = 0.0
	var worst: float = 0.0
	for time: float in times:
		total += time
		worst = maxf(worst, time)
	return "%.2f ms en moyenne, %.2f ms au pire" % [total / times.size(), worst]
