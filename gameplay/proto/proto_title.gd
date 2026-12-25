extends Control
## Écran de départ provisoire : nouvelle partie, reprise, mode libre, salle d'essai.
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
## Le menu s'efface dans la première part du passage, en glissant vers la gauche.
const PANEL_LEAVES: float = 0.3
const PANEL_SLIDE: float = 90.0
const PLUNGE_SECONDS: float = 1.7
const QUIT_SECONDS: float = 0.6
const RUNNING_REGION: StringName = &"running"
const REGION_STARTS: Dictionary[StringName, String] = {
	RUNNING_REGION: "Déjà en marche : un train et des camions roulent",
	&"empty": "Partir de zéro : tout reste à construire",
}
const REGION_HINT: String = "L'usine, les mines et la ville sont trois lieux séparés. Touche M : les voir tous et passer de l'un à l'autre."

var _corridor: TitleCorridor
var _screen: Control
var _wake: Label
var _notice: Label
var _new_button: Button
var _is_confirmed: bool = false
# Boutons affichés : l'accueil, ou les cartes du mode libre.
var _buttons: VBoxContainer
# Carte à confirmer avant de remplacer la partie libre (vide : aucune).
var _confirmed_map: StringName = &""
var _shown_letters: float = 0.0


func _ready() -> void:
	SimulationRunner.running = false
	if not SimulationRunner.is_ready() or "--demo" in OS.get_cmdline_user_args():
		_open_game.call_deferred()
		return
	_corridor = TitleCorridor.new(SimulationRunner.get_saved_chapter())
	add_child(_corridor)
	var center: CenterContainer = ProtoUi.add_screen(self, Color.TRANSPARENT)
	center.anchor_right = MENU_SHARE
	_screen = center.get_parent()
	var panel: PanelContainer = ProtoUi.make_panel(ProtoUi.AI_SIGNAL, COLUMN_WIDTH)
	panel.self_modulate.a = PANEL_OPACITY
	center.add_child(panel)
	var column: VBoxContainer = ProtoUi.add_box(panel)
	ProtoUi.add_label(column, "L'IA Dominatrice", TITLE_FONT_SIZE, ProtoUi.AI_SIGNAL)
	_wake = ProtoUi.add_label(column, WAKE_TEXT)
	_wake.visible_characters = 0
	_add_gap(column)
	_buttons = ProtoUi.add_box(column)
	_notice = ProtoUi.add_label(column, "", ProtoUi.TEXT_SIZE, ProtoUi.SODIUM)
	var version: Label = ProtoUi.add_label(column, ("Démo %s, premier chapitre et région" if SimulationRunner.is_demo else "Version %s, visuels provisoires") % ProjectSettings.get_setting("application/config/version"))
	version.modulate.a = 0.6
	_show_home()
	Sounds.music.open_title()
	SceneTransition.open()
	_follow_transition()


func _process(delta: float) -> void:
	if _wake != null:
		_follow_transition()
		_shown_letters += delta * LETTERS_PER_SECOND
		_wake.visible_characters = mini(int(_shown_letters), WAKE_TEXT.length())


func _show_home() -> void:
	_clear()
	var has_save: bool = SimulationRunner.has_save()
	if has_save:
		ProtoUi.add_button(_buttons, "Continuer", _continue).grab_focus()
	_new_button = ProtoUi.add_button(_buttons, "Nouvelle partie", _start_new)
	if not has_save:
		_new_button.grab_focus()
	if SimulationRunner.is_demo:
		ProtoUi.add_button(_buttons, "La région et ses trains (essai)", _show_region)
	else:
		ProtoUi.add_button(_buttons, "Mode libre (construire sans menace)", _show_free_maps)
		ProtoUi.add_button(_buttons, "Salle d'essai (tout est débloqué, sans sauvegarde)", _start_sandbox)
	ProtoUi.add_button(_buttons, "Sons et musique", _show_sounds)
	ProtoUi.add_button(_buttons, "Crédits", _show_credits)
	ProtoUi.add_button(_buttons, "Quitter", _quit)


func _show_sounds() -> void:
	_clear()
	_buttons.add_child(SoundPanel.new())
	ProtoUi.add_button(_buttons, "Retour", _show_home).grab_focus()


