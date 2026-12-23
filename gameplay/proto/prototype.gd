extends Node3D
## Salle grise jouable du jalon J1 : relie la souris et le clavier à la simulation.
## Lancer avec « -- --demo » pour démarrer avec une chaîne déjà construite.

const BUILD_ACTIONS: Dictionary[StringName, StringName] = {
	&"extractor": &"build_extractor",
	&"smelter": &"build_smelter",
	&"conveyor": &"build_conveyor",
}
const THRESHOLD_MESSAGES: Dictionary[int, String] = {
	20: "Les habitants commencent à parler de l'usine.",
	60: "Des techniciens veulent inspecter l'usine.",
	85: "Les habitants s'organisent contre l'usine.",
}
const NO_CELL: Vector2i = Vector2i(-1, -1)

@onready var _simulation: Simulation = SimulationRunner.simulation
@onready var _factory: FactorySystem = SimulationRunner.factory
@onready var _mistrust: MistrustSystem = SimulationRunner.mistrust
var _tool: StringName = &""
var _rotation: int = 0
var _last_drag_cell: Vector2i = NO_CELL
var _speed_before_pause: float = 1.0

@onready var _view: Node3D = $View
@onready var _conveyors: ConveyorsView = $Conveyors
@onready var _camera: Node3D = $CameraPivot
@onready var _hud: CanvasLayer = $Hud


func _ready() -> void:
	if not SimulationRunner.is_ready():
		_hud.show_errors(SimulationRunner.errors)
		set_process(false)
		set_process_unhandled_input(false)
		return
	_view.setup(_factory)
	_conveyors.setup(_factory)
	_hud.setup(_factory.catalog, BUILD_ACTIONS)
	_hud.tool_chosen.connect(_choose_tool)
	var zone_end: Vector2 = Vector2(_factory.zone.size - Vector2i.ONE)
	_camera.setup(Vector3(zone_end.x, 0.0, zone_end.y) / 2.0, Rect2(Vector2.ZERO, zone_end))
	Events.mistrust_threshold_crossed.connect(_on_threshold_crossed)
	if "--demo" in OS.get_cmdline_user_args():
		_build_demo()


func _process(_delta: float) -> void:
	_view.refresh(_simulation.get_interpolation())
	_conveyors.refresh(_simulation.tick, _simulation.get_interpolation())
	_hud.show_status(_factory, _mistrust, _simulation.speed)
	_update_cursor()


func _unhandled_input(event: InputEvent) -> void:
	var cell: Vector2i = _get_mouse_cell()
	if event is InputEventMouseMotion:
		_drag(cell)
	elif event.is_action_pressed("build_place"):
		_last_drag_cell = cell
		_build(cell)
	elif event.is_action_pressed("build_remove"):
		_last_drag_cell = cell
		_demolish(cell)
	elif event.is_action_pressed("build_rotate"):
		_rotate(cell)
	elif event.is_action_pressed("toggle_operator"):
		_toggle_operator(cell)
	elif event.is_action_pressed("camera_focus"):
		_focus_camera(cell)
	elif event.is_action_pressed("cancel_tool"):
		_choose_tool(&"")
	elif event.is_action_pressed("toggle_pause"):
		_toggle_pause()
	elif event.is_action_pressed("cycle_speed"):
		_cycle_speed()
	else:
		for type_id: StringName in BUILD_ACTIONS:
			if event.is_action_pressed(BUILD_ACTIONS[type_id]):
				_choose_tool(type_id)


func _choose_tool(type_id: StringName) -> void:
	_tool = &"" if type_id == _tool else type_id
	_hud.show_tool(_tool)


func _get_mouse_cell() -> Vector2i:
	var point: Vector3 = _camera.get_ground_point()
	return Vector2i(roundi(point.x), roundi(point.z)) if point.is_finite() else NO_CELL


func _update_cursor() -> void:
	var cell: Vector2i = _get_mouse_cell()
	var building: Building = _factory.get_building_at(cell)
	if building != null:
		_view.hide_preview()
		_hud.show_hint(_describe(building))
		return
	if _tool == &"" or not _factory.zone.contains(cell):
		_view.hide_preview()
		_hud.show_hint("")
		return
	var state: StringName = _factory.check_placement(_tool, cell)
	_view.show_preview(_tool, cell, _rotation, state == FactorySystem.VALID)
	_hud.show_hint(_hud.REASONS[state])


