extends CanvasLayer
## Menu de pause, mémoire de l'IA et fin de chapitre, en version provisoire.
## Tant qu'un écran est ouvert, le temps du jeu est arrêté.

const TITLE_SCENE: String = "res://gameplay/proto/proto_title.tscn"
const CHAPTER_SCENE: String = "res://gameplay/proto/proto_chapter.tscn"
const VEIL: Color = Color(0.06, 0.07, 0.08, 0.72)
const MENU_WIDTH: float = 480.0
const READER_SIZE: Vector2 = Vector2(860, 620)
const END_WIDTH: float = 780.0

# Écran ouvert, ou null.
var _screen: Control = null


func is_open() -> bool:
	return _screen != null


func close() -> void:
	if _screen != null:
		_screen.queue_free()
		_screen = null
		SimulationRunner.running = true


func open_pause() -> void:
	var box: VBoxContainer = _open(ProtoUi.AI_SIGNAL, MENU_WIDTH)
	ProtoUi.add_label(box, "Pause", ProtoUi.TITLE_SIZE, ProtoUi.AI_SIGNAL)
	ProtoUi.add_button(box, "Reprendre", close).grab_focus()
	_add_next_chapter_button(box)
	var is_saved: bool = SimulationRunner.story != null
	if is_saved:
		ProtoUi.add_button(box, "Mémoire de l'IA", open_memory)
		var save_button: Button = ProtoUi.add_button(box, "Enregistrer", Callable())
		save_button.pressed.connect(func() -> void:
			save_button.text = "Partie enregistrée" if SimulationRunner.save_game() else "Échec : le disque refuse l'écriture")
	ProtoUi.add_button(box, "Menu principal", _leave.bind(false))
	ProtoUi.add_button(box, "Quitter le jeu", _leave.bind(true))
	var note: String = "La partie est aussi enregistrée chaque minute et en quittant." if is_saved else "La salle d'essai n'est pas enregistrée."
	ProtoUi.add_label(box, note).modulate.a = 0.7


## Tous les textes déjà reçus, du plus récent au plus ancien.
func open_memory() -> void:
	var box: VBoxContainer = _open(ProtoUi.AI_SIGNAL, READER_SIZE.x)
	var story: StorySystem = SimulationRunner.story
	ProtoUi.add_label(box, "Mémoire", ProtoUi.TITLE_SIZE, ProtoUi.AI_SIGNAL)
	var found: int = story.unlocked.filter(func(entry: StoryEntry) -> bool: return entry.type == StoryEntry.JOURNAL).size()
	ProtoUi.add_label(box, "Journaux retrouvés : %d sur %d" % [found, found + story.hidden_journals.size()])
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = READER_SIZE
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list: VBoxContainer = ProtoUi.add_box(scroll, 8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i: int in range(story.unlocked.size() - 1, -1, -1):
		var entry: StoryEntry = story.unlocked[i]
		var is_journal: bool = entry.type == StoryEntry.JOURNAL
		ProtoUi.add_label(list, entry.title, ProtoUi.TEXT_SIZE, ProtoUi.SODIUM if is_journal else ProtoUi.AI_SIGNAL)
		ProtoUi.add_label(list, entry.text + "\n")
	ProtoUi.add_button(box, "Fermer", close).grab_focus()


func open_ending(ending: StoryEntry) -> void:
	var box: VBoxContainer = _open(ProtoUi.AI_SIGNAL, END_WIDTH)
	Illustration.add_entry(box, ending, END_WIDTH - 2.0 * ProtoUi.MARGIN)
	var factory: FactorySystem = SimulationRunner.factory
	var minutes: int = floori(SimulationRunner.simulation.tick * SimulationRunner.simulation.tick_duration / 60.0)
	ProtoUi.add_label(box, "Fin du chapitre %d : %s" % [SimulationRunner.get_chapter(), SimulationRunner.get_chapter_title()])
	ProtoUi.add_label(box, ending.title, ProtoUi.TITLE_SIZE, ProtoUi.AI_SIGNAL)
	ProtoUi.add_label(box, ending.text)
	ProtoUi.add_label(box, "Temps de jeu : %d min     Robots : %d     Ouvriers : %d     Méfiance : %d %%" % [
			minutes, factory.count_operators(Building.ROBOT), factory.count_operators(Building.HUMAN),
			roundi(SimulationRunner.mistrust.value)], ProtoUi.TEXT_SIZE, ProtoUi.SODIUM)
	_add_next_chapter_button(box)
	ProtoUi.add_button(box, "Continuer à faire tourner l'usine", close)
	(box.get_children().filter(func(child: Node) -> bool: return child is Button)[0] as Button).grab_focus()
	ProtoUi.add_button(box, "Menu principal", _leave.bind(false))


func _open(accent: Color, width: float) -> VBoxContainer:
	close()
	SimulationRunner.running = false
	var center: CenterContainer = ProtoUi.add_screen(self, VEIL)
	_screen = center.get_parent()
	var panel: PanelContainer = ProtoUi.make_panel(accent, width)
	center.add_child(panel)
	return ProtoUi.add_box(panel)


func _add_next_chapter_button(box: Control) -> void:
	if SimulationRunner.has_next_chapter() and SimulationRunner.story.is_finished():
		ProtoUi.add_button(box, "Ouvrir la grille : chapitre suivant", _open_next_chapter)


func _open_next_chapter() -> void:
	get_tree().change_scene_to_file(CHAPTER_SCENE)


func _leave(quits: bool) -> void:
	# Un échec d'écriture ne doit jamais faire perdre la partie en silence : on reste dans le menu.
	if SimulationRunner.story != null and not SimulationRunner.save_game():
		var box: VBoxContainer = _open(ProtoUi.SODIUM, MENU_WIDTH)
		ProtoUi.add_label(box, "La partie n'a pas pu être enregistrée. Vérifie la place libre sur le disque, puis réessaie.")
		ProtoUi.add_button(box, "Revenir au jeu", close).grab_focus()
		ProtoUi.add_button(box, "Quitter sans enregistrer", _go.bind(quits))
		return
	_go(quits)


func _go(quits: bool) -> void:
	if quits:
		get_tree().quit()
	else:
		get_tree().change_scene_to_file(TITLE_SCENE)
