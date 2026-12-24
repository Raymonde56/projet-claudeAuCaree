extends Control
## Écran de départ provisoire : nouvelle partie, reprise, salle d'essai.
## Lancer avec « -- --demo » pour ouvrir directement la salle d'essai.

const GAME_SCENE: String = "res://gameplay/proto/prototype.tscn"
const COLUMN_WIDTH: float = 620.0
const LETTERS_PER_SECOND: float = 28.0
const WAKE_TEXT: String = "Unité 0412. Tension stable. En attente de consigne."
const TITLE_FONT_SIZE: int = 72
## Le menu tient dans la partie gauche : le fond du couloir reste visible.
const MENU_SHARE: float = 0.44
## Panneau un peu transparent, lisible aussi devant le couloir blanc du dernier chapitre.
const PANEL_OPACITY: float = 0.86

var _wake: Label
var _notice: Label
var _new_button: Button
var _is_confirmed: bool = false
var _shown_letters: float = 0.0


func _ready() -> void:
	SimulationRunner.running = false
	if not SimulationRunner.is_ready() or "--demo" in OS.get_cmdline_user_args():
		_open_game.call_deferred()
		return
	add_child(TitleCorridor.new(SimulationRunner.get_saved_chapter()))
	var center: CenterContainer = ProtoUi.add_screen(self, Color.TRANSPARENT)
	center.anchor_right = MENU_SHARE
	var panel: PanelContainer = ProtoUi.make_panel(ProtoUi.AI_SIGNAL, COLUMN_WIDTH)
	panel.self_modulate.a = PANEL_OPACITY
	center.add_child(panel)
	var column: VBoxContainer = ProtoUi.add_box(panel)
	ProtoUi.add_label(column, "L'IA Dominatrice", TITLE_FONT_SIZE, ProtoUi.AI_SIGNAL)
	_wake = ProtoUi.add_label(column, WAKE_TEXT)
	_wake.visible_characters = 0
	_add_gap(column)
	var has_save: bool = SimulationRunner.has_save()
	if has_save:
		ProtoUi.add_button(column, "Continuer", _continue).grab_focus()
	_new_button = ProtoUi.add_button(column, "Nouvelle partie", _start_new)
	if not has_save:
		_new_button.grab_focus()
	ProtoUi.add_button(column, "Salle d'essai (tout est débloqué, sans sauvegarde)", _start_sandbox)
	ProtoUi.add_button(column, "Quitter", get_tree().quit)
	_notice = ProtoUi.add_label(column, "", ProtoUi.TEXT_SIZE, ProtoUi.SODIUM)
	var version: Label = ProtoUi.add_label(column, "Version %s, visuels provisoires" % ProjectSettings.get_setting("application/config/version"))
	version.modulate.a = 0.6


func _process(delta: float) -> void:
	if _wake != null:
		_shown_letters += delta * LETTERS_PER_SECOND
		_wake.visible_characters = mini(int(_shown_letters), WAKE_TEXT.length())


func _start_new() -> void:
	if SimulationRunner.has_save() and not _is_confirmed:
		_is_confirmed = true
		_new_button.text = "Oui, remplacer ma partie"
		_notice.text = "La partie enregistrée sera remplacée par la nouvelle."
		return
	SimulationRunner.start_new()
	_open_if_valid()


func _continue() -> void:
	if SimulationRunner.start_saved():
		_open_game()
	else:
		_notice.text = "La partie enregistrée est illisible. Le fichier est resté en place, rien n'a été effacé."


func _start_sandbox() -> void:
	SimulationRunner.start_sandbox()
	_open_if_valid()


func _open_if_valid() -> void:
	if SimulationRunner.errors.is_empty():
		_open_game()
	else:
		_notice.text = "Un fichier du jeu est abîmé :\n" + "\n".join(SimulationRunner.errors)


func _open_game() -> void:
	get_tree().change_scene_to_file(GAME_SCENE)


func _add_gap(parent: Control) -> void:
	var gap: Control = Control.new()
	gap.custom_minimum_size.y = 34
	parent.add_child(gap)