func _describe(building: Building) -> String:
	var text: String = _hud.NAMES[building.type.id]
	if not building.is_machine():
		return text
	var robot: bool = building.operator == Building.ROBOT
	text += "   %s   %s" % ["Robot" if robot else "Ouvrier", "en marche" if building.state == Building.RUNNING else "à l'arrêt"]
	for item: StringName in building.type.inputs:
		text += "   %s : %d / %d" % [_hud.NAMES[item], building.stock_in.get(item, 0), building.type.inputs[item]]
	if not robot:
		text += "   (robot : %d crédits)" % _factory.catalog.operator_costs[Building.ROBOT]
	return text


func _build(cell: Vector2i) -> void:
	if _tool != &"" and _factory.zone.contains(cell):
		_factory.place(_tool, cell, _rotation)


# Clic gauche maintenu : trace une ligne de convoyeurs qui suit la souris. Clic droit : démonte.
func _drag(cell: Vector2i) -> void:
	if Input.is_action_pressed("build_remove"):
		for step: int in _count_steps(_last_drag_cell, cell):
			_last_drag_cell += _get_step(_last_drag_cell, cell)
			_demolish(_last_drag_cell)
		return
	if _tool != &"conveyor" or not Input.is_action_pressed("build_place") or _last_drag_cell == NO_CELL:
		return
	while _last_drag_cell != cell:
		var step: Vector2i = _get_step(_last_drag_cell, cell)
		_rotation = Building.DIRECTIONS.find(step)
		var previous: Building = _factory.get_building_at(_last_drag_cell)
		if previous != null and previous.is_conveyor():
			_factory.rotate_building(previous.id, _rotation)
		_last_drag_cell += step
		_build(_last_drag_cell)


# Pas d'une cellule, en ligne droite, vers la cellule visée.
func _get_step(from: Vector2i, to: Vector2i) -> Vector2i:
	var offset: Vector2i = to - from
	return Vector2i(signi(offset.x), 0) if absi(offset.x) >= absi(offset.y) else Vector2i(0, signi(offset.y))


func _count_steps(from: Vector2i, to: Vector2i) -> int:
	return 0 if from == NO_CELL or to == NO_CELL else absi(to.x - from.x) + absi(to.y - from.y)


func _demolish(cell: Vector2i) -> void:
	var building: Building = _factory.get_building_at(cell)
	if building != null:
		_factory.remove(building.id)


func _rotate(cell: Vector2i) -> void:
	var building: Building = _factory.get_building_at(cell)
	if building != null:
		_factory.rotate_building(building.id, building.rotation_steps + 1)
	else:
		_rotation = (_rotation + 1) % Building.DIRECTIONS.size()


func _toggle_operator(cell: Vector2i) -> void:
	var building: Building = _factory.get_building_at(cell)
	if building == null or not building.is_machine():
		return
	var operator: StringName = Building.HUMAN if building.operator == Building.ROBOT else Building.ROBOT
	if not _factory.set_operator(building.id, operator):
		_hud.show_message("Pas assez de crédits pour un robot.")


func _focus_camera(cell: Vector2i) -> void:
	if _factory.get_building_at(cell) != null:
		_camera.focus_on(Vector3(cell.x, 0.0, cell.y))


func _toggle_pause() -> void:
	if _simulation.speed > 0.0:
		_speed_before_pause = _simulation.speed
		_simulation.speed = 0.0
	else:
		_simulation.speed = _speed_before_pause


func _cycle_speed() -> void:
	var steps: Array[float] = SimulationRunner.config.speed_steps.filter(func(step: float) -> bool: return step > 0.0)
	if not steps.is_empty():
		_simulation.speed = steps[(steps.find(_simulation.speed) + 1) % steps.size()]


func _on_threshold_crossed(threshold: float, rising: bool) -> void:
	if rising and THRESHOLD_MESSAGES.has(int(threshold)):
		_hud.show_message(THRESHOLD_MESSAGES[int(threshold)])


func _build_demo() -> void:
	_factory.credits += 1000
	_factory.place(&"extractor", Vector2i(3, 4), 0)
	_place_line(Vector2i(4, 4), 5, 0)
	_factory.place(&"smelter", Vector2i(9, 4), 0)
	_place_line(Vector2i(10, 4), 4, 0)
	_place_line(Vector2i(14, 4), 2, 1)
	_place_line(Vector2i(14, 6), 7, 0)
	_factory.place(&"extractor", Vector2i(3, 9), 0)
	_place_line(Vector2i(4, 9), 5, 0)
	_place_line(Vector2i(9, 9), 5, 3)
	_factory.set_operator(_factory.get_building_at(Vector2i(9, 4)).id, Building.ROBOT)


func _place_line(from: Vector2i, count: int, rotation_steps: int) -> void:
	for i: int in count:
		_factory.place(&"conveyor", from + Building.DIRECTIONS[rotation_steps] * i, rotation_steps)
