extends CanvasLayer
## Relie la fenêtre de réglage (SortPanel, rôle B) au trieur choisi. Le jeu continue derrière.

const SCREEN_MARGIN: float = 24.0
const PANEL_GAP: float = 56.0
const PIECE_HEIGHT: float = 0.4

var _factory: FactorySystem
var _camera_pivot: Node3D
var _sorter: Building
var _root: Control = Control.new()
var _panel: SortPanel = SortPanel.new()


func setup(factory: FactorySystem, camera_pivot: Node3D) -> void:
	_factory = factory
	_camera_pivot = camera_pivot
	_root.theme = preload("res://ui/theme/theme.tres")
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_panel.setup(factory.catalog.prices.keys())
	_panel.rule_chosen.connect(func(side: int, rule: StringName) -> void: _factory.set_sort_rule(_sorter.id, side, rule))
	_root.add_child(_panel)
	Events.building_removed.connect(func(id: int, _cause: StringName) -> void:
		if _sorter != null and _sorter.id == id:
			close())
	Events.building_rotated.connect(func(id: int, _steps: int) -> void:
		if visible and _sorter.id == id:
			open(_sorter))
	close()


func open(sorter: Building) -> void:
	_sorter = sorter
	show()
	var turn: int = _get_screen_turn()
	_panel.open(UiTexts.NAMES[sorter.type.id], sorter.type.input_sides, sorter.type.output_sides, sorter.sort_rules, turn)
	var camera: Camera3D = get_viewport().get_camera_3d()
	var place: Vector2 = camera.unproject_position(Vector3(sorter.cell.x, PIECE_HEIGHT, sorter.cell.y))
	# De préférence derrière la pièce, pour voir ses sorties changer.
	var area: Vector2 = _root.size - _panel.size - Vector2.ONE * SCREEN_MARGIN
	var right: float = place.x + PANEL_GAP
	var left: float = place.x - PANEL_GAP - _panel.size.x
	var is_left: bool = right > area.x or (turn == 1 and left >= SCREEN_MARGIN)
	_panel.position = Vector2(left if is_left else right, place.y - _panel.size.y / 2.0).clamp(Vector2.ONE * SCREEN_MARGIN, area)


func close() -> void:
	_sorter = null
	_panel.close()
	hide()


func is_editing(building: Building) -> bool:
	return visible and _sorter == building


# Quarts de tour entre le haut de l'écran et l'avant de la pièce, pour la caméra du moment.
func _get_screen_turn() -> int:
	return posmod(roundi(_sorter.rotation_steps + 1 + _camera_pivot.rotation.y / (PI / 2.0)), 4)