func _show_credits() -> void:
	_clear()
	_buttons.add_child(CreditsPanel.new())
	ProtoUi.add_button(_buttons, "Retour", _show_home).grab_focus()


# `asked_map` : carte dont il faut confirmer le remplacement, ou vide.
func _show_free_maps(asked_map: StringName = &"") -> void:
	_clear()
	_confirmed_map = asked_map
	if SimulationRunner.has_free_save():
		ProtoUi.add_button(_buttons, "Reprendre ma partie libre", _continue_free).grab_focus()
	var errors: Array[String] = []
	for map: FreeMap in FreeMap.load_all(errors):
		var is_asked: bool = map.id == _confirmed_map
		var text: String = "Oui, remplacer par : %s" % map.title if is_asked else "%s   %s" % [map.title, map.hint]
		var button: Button = ProtoUi.add_button(_buttons, text, _start_free.bind(map.id))
		if is_asked or _buttons.get_child_count() == 1:
			button.grab_focus()
	ProtoUi.add_button(_buttons, "Retour", _show_home)
	_notice.text = "\n".join(errors)
	if _confirmed_map != &"":
		_notice.text = "La partie libre enregistrée sera remplacée. Celle de l'histoire ne change pas."


## Démo seulement. `asked` : départ à confirmer, parce qu'il remplace la région enregistrée.
func _show_region(asked: StringName = &"") -> void:
	_clear()
	if SimulationRunner.has_free_save():
		ProtoUi.add_button(_buttons, "Reprendre ma région", _continue_free).grab_focus()
	for start: StringName in REGION_STARTS:
		var text: String = REGION_STARTS[start]
		var button: Button = ProtoUi.add_button(_buttons, "Oui, remplacer ma région" if start == asked else text, _start_region.bind(start, start == asked))
		if start == asked or _buttons.get_child_count() == 1:
			button.grab_focus()
	ProtoUi.add_button(_buttons, "Retour", _show_home)
	_notice.text = REGION_HINT if asked == &"" else "La région enregistrée sera remplacée. L'histoire ne change pas."


func _start_region(start: StringName, is_confirmed: bool) -> void:
	if SimulationRunner.has_free_save() and not is_confirmed:
		_show_region(start)
	elif start == RUNNING_REGION:
		_open_saved(SimulationRunner.start_demo_region())
	else:
		SimulationRunner.start_free(Demo.REGION_MAP)
		_open_if_valid()


func _clear() -> void:
	for child: Node in _buttons.get_children():
		_buttons.remove_child(child)
		child.queue_free()
	_is_confirmed = false
	_confirmed_map = &""
	_notice.text = ""


func _start_free(map_id: StringName) -> void:
	if SimulationRunner.has_free_save() and _confirmed_map != map_id:
		_show_free_maps(map_id)
		return
	SimulationRunner.start_free(map_id)
	_open_if_valid()


func _continue_free() -> void:
	_open_saved(SimulationRunner.start_free_saved())


func _start_new() -> void:
	if SimulationRunner.has_save() and not _is_confirmed:
		_is_confirmed = true
		_new_button.text = "Oui, remplacer ma partie"
		_notice.text = "La partie enregistrée sera remplacée par la nouvelle."
		return
	SimulationRunner.start_new()
	_open_if_valid()


func _continue() -> void:
	_open_saved(SimulationRunner.start_saved())


func _open_saved(is_open: bool) -> void:
	if is_open:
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
	SceneTransition.leave(get_tree().change_scene_to_file.bind(GAME_SCENE), PLUNGE_SECONDS, true)


func _quit() -> void:
	SceneTransition.leave(get_tree().quit, QUIT_SECONDS, true)


# La caméra s'élance dans le couloir pendant que le menu s'efface. À l'ouverture de l'écran, l'inverse.
func _follow_transition() -> void:
	var level: float = SceneTransition.level
	_corridor.rush = level * level
	var gone: float = smoothstep(0.0, PANEL_LEAVES, level)
	_screen.modulate.a = 1.0 - gone
	_screen.position.x = -PANEL_SLIDE * gone


func _add_gap(parent: Control) -> void:
	var gap: Control = Control.new()
	gap.custom_minimum_size.y = 34
	parent.add_child(gap)
