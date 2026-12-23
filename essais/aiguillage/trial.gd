extends Node3D
## Version test du menu « Aiguillage », à jouer seule : rien ici n'est branché sur la vraie simulation.
## Elle utilise le vrai menu circulaire, les vraies pièces et la fenêtre de réglage des trieurs.

const RESOURCES: Array[StringName] = [&"metal", &"plate", &"silicon", &"circuit", &"module"]
## Prix proposés par le rôle A dans l'Issue 62.
const TRIAL_COSTS: Dictionary[StringName, int] = {
	&"merger_2": 4, &"merger_3": 6, &"splitter_2": 6, &"splitter_3": 8,
	&"sort_merger_2": 15, &"sort_merger_3": 20, &"sort_splitter_2": 15, &"sort_splitter_3": 20,
}
const TRIAL_CREDITS: int = 500
const USABLE: Array[StringName] = [&"conveyor", &"gate", RadialMenu.DEMOLISH]
## Démonter demande de tenir le clic ; en glissant sur les pièces suivantes, un peu moins longtemps.
const DEMOLISH_SECONDS: float = 0.45
const NEXT_DEMOLISH_SECONDS: float = 0.2
const MIXED: Array[StringName] = [&"metal", &"plate", &"circuit"]
const MERGED: Array[StringName] = [&"silicon", &"module"]
const SOURCE_CELLS: int = 4
const BRANCH: int = 2
const SPLITTER_X: int = 7
const SHOWN_Z: int = 4
const EMPTY_Z: int = 10
const BIN_X: int = 11
const MERGER_CELL: Vector2i = Vector2i(18, 4)
const FREE_SOURCE: Vector2i = Vector2i(15, 10)
const FREE_BIN: Vector2i = Vector2i(20, 10)
const START_POINT: Vector3 = Vector3(10.4, 0.0, 7.0)
const START_DISTANCE: float = 17.6
const BOUNDS: Rect2 = Rect2(0, 0, 26, 16)
const WARM_UP_SECONDS: float = 12.0
const SCREEN_MARGIN: float = 24.0
const PANEL_GAP: float = 56.0
const DOUBLE: String = ToolBar.DOUBLE
const TRIPLE: String = ToolBar.TRIPLE

var _floor: TrialFloor = TrialFloor.new()
var _tool: StringName = &""
var _steps: int = 0
var _drag_cell: Vector2i
var _is_dragging: bool = false
var _edited: TrialPiece
var _demolish_cell: Vector2i
var _is_demolishing: bool = false
var _demolish_left: float = 0.0
var _demolish_total: float = DEMOLISH_SECONDS
var _hold_ring: HoldRing = HoldRing.new()
var _catalog: FactoryCatalog = FactoryCatalog.load_from_file()
var _menu: RadialMenu = RadialMenu.new()
var _tool_bar: ToolBar = ToolBar.new()
var _alerts: AlertStack = AlertStack.new()
var _panel: SortPanel = SortPanel.new()
var _view: TrialView = TrialView.new()

@onready var _camera_pivot: Node3D = $CameraPivot
@onready var _camera: Camera3D = $CameraPivot/Camera
@onready var _hud: Control = $Hud/Root


func _ready() -> void:
	_borrow_light()
	_lay_out()
	_floor.advance_all(WARM_UP_SECONDS)
	add_child(_view)
	_view.setup(_floor, RESOURCES, [Vector2i(SPLITTER_X, EMPTY_Z), MERGER_CELL])
	_camera_pivot.feel = _camera_pivot.feel.duplicate()
	_camera_pivot.feel.start_distance = START_DISTANCE
	_camera_pivot.setup(START_POINT, BOUNDS)
	_build_hud()


