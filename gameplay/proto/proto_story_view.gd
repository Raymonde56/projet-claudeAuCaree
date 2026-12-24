extends CanvasLayer
## Objectif en cours, textes reçus et lanternes des journaux cachés, en version provisoire.

const OBJECTIVE_WIDTH: float = 440.0
const ENTRY_WIDTH: float = 560.0
const EDGE: int = 24
const LETTERS_PER_SECOND: float = 45.0
# Temps laissé pour lire : une base, plus un peu par lettre.
const READ_SECONDS: float = 4.0
const READ_SECONDS_PER_LETTER: float = 0.035
const LANTERN_HEIGHT: float = 0.55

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
var _lanterns: Dictionary[StringName, Node3D] = {}
var _menu: CanvasLayer


## `world` : nœud 3D qui porte les lanternes. `robot_key` : touche citée par les consignes.
func setup(story: StorySystem, menu: CanvasLayer, world: Node3D, robot_key: String) -> void:
	_robot_key = robot_key
	_story = story
	_menu = menu
	Events.story_entry_unlocked.connect(_on_entry_unlocked)
	_build_objective_panel()
	_entry_edge = _make_right_edge()
	for id: StringName in story.hidden_journals:
		_lanterns[id] = _make_lantern(story.hidden_journals[id])
		world.add_child(_lanterns[id])


## `advice` : consigne du guide, qui remplace celle de l'objectif ; vide sans guide.
func refresh(advice: String = "") -> void:
	var objective: Objective = _story.get_objective()
	_progress.visible = objective != null
	_progress_text.visible = objective != null
	if objective != null:
		_objective_title.text = objective.title
		_objective_hint.text = advice if advice != "" else objective.hint.format({"robot_key": _robot_key, "order_key": UiTexts.get_key(&"accept_order"), "mast_key": UiTexts.get_key(&"build_mast"),
				"build_key": UiTexts.get_key(&"build_menu"), "help_key": UiTexts.get_key(&"toggle_help")})
		_progress.max_value = objective.amount
		_progress.value = _story.get_progress()
		_progress_text.text = _describe_progress(objective)
	else:
		_show_finished()


func _describe_progress(objective: Objective) -> String:
	var text: String = "%d / %d" % [floori(_story.get_progress()), roundi(objective.amount)]
	if objective.goal == &"rate":
		text += " par minute"
	if objective.hold_seconds > 0.0:
		text += "   À tenir encore %d s" % ceili(_story.get_hold_left())
	return text


## Cache aussi les lanternes, qui ne sont pas dans ce calque.
func set_shown(is_shown: bool) -> void:
	visible = is_shown
	set_process(is_shown and _story != null)
	for lantern: Node3D in _lanterns.values():
		lantern.visible = is_shown


func _show_finished() -> void:
	_objective_title.text = "Chapitre terminé"
	var can_continue: bool = SimulationRunner.has_next_chapter()
	if can_continue:
		_objective_hint.text = "Ouvre le menu (Échap) pour passer au chapitre suivant."
	elif SimulationRunner.is_demo:
		_objective_hint.text = "C'était la fin de la démo. Ton bilan t'attend dans le menu (Échap)."
	else:
		_objective_hint.text = "C'était la fin de l'histoire. L'usine peut continuer de tourner."


func _process(delta: float) -> void:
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


func _on_entry_unlocked(id: StringName, type: StringName) -> void:
	var entry: StoryEntry = _story.unlocked.back()
	if _lanterns.has(id):
		_lanterns[id].queue_free()
		_lanterns.erase(id)
	if type == StoryEntry.ENDING:
		_menu.open_ending.call_deferred(entry)
	else:
		_waiting.append(entry)


func _build_objective_panel() -> void:
	_objective_panel = ProtoUi.make_panel(ProtoUi.AI_SIGNAL, OBJECTIVE_WIDTH)
	_objective_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	_objective_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_make_right_edge().add_child(_objective_panel)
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


func _show_entry(entry: StoryEntry) -> void:
	var is_journal: bool = entry.type == StoryEntry.JOURNAL
	var accent: Color = ProtoUi.SODIUM if is_journal else ProtoUi.AI_SIGNAL
	_entry_panel = ProtoUi.make_panel(accent, ENTRY_WIDTH)
	_entry_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	_entry_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	_entry_edge.add_child(_entry_panel)
	var box: VBoxContainer = ProtoUi.add_box(_entry_panel, 8)
	Illustration.add_entry(box, entry, ENTRY_WIDTH - 2.0 * ProtoUi.MARGIN)
	ProtoUi.add_label(box, entry.title, ProtoUi.TEXT_SIZE, accent)
	_entry_text = ProtoUi.add_label(box, entry.text)
	_entry_text.visible_characters = 0
	_entry_text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	ProtoUi.add_label(box, "Clic : fermer").modulate.a = 0.5
	_entry_panel.gui_input.connect(_on_entry_input)
	_shown_letters = 0.0
	_entry_left = READ_SECONDS + entry.text.length() * (READ_SECONDS_PER_LETTER + 1.0 / LETTERS_PER_SECOND)


func _on_entry_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_close_entry()


func _close_entry() -> void:
	_entry_panel.queue_free()
	_entry_panel = null


# Une vieille lanterne marque l'endroit où un journal attend.
func _make_lantern(cell: Vector2i) -> Node3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = ProtoUi.SODIUM
	material.emission_enabled = true
	material.emission = ProtoUi.SODIUM
	var glass: MeshInstance3D = _make_box(Vector3(0.16, 0.2, 0.16), LANTERN_HEIGHT, material)
	var pole_material: StandardMaterial3D = StandardMaterial3D.new()
	pole_material.albedo_color = Color("#747A7A")
	var pole: MeshInstance3D = _make_box(Vector3(0.05, LANTERN_HEIGHT, 0.05), LANTERN_HEIGHT / 2.0, pole_material)
	var lantern: Node3D = Node3D.new()
	lantern.position = Vector3(cell.x, 0.0, cell.y)
	lantern.add_child(glass)
	lantern.add_child(pole)
	return lantern


func _make_box(size: Vector3, height: float, material: Material) -> MeshInstance3D:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = box
	instance.material_override = material
	instance.position.y = height
	return instance


func _make_bar(color: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	return style
