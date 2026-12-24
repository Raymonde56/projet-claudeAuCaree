extends CanvasLayer
## Objectif en cours, pensées de l'IA et repères des journaux à portée, en version provisoire.

## Le joueur veut voir le journal posé sur cette cellule.
signal journal_aimed(cell: Vector2i)

const OBJECTIVE_WIDTH: float = 440.0
const THOUGHT_WIDTH: float = 620.0
## Le voile derrière une pensée commence plus à gauche que son texte.
const THOUGHT_MARGIN: Vector2 = Vector2(110, 22)
const THOUGHT_SHADE: Color = Color(0.06, 0.07, 0.08, 0.88)
const EDGE: int = 24
const LETTERS_PER_SECOND: float = 45.0
# Temps laissé pour lire : une base, plus un peu par lettre.
const READ_SECONDS: float = 4.0
const READ_SECONDS_PER_LETTER: float = 0.035
## Hauteur d'un repère au-dessus du sol, en mètres : au-dessus de la lanterne, ou de la machine qui la recouvre.
const MARKER_HEIGHT: float = 1.15
const COVERED_MARKER_HEIGHT: float = 1.9
const MARKER_LAYER: int = 0
## Hauteur laissée sous une pensée : la barre du bas y décrit ce que montre le curseur.
const THOUGHT_BOTTOM: int = 84

var _story: StorySystem
var _objective_panel: PanelContainer
var _objective_title: Label
var _objective_hint: Label
var _progress: ProgressBar
var _progress_text: Label
var _entry_panel: PanelContainer = null
var _entry_edge: MarginContainer
var _entry_text: Label
var _robot_key: String
var _entry_left: float = 0.0
var _shown_letters: float = 0.0
var _waiting: Array[StoryEntry] = []
var _factory: FactorySystem
var _markers: Dictionary[StringName, JournalMarker] = {}
var _marker_canvas: CanvasLayer = CanvasLayer.new()
var _marker_layer: Control = Control.new()
# Journal à portée mais hors de l'écran : bouton pour aller le voir.
var _call: Button
var _called_cell: Vector2i
# Question de l'histoire qui attend une réponse.
var _question: Button
var _menu: CanvasLayer


## `robot_key` : touche citée par les consignes.
func setup(story: StorySystem, menu: CanvasLayer, factory: FactorySystem, robot_key: String) -> void:
	_robot_key = robot_key
	_story = story
	_menu = menu
	_factory = factory
	_marker_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_marker_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Sous l'interface : un repère ne cache jamais une alerte ni la jauge.
	_marker_canvas.layer = MARKER_LAYER
	add_child(_marker_canvas)
	_marker_canvas.add_child(_marker_layer)
	Events.story_entry_unlocked.connect(_on_entry_unlocked)
	_build_objective_panel()
	_entry_edge = _make_right_edge()
	_entry_edge.add_theme_constant_override("margin_bottom", THOUGHT_BOTTOM)


## `advice` : consigne du guide, qui remplace celle de l'objectif ; vide sans guide.
func refresh(advice: String = "") -> void:
	var objective: Objective = _story.get_objective()
	_show_question()
	_progress.visible = objective != null
	_progress_text.visible = objective != null
	if objective != null:
		_objective_title.text = UiTexts.keep_units(objective.title)
		_objective_hint.text = UiTexts.keep_units(advice if advice != "" else objective.hint.format({"robot_key": _robot_key, "quota": SimulationRunner.union.quota, "order_key": UiTexts.get_key(&"accept_order"), "mast_key": UiTexts.get_key(&"build_mast"),
				"build_key": UiTexts.get_key(&"build_menu"), "help_key": UiTexts.get_key(&"toggle_help")}))
		_progress.max_value = objective.amount
		_progress.value = _story.get_progress()
		if objective.goal == &"works" and SimulationRunner.works.works.has(objective.item):
			_progress.max_value = 1.0
			_progress.value = SimulationRunner.works.works[objective.item].get_stage_share()
		_progress_text.text = UiTexts.keep_units(_describe_progress(objective))
	else:
		_show_finished()