func _process(delta: float) -> void:
	_floor.advance(delta)
	_view.refresh()
	var cell: Vector2i = _get_mouse_cell()
	var is_busy: bool = _menu.is_open() or _panel.visible
	# Sur une pièce identique déjà posée, pas de voile rouge : un clic la règle.
	var is_same: bool = _floor.pieces.has(cell) and _floor.pieces[cell].id == _tool
	if is_busy or is_same or _tool in [&"", RadialMenu.DEMOLISH]:
		_view.hide_preview()
	else:
		_view.show_preview(_tool, cell, _steps, _floor.can_place(_tool, cell))
	_view.show_target(cell if _tool == RadialMenu.DEMOLISH and not is_busy and _floor.can_remove(cell) else TrialView.NO_CELL)
	_demolish(cell, delta)
	_tool_bar.show_hint(_get_hint(cell))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("build_menu") and not event.is_echo():
		_close_panel()
		_menu.open(get_viewport().get_mouse_position())
	elif event.is_action_pressed("switch_size") and not event.is_echo():
		_switch_size()
	elif event.is_action_pressed("demolish") and not event.is_echo():
		_take(RadialMenu.DEMOLISH if _tool != RadialMenu.DEMOLISH else &"")
	elif event.is_action_pressed("build_rotate"):
		_rotate()
	elif event.is_action_pressed("cancel_tool"):
		if _panel.visible:
			_close_panel()
		else:
			_take(&"")
	elif event.is_action_pressed("build_place"):
		_press(_get_mouse_cell())
	elif event.is_action_released("build_place"):
		_is_dragging = false
		_is_demolishing = false
	elif event.is_action_pressed("build_remove"):
		_put_away()
	elif event is InputEventMouseMotion and _is_dragging:
		_drag_to(_get_mouse_cell())
	else:
		return
	get_viewport().set_input_as_handled()


# --- Pièce en main ---

func _take(id: StringName) -> void:
	if id != &"" and not id in USABLE and not TRIAL_COSTS.has(id):
		_alerts.show_message("%s : pas dans cette version test." % UiTexts.NAMES[id], false)
		return
	_close_panel()
	_is_dragging = false
	_tool = id
	_is_demolishing = false
	_menu.current_tool = id
	_tool_bar.show_tool(id, _catalog.types[id].cost if _catalog.types.has(id) else 0)


# Double <-> triple : la pièce change sous le curseur, on garde sa direction.
func _switch_size() -> void:
	if _tool.ends_with(DOUBLE):
		_take(StringName(_tool.trim_suffix(DOUBLE) + TRIPLE))
	elif _tool.ends_with(TRIPLE):
		_take(StringName(_tool.trim_suffix(TRIPLE) + DOUBLE))


func _rotate() -> void:
	if _tool != &"":
		_steps = (_steps + 1) % 4
		return
	var piece: TrialPiece = _floor.pieces.get(_get_mouse_cell())
	if piece != null and not piece.is_fixed:
		_floor.turn(piece, (piece.steps + 1) % 4)
		if piece == _edited:
			_open_panel(piece)


# --- Terrain ---

func _press(cell: Vector2i) -> void:
	var piece: TrialPiece = _floor.pieces.get(cell)
	if _panel.visible and piece != null and piece == _edited:
		return
	_close_panel()
	if piece != null and piece.is_sorter() and (_tool == &"" or _tool == piece.id):
		_open_panel(piece)
		return
	if _tool == &"":
		return
	if _tool == RadialMenu.DEMOLISH:
		_is_demolishing = true
		_demolish_cell = cell
		_demolish_total = DEMOLISH_SECONDS
		_demolish_left = _demolish_total
		return
	# Un tapis déjà posé sert de départ à une nouvelle ligne, sans être touché.
	if _tool == TrialPiece.CONVEYOR and piece != null and piece.id == TrialPiece.CONVEYOR:
		_is_dragging = true
		_drag_cell = cell
		return
	if not _floor.can_place(_tool, cell):
		_alerts.show_message(UiTexts.REASONS[&"occupied" if piece != null else &"out_of_zone"], true)
		return
	var placed: TrialPiece = _floor.place(_tool, cell, _steps)
	# Passer un trieur de double à triple garde ses réglages.
	for side: int in piece.rules if piece != null else {}:
		if placed.rules.has(side):
			_floor.set_rule(placed, side, piece.rules[side])
	_is_dragging = _tool == TrialPiece.CONVEYOR
	_drag_cell = cell


# Trace une ligne de tapis : chaque cellule pointe vers la suivante.
func _drag_to(cell: Vector2i) -> void:
	while _drag_cell != cell:
		var gap: Vector2i = cell - _drag_cell
		var along: Vector2i = Vector2i(signi(gap.x), 0) if absi(gap.x) >= absi(gap.y) else Vector2i(0, signi(gap.y))
		var next: Vector2i = _drag_cell + along
		var from: TrialPiece = _floor.pieces[_drag_cell]
		var ahead: Vector2i = _drag_cell + TrialFloor.DIRECTIONS[from.steps]
		var is_turning: bool = TrialFloor.DIRECTIONS[from.steps] != along
		# Une ligne en service n'est jamais détournée ni coupée.
		if is_turning and _floor.pieces.has(ahead) or not TrialFloor.has_cell(next):
			_is_dragging = false
			return
		_steps = TrialFloor.DIRECTIONS.find(along)
		if is_turning:
			_floor.turn(from, _steps)
		if _floor.pieces.has(next):
			_is_dragging = false
			return
		_floor.place(TrialPiece.CONVEYOR, next, _steps)
		_drag_cell = next


# Le clic droit ferme et range, il ne détruit rien.
func _put_away() -> void:
	if _panel.visible:
		_close_panel()
	else:
		_take(&"")


# Le clic reste tenu : l'anneau autour du curseur se remplit, puis la pièce s'en va.
func _demolish(cell: Vector2i, delta: float) -> void:
	if _is_demolishing and cell != _demolish_cell:
		_demolish_cell = cell
		_demolish_left = _demolish_total
	var is_working: bool = _is_demolishing and _floor.can_remove(cell)
	if is_working:
		_demolish_left -= delta
		if _demolish_left <= 0.0:
			_floor.remove(cell)
			_demolish_total = NEXT_DEMOLISH_SECONDS
			_demolish_left = _demolish_total
			is_working = false
	_hold_ring.position = get_viewport().get_mouse_position()
	_hold_ring.show_progress(1.0 - _demolish_left / _demolish_total if is_working else 0.0)


func _get_mouse_cell() -> Vector2i:
	var point: Vector3 = _camera_pivot.get_ground_point()
	return Vector2i(roundi(point.x), roundi(point.z)) if point.is_finite() else Vector2i(-1, -1)


# --- Réglage d'un trieur ---

func _open_panel(piece: TrialPiece) -> void:
	_edited = piece
	_panel.open(UiTexts.NAMES[piece.id], piece.inputs, piece.outputs, piece.rules, _get_screen_turn(piece))
	var place: Vector2 = _camera.unproject_position(Vector3(piece.cell.x, 0.4, piece.cell.y))
	var area: Vector2 = _hud.size - _panel.size - Vector2.ONE * SCREEN_MARGIN
	# De préférence derrière la pièce, pour voir ses sorties changer.
	var right: float = place.x + PANEL_GAP
	var left: float = place.x - PANEL_GAP - _panel.size.x
	var is_left: bool = right > area.x or (_get_screen_turn(piece) == 1 and left >= SCREEN_MARGIN)
	_panel.position = Vector2(left if is_left else right, place.y - _panel.size.y / 2.0).clamp(Vector2.ONE * SCREEN_MARGIN, area)


func _close_panel() -> void:
	_panel.close()
	_edited = null


# Quarts de tour entre le haut de l'écran et l'avant de la pièce, pour la caméra du moment.
func _get_screen_turn(piece: TrialPiece) -> int:
	return posmod(roundi(piece.steps + 1 + _camera_pivot.rotation.y / (PI / 2.0)), 4)


# --- Interface ---

func _build_hud() -> void:
	for id: StringName in TRIAL_COSTS:
		_catalog.types[id] = BuildingType.from_dictionary(id, {"kind": "conveyor", "cost": TRIAL_COSTS[id]})
	var actions: Dictionary[StringName, StringName] = {}
	for family: String in RadialMenu.FAMILIES:
		for id: StringName in RadialMenu.FAMILIES[family]:
			actions[id] = StringName("build_%s" % id)
	actions[RadialMenu.DEMOLISH] = RadialMenu.DEMOLISH
	_add_banner()
	_hud.add_child(_alerts)
	_alerts.position = Vector2(SCREEN_MARGIN, SCREEN_MARGIN)
	_hud.add_child(_tool_bar)
	_tool_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, int(SCREEN_MARGIN))
	_tool_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.setup(RESOURCES)
	_panel.rule_chosen.connect(func(side: int, rule: StringName) -> void: _floor.set_rule(_edited, side, rule))
	_hud.add_child(_panel)
	_menu.setup(_catalog, actions)
	_menu.show_state(TRIAL_CREDITS, {})
	_menu.tool_chosen.connect(_take)
	_hud.add_child(_menu)
	_hud.add_child(_hold_ring)