# Rien n'interrompt l'usine : la question attend sur un bouton, aussi longtemps qu'il faut.
func _show_question() -> void:
	var dilemma: Dilemma = _story.get_dilemma()
	_question.visible = dilemma != null
	if dilemma != null:
		_question.text = "%s : on attend ma réponse" % dilemma.title


func _describe_progress(objective: Objective) -> String:
	if objective.goal == &"works" and SimulationRunner.works.works.has(objective.item):
		return UiTexts.describe_work(SimulationRunner.works.works[objective.item])
	var text: String = "%d / %d" % [floori(_story.get_progress()), roundi(objective.amount)]
	if objective.goal == &"rate":
		text += " par minute"
	if objective.hold_seconds > 0.0:
		text += "   À tenir encore %d s" % ceili(_story.get_hold_left())
	for i: int in objective.conditions.size():
		text += "\n" + _describe_condition(objective.conditions[i], objective.condition_labels[i])
	return text


# « Circuits par minute : 12 / 20 », ou « Câbles coupés : 1 (aucun admis) ».
func _describe_condition(condition: Dictionary, label: String) -> String:
	var value: int = floori(_story.measures.read(StringName(condition["goal"]), StringName(condition["item"])))
	if condition["at_least"] > 0.0:
		return "%s : %d / %d" % [label, value, roundi(condition["at_least"])]
	return "%s : %d (il en faut 0)" % [label, value]


func set_shown(is_shown: bool) -> void:
	visible = is_shown
	_marker_canvas.visible = is_shown
	set_process(is_shown and _story != null)


func _show_finished() -> void:
	_objective_title.text = "Chapitre terminé"
	var can_continue: bool = SimulationRunner.has_next_chapter()
	if can_continue:
		_objective_hint.text = "La grille peut s'ouvrir. Menu (Échap) : passer au chapitre suivant."
	elif SimulationRunner.is_demo:
		_objective_hint.text = "C'était la fin de la démo. Le bilan est dans le menu (Échap)."
	else:
		_objective_hint.text = "C'était la fin de l'histoire. Je peux continuer de tourner."


func _process(delta: float) -> void:
	_show_markers(delta)
	if _menu.is_open():
		return
	if _entry_panel == null:
		if not _waiting.is_empty():
			_show_entry(_waiting.pop_front())
		return
	_shown_letters += delta * LETTERS_PER_SECOND
	_entry_text.visible_characters = mini(int(_shown_letters), _entry_text.text.length())
	_entry_left -= delta
	if _entry_left <= 0.0:
		_close_entry()


func _on_entry_unlocked(_id: StringName, type: StringName) -> void:
	var entry: StoryEntry = _story.unlocked.back()
	if type == StoryEntry.ENDING:
		_menu.open_ending.call_deferred(entry)
	elif type == StoryEntry.JOURNAL:
		_menu.open_journal(entry)
	else:
		_waiting.append(entry)


func _build_objective_panel() -> void:
	_objective_panel = ProtoUi.make_panel(ProtoUi.AI_SIGNAL, OBJECTIVE_WIDTH)
	_objective_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	_objective_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 10)
	_make_right_edge().add_child(column)
	column.add_child(_objective_panel)
	_call = ProtoUi.add_button(column, "Un journal est à ma portée. Clic : le voir", func() -> void: journal_aimed.emit(_called_cell))
	_call.size_flags_horizontal = Control.SIZE_SHRINK_END
	_call.custom_minimum_size.x = OBJECTIVE_WIDTH
	_call.focus_mode = Control.FOCUS_NONE
	_call.add_theme_stylebox_override("normal", UiPalette.make_plate(UiPalette.SODIUM))
	_call.hide()
	_question = ProtoUi.add_button(column, "", func() -> void: _menu.open_dilemma(_story.get_dilemma()))
	_question.size_flags_horizontal = Control.SIZE_SHRINK_END
	_question.custom_minimum_size.x = OBJECTIVE_WIDTH
	_question.focus_mode = Control.FOCUS_NONE
	_question.add_theme_stylebox_override("normal", UiPalette.make_plate(UiPalette.SODIUM))
	_question.hide()
	var box: VBoxContainer = ProtoUi.add_box(_objective_panel, 8)
	_objective_title = ProtoUi.add_label(box, "", ProtoUi.TITLE_SIZE - 4, ProtoUi.AI_SIGNAL)
	_objective_hint = ProtoUi.add_label(box, "")
	_progress = ProgressBar.new()
	_progress.show_percentage = false
	_progress.custom_minimum_size.y = 6
	_progress.add_theme_stylebox_override("background", _make_bar(Color(1, 1, 1, 0.12)))
	_progress.add_theme_stylebox_override("fill", _make_bar(ProtoUi.AI_SIGNAL))
	box.add_child(_progress)
	_progress_text = ProtoUi.add_label(box, "")