func _add_banner() -> void:
	var plate: PanelContainer = UiPalette.make_panel(UiPalette.make_plate(UiPalette.SODIUM, Vector2(18, 10)))
	_hud.add_child(plate)
	plate.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, int(SCREEN_MARGIN))
	plate.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	plate.add_child(column)
	UiPalette.add_title(column, "Version test : aiguillage")
	KeyHint.add_to(column, &"build_menu", "menu, puis case Aiguillage")
	KeyHint.add_to(column, &"build_rotate", "tourner la pièce")
	KeyHint.add_to(column, &"build_place", "poser, ou régler un trieur posé")
	KeyHint.add_to(column, &"build_remove", "ranger")
	KeyHint.add_to(column, RadialMenu.DEMOLISH, "démonter, en tenant le clic")


func _get_hint(cell: Vector2i) -> String:
	if _menu.is_open() or _panel.visible:
		return ""
	if _tool == RadialMenu.DEMOLISH:
		return "Maintiens le clic sur une pièce pour la démonter."
	var piece: TrialPiece = _floor.pieces.get(cell)
	if piece != null and piece.is_sorter() and _tool in [&"", piece.id]:
		return "Clique pour régler ce trieur."
	if _tool == &"" and not _floor.pieces.has(Vector2i(SPLITTER_X, EMPTY_Z)):
		return "Il manque une pièce dans le cadre orange : %s, puis Aiguillage." % UiTexts.get_key(&"build_menu")
	return ""


# --- Décor ---

# Le ciel et le soleil du jeu, sans charger la partie.
func _borrow_light() -> void:
	var game: Node = (load("res://gameplay/proto/prototype.tscn") as PackedScene).instantiate()
	for light_name: String in ["WorldEnvironment", "Sun"]:
		var light: Node = game.get_node(light_name)
		game.remove_child(light)
		light.owner = null
		add_child(light)
	game.free()


func _lay_out() -> void:
	for z: int in [SHOWN_Z, EMPTY_Z]:
		_add_source(Vector2i(SPLITTER_X - SOURCE_CELLS - 1, z), MIXED)
		_add_line(Vector2i(SPLITTER_X - SOURCE_CELLS, z), Vector2i(SPLITTER_X - 1, z))
		_add_line(Vector2i(SPLITTER_X + 1, z), Vector2i(BIN_X - 1, z))
		_add_bin(Vector2i(BIN_X, z))
		for way: int in [-1, 1]:
			var corner: Vector2i = Vector2i(SPLITTER_X, z + way * BRANCH)
			_add_line(Vector2i(SPLITTER_X, z + way), corner)
			_add_line(corner, Vector2i(BIN_X - 1, corner.y))
			_add_bin(Vector2i(BIN_X, corner.y))
	var sorter: TrialPiece = _floor.place(&"sort_splitter_3", Vector2i(SPLITTER_X, SHOWN_Z), 0)
	_floor.set_rule(sorter, JunctionMesh.RIGHT, &"metal")
	_floor.set_rule(sorter, JunctionMesh.LEFT, &"plate")
	_floor.set_rule(sorter, JunctionMesh.FRONT, &"circuit")
	# Deux tapis à réunir.
	for way: int in [-1, 1]:
		var start: Vector2i = MERGER_CELL + Vector2i(-3, way * BRANCH)
		_add_source(start, [MERGED[0 if way < 0 else 1]])
		_add_line(start + Vector2i.RIGHT, Vector2i(MERGER_CELL.x, start.y))
		_add_line(Vector2i(MERGER_CELL.x, start.y), MERGER_CELL + Vector2i(0, way))
	_add_line(MERGER_CELL + Vector2i.RIGHT, MERGER_CELL + Vector2i(3, 0))
	_add_bin(MERGER_CELL + Vector2i(4, 0))
	# Coin libre : une source et une caisse, à relier comme on veut.
	_add_source(FREE_SOURCE, RESOURCES)
	_add_bin(FREE_BIN)


func _add_line(from: Vector2i, to: Vector2i) -> void:
	var along: Vector2i = (to - from).sign()
	var cell: Vector2i = from
	while true:
		_floor.place(TrialPiece.CONVEYOR, cell, TrialFloor.DIRECTIONS.find(along))
		if cell == to:
			return
		cell += along


func _add_source(cell: Vector2i, cargo: Array) -> void:
	var source: TrialPiece = _floor.place(TrialPiece.SOURCE, cell, 0)
	source.cargo.assign(cargo)
	source.is_fixed = true


func _add_bin(cell: Vector2i) -> void:
	_floor.place(TrialPiece.BIN, cell, 0).is_fixed = true