# Cadre plein écran qui range son panneau contre le bord droit, à sa hauteur exacte.
func _make_right_edge() -> MarginContainer:
	var edge: MarginContainer = MarginContainer.new()
	edge.set_anchors_preset(Control.PRESET_FULL_RECT)
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "top", "right", "bottom"]:
		edge.add_theme_constant_override("margin_" + side, EDGE)
	add_child(edge)
	return edge


# Un repère par journal à portée. Hors de l'écran, un bouton propose d'y aller.
func _show_markers(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	_marker_layer.visible = camera != null and not _menu.is_open()
	if not _marker_layer.visible:
		return
	for id: StringName in _markers.keys():
		if not _story.reached_journals.has(id):
			_markers[id].queue_free()
			_markers.erase(id)
	var is_one_unseen: bool = false
	for id: StringName in _story.reached_journals:
		if not _markers.has(id):
			_markers[id] = JournalMarker.new()
			_markers[id].pressed.connect(_story.open_journal.bind(id))
			_marker_layer.add_child(_markers[id])
		var cell: Vector2i = _story.reached_journals[id]
		var height: float = MARKER_HEIGHT if _factory.get_building_at(cell) == null else COVERED_MARKER_HEIGHT
		var place: Vector3 = Vector3(cell.x, height, cell.y)
		var point: Vector2 = camera.unproject_position(place)
		var is_seen: bool = not camera.is_position_behind(place) and _marker_layer.get_rect().has_point(point)
		_markers[id].visible = is_seen
		_markers[id].show_at(point, delta)
		if not is_seen:
			_called_cell = cell
			is_one_unseen = true
	_call.visible = is_one_unseen


# Une pensée n'est pas une alerte : ni cadre ni bouton, la voix de l'IA posée sur un voile sombre.
func _show_entry(entry: StoryEntry) -> void:
	_entry_panel = UiPalette.make_panel(_make_shade())
	_entry_panel.custom_minimum_size.x = THOUGHT_WIDTH + THOUGHT_MARGIN.x
	_entry_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_entry_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	_entry_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	_entry_edge.add_child(_entry_panel)
	var box: VBoxContainer = ProtoUi.add_box(_entry_panel, 8)
	UiPalette.add_title(box, "Je pense : %s" % entry.title, ProtoUi.TEXT_SIZE + 3).modulate.a = 0.75
	_entry_text = ProtoUi.add_label(box, entry.text, ProtoUi.TEXT_SIZE, ProtoUi.AI_SIGNAL)
	_entry_text.theme_type_variation = &"AiVoice"
	_entry_text.visible_characters = 0
	_entry_text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_entry_panel.gui_input.connect(_on_entry_input)
	_shown_letters = 0.0
	_entry_left = READ_SECONDS + entry.text.length() * (READ_SECONDS_PER_LETTER + 1.0 / LETTERS_PER_SECOND)


func _on_entry_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_close_entry()


func _close_entry() -> void:
	_entry_panel.queue_free()
	_entry_panel = null


func _make_shade() -> StyleBoxTexture:
	var fade: Gradient = Gradient.new()
	fade.offsets = [0.0, 0.22, 1.0]
	fade.colors = [Color(THOUGHT_SHADE, 0.0), THOUGHT_SHADE, THOUGHT_SHADE]
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = fade
	var style: StyleBoxTexture = StyleBoxTexture.new()
	style.texture = texture
	style.content_margin_left = THOUGHT_MARGIN.x
	style.content_margin_right = THOUGHT_MARGIN.y
	style.content_margin_top = THOUGHT_MARGIN.y
	style.content_margin_bottom = THOUGHT_MARGIN.y
	return style


func _make_bar(color: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	return style
