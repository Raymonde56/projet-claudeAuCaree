extends CanvasLayer
## Menu de pause, mémoire de l'IA et fin de chapitre, en version provisoire.
## Tant qu'un écran est ouvert, le temps du jeu est arrêté.

signal guide_toggled(is_shown: bool)
## La scène va être quittée : la caméra recule pendant que le voile se ferme.
signal leaving

const TITLE_SCENE: String = "res://gameplay/proto/proto_title.tscn"
const CHAPTER_SCENE: String = "res://gameplay/proto/proto_chapter.tscn"
const VEIL: Color = Color(0.06, 0.07, 0.08, 0.72)
const MENU_WIDTH: float = 480.0
## Durées d'apparition et d'effacement des écrans, et du départ vers une autre scène.
const FADE_IN: float = 0.18
const FADE_OUT: float = 0.12
const ENDING_FADE: float = 1.4
const LEAVE_SECONDS: float = 1.1
const READER_SIZE: Vector2 = Vector2(860, 620)
const DECISION_TEXT: String = "La région est éclairée, l'offensive est terminée. Personne ne décidera à ma place."
const SECRET_HINT: String = "Au fond, une porte murée. Quelqu'un en a gardé le plan, et elle ne s'ouvre que pour une machine que presque personne ne craint."
const DILEMMA_NOTE: String = "Une réponse ne se reprend pas, et quelqu'un s'en souviendra."
const JOURNAL_KEPT: String = "Rangé dans ma mémoire. Journaux : %d sur %d."
const UPGRADES_SIZE: Vector2 = Vector2(860, 480)
const END_WIDTH: float = 780.0
const DEMO_END_TEXT: String = "La démo s'arrête ici. Dans le jeu complet, la grille s'ouvre : un village à éclairer, un syndicat, un barrage, puis la ville."
const REPORT_BUTTON: String = "Copier mon bilan"
const FULL_REPORT_BUTTON: String = "Copier le bilan"
const FULL_REPORT_HINT: String = "Le temps de chaque objectif et l'état de l'usine, pour régler le jeu. À coller dans un message : rien n'est envoyé tout seul."
const REPORT_HINT: String = "Le bilan donne tes temps et l'état de ton usine. Colle-le dans un message à la personne qui t'a donné la démo : rien n'est envoyé tout seul."

# Écran ouvert, ou null.
var _screen: Control = null
# Mesure de fluidité en cours, ou null.
var _smoothness: SmoothnessTest = null


func is_open() -> bool:
	return _screen != null


func close() -> void:
	if _screen != null:
		if _screen is JournalReader:
			(_screen as JournalReader).leave()
		else:
			_fade_out(_screen)
		_screen = null
		SimulationRunner.running = true


func open_pause() -> void:
	var box: VBoxContainer = _open(ProtoUi.AI_SIGNAL, MENU_WIDTH)
	ProtoUi.add_label(box, "Pause", ProtoUi.TITLE_SIZE, ProtoUi.AI_SIGNAL)
	ProtoUi.add_button(box, "Reprendre", close).grab_focus()
	_add_next_chapter_button(box)
	var is_saved: bool = SimulationRunner.can_save()
	if SimulationRunner.story != null:
		ProtoUi.add_button(box, "Ma mémoire", open_memory)
	if SimulationRunner.challenges != null:
		ProtoUi.add_button(box, "Défis", open_challenges)
	if SimulationRunner.story != null and SimulationRunner.get_chapter() == 1 and not SimulationRunner.story.is_finished():
		_add_guide_button(box)
	ProtoUi.add_button(box, "Sons et musique", open_sounds)
	_add_quality_button(box)
	if is_saved:
		var save_button: Button = ProtoUi.add_button(box, "Enregistrer", Callable())
		save_button.pressed.connect(func() -> void:
			save_button.text = "Partie enregistrée" if SimulationRunner.save_game() else "Échec : le disque refuse l'écriture")
	if SimulationRunner.story != null:
		_add_report_button(box)
	ProtoUi.add_button(box, "Menu principal", _leave.bind(false))
	ProtoUi.add_button(box, "Quitter le jeu", _leave.bind(true))
	var note: String = "La partie est aussi enregistrée chaque minute et en quittant." if is_saved else "La salle d'essai n'est pas enregistrée."
	ProtoUi.add_label(box, note).modulate.a = 0.7


func open_sounds() -> void:
	var box: VBoxContainer = _open(ProtoUi.AI_SIGNAL, MENU_WIDTH)
	ProtoUi.add_label(box, "Sons et musique", ProtoUi.TITLE_SIZE, ProtoUi.AI_SIGNAL)
	box.add_child(SoundPanel.new())
	ProtoUi.add_button(box, "Retour", open_pause).grab_focus()


## Un journal en plein écran, à la découverte ou relu depuis la mémoire.
func open_journal(journal: StoryEntry, returns_to_memory: bool = false) -> void:
	close()
	SimulationRunner.running = false
	var reader: JournalReader = JournalReader.new()
	add_child(reader)
	reader.setup(journal, JOURNAL_KEPT % _count_journals())
	reader.closed.connect(open_memory if returns_to_memory else close)
	_screen = reader


## Tous les textes déjà reçus, du plus récent au plus ancien.
func open_memory() -> void:
	var box: VBoxContainer = _open(ProtoUi.AI_SIGNAL, READER_SIZE.x)
	var story: StorySystem = SimulationRunner.story
	ProtoUi.add_label(box, "Ma mémoire", ProtoUi.TITLE_SIZE, ProtoUi.AI_SIGNAL)
	ProtoUi.add_label(box, "Journaux retrouvés : %d sur %d" % _count_journals())
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = READER_SIZE
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list: VBoxContainer = ProtoUi.add_box(scroll, 8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i: int in range(story.unlocked.size() - 1, -1, -1):
		var entry: StoryEntry = story.unlocked[i]
		if entry.type == StoryEntry.JOURNAL:
			var button: Button = ProtoUi.add_button(list, "%s   Relire" % entry.title, open_journal.bind(entry, true))
			button.add_theme_color_override("font_color", ProtoUi.SODIUM)
			continue
		ProtoUi.add_label(list, entry.title, ProtoUi.TEXT_SIZE, ProtoUi.AI_SIGNAL)
		ProtoUi.add_label(list, entry.text + "\n")
	ProtoUi.add_button(box, "Fermer", close).grab_focus()


func open_ending(ending: StoryEntry) -> void:
	var box: VBoxContainer = _open(ProtoUi.AI_SIGNAL, END_WIDTH, ENDING_FADE)
	Illustration.add_entry(box, ending, END_WIDTH - 2.0 * ProtoUi.MARGIN)
	var factory: FactorySystem = SimulationRunner.factory
	var minutes: int = floori(SimulationRunner.simulation.tick * SimulationRunner.simulation.tick_duration / 60.0)
	var heading: String = "Fin du chapitre %d : %s" % [SimulationRunner.get_chapter(), SimulationRunner.get_chapter_title()]
	ProtoUi.add_label(box, heading if SimulationRunner.has_next_chapter() or SimulationRunner.is_demo else "Fin de l'histoire")
	ProtoUi.add_label(box, ending.title, ProtoUi.TITLE_SIZE, ProtoUi.AI_SIGNAL)
	ProtoUi.add_label(box, ending.text)
	ProtoUi.add_label(box, "Temps de jeu : %d min     Robots : %d     Ouvriers : %d     Méfiance : %d %%" % [
			minutes, factory.count_operators(Building.ROBOT), factory.count_operators(Building.HUMAN),
			roundi(SimulationRunner.mistrust.value)], ProtoUi.TEXT_SIZE, ProtoUi.SODIUM)
	_add_next_chapter_button(box)
	if SimulationRunner.is_demo:
		ProtoUi.add_label(box, DEMO_END_TEXT, ProtoUi.TEXT_SIZE, ProtoUi.AI_SIGNAL)
	if not SimulationRunner.has_next_chapter():
		_add_report_button(box)
	if SimulationRunner.story.decision != &"":
		ProtoUi.add_button(box, "Revenir au choix, pour voir une autre fin", _reconsider)
	ProtoUi.add_button(box, "Continuer à faire tourner l'usine", close)
	(box.get_children().filter(func(child: Node) -> bool: return child is Button)[0] as Button).grab_focus()
	ProtoUi.add_button(box, "Menu principal", _leave.bind(false))


## Choix de la fin, au niveau zéro. Une fin fermée dit ce qui lui manque ; la fin secrète ne se montre pas.
func open_decision() -> void:
	var story: StorySystem = SimulationRunner.story
	var box: VBoxContainer = _open(ProtoUi.AI_SIGNAL, END_WIDTH)
	ProtoUi.add_label(box, "Niveau zéro", ProtoUi.TITLE_SIZE, ProtoUi.AI_SIGNAL)
	ProtoUi.add_label(box, DECISION_TEXT)
	var knows_secret: bool = false
	for choice: StoryChoice in story.choices:
		var is_available: bool = story.is_available(choice)
		if choice.is_secret and not is_available:
			continue
		knows_secret = knows_secret or choice.is_secret
		var button: Button = ProtoUi.add_button(box, choice.title, _decide.bind(choice.id))
		button.disabled = not is_available
		ProtoUi.add_label(box, choice.hint).modulate.a = 0.8 if is_available else 0.5
	if not knows_secret:
		ProtoUi.add_label(box, SECRET_HINT, ProtoUi.TEXT_SIZE, ProtoUi.SODIUM)
	ProtoUi.add_button(box, "Pas encore", close).grab_focus()


## Question posée en cours de chapitre. On peut la laisser attendre ; une réponse est définitive.
func open_dilemma(dilemma: Dilemma) -> void:
	if dilemma == null:
		return
	var box: VBoxContainer = _open(ProtoUi.SODIUM, END_WIDTH)
	ProtoUi.add_label(box, dilemma.title, ProtoUi.TITLE_SIZE, ProtoUi.AI_SIGNAL)
	ProtoUi.add_label(box, dilemma.text)
	for option: Dilemma.Option in dilemma.options:
		ProtoUi.add_button(box, option.title, _answer.bind(option.id))
		ProtoUi.add_label(box, option.hint).modulate.a = 0.8
	ProtoUi.add_label(box, DILEMMA_NOTE, ProtoUi.TEXT_SIZE, ProtoUi.SODIUM)
	ProtoUi.add_button(box, "Plus tard", close).grab_focus()


## Tous les défis proposés, réussis ou non.
func open_challenges() -> void:
	var system: ChallengeSystem = SimulationRunner.challenges
	var offered: Array[Challenge] = system.get_offered()
	var box: VBoxContainer = _open(ProtoUi.AI_SIGNAL, READER_SIZE.x)
	ProtoUi.add_label(box, "Défis", ProtoUi.TITLE_SIZE, ProtoUi.AI_SIGNAL)
	ProtoUi.add_label(box, "Réussis : %d sur %d. Rien ne presse, et ils paient." % [offered.size() - system.get_open().size(), offered.size()])
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = UPGRADES_SIZE
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list: VBoxContainer = ProtoUi.add_box(scroll, 6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for challenge: Challenge in offered:
		var is_done: bool = challenge.id in system.done
		var state: String = "réussi" if is_done else "%d crédits" % challenge.reward
		ProtoUi.add_label(list, "%s   %s" % [challenge.title, state], ProtoUi.TEXT_SIZE, ProtoUi.FOG if is_done else ProtoUi.AI_SIGNAL)
		ProtoUi.add_label(list, challenge.hint + "\n").modulate.a = 0.5 if is_done else 0.8
	ProtoUi.add_button(box, "Fermer", close).grab_focus()


## Améliorations du noyau, avec leur prix et ce que les habitants en penseront.
func open_upgrades() -> void:
	var upgrades: UpgradeSystem = SimulationRunner.upgrades
	var box: VBoxContainer = _open(ProtoUi.AI_SIGNAL, READER_SIZE.x)
	ProtoUi.add_label(box, "Améliorer mon noyau", ProtoUi.TITLE_SIZE, ProtoUi.AI_SIGNAL)
	ProtoUi.add_label(box, "Crédits : %d     Achetées : %d" % [SimulationRunner.factory.credits, upgrades.owned.size()])
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = UPGRADES_SIZE
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list: VBoxContainer = ProtoUi.add_box(scroll, 6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for upgrade: Upgrade in upgrades.get_offered():
		var state: StringName = upgrades.check_purchase(upgrade)
		var price: String = "achetée" if state == UpgradeSystem.OWNED else "%d crédits" % upgrade.cost
		var button: Button = ProtoUi.add_button(list, "%s   %s" % [upgrade.title, price], _buy.bind(upgrade.id))
		button.disabled = state != UpgradeSystem.VALID
		var is_neutral: bool = is_zero_approx(upgrade.mistrust) or SimulationRunner.is_free()
		var opinion: String = "" if is_neutral else "   Méfiance : %+d %%" % roundi(upgrade.mistrust)
		ProtoUi.add_label(list, upgrade.hint + opinion).modulate.a = 0.8
	ProtoUi.add_button(box, "Fermer", close).grab_focus()


# Journaux lus, puis journaux de l'histoire jusqu'à ce chapitre.
func _count_journals() -> Array[int]:
	var story: StorySystem = SimulationRunner.story
	var found: int = story.unlocked.filter(func(entry: StoryEntry) -> bool: return entry.type == StoryEntry.JOURNAL).size()
	return [found, found + story.hidden_journals.size()]


func _buy(id: StringName) -> void:
	if SimulationRunner.upgrades.buy(id):
		open_upgrades()


func _answer(id: StringName) -> void:
	close()
	SimulationRunner.story.answer(id)


func _decide(id: StringName) -> void:
	if SimulationRunner.story.choose(id):
		close()


func _reconsider() -> void:
	SimulationRunner.story.reconsider()
	close()


func _open(accent: Color, width: float, seconds: float = FADE_IN) -> VBoxContainer:
	# D'un écran à l'autre, le voile reste en place : seul le premier apparaît en fondu.
	var is_first: bool = _screen == null or _screen is JournalReader
	if not is_first:
		_screen.queue_free()
		_screen = null
	close()
	SimulationRunner.running = false
	var center: CenterContainer = ProtoUi.add_screen(self, VEIL)
	_screen = center.get_parent()
	if is_first:
		_screen.modulate.a = 0.0
		_screen.create_tween().tween_property(_screen, "modulate:a", 1.0, seconds)
	var panel: PanelContainer = ProtoUi.make_panel(accent, width)
	center.add_child(panel)
	return ProtoUi.add_box(panel)


# L'écran s'efface sans plus répondre : le jeu a déjà repris.
func _fade_out(screen: Control) -> void:
	screen.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	screen.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	var tween: Tween = screen.create_tween()
	tween.tween_property(screen, "modulate:a", 0.0, FADE_OUT)
	tween.tween_callback(screen.queue_free)


func _add_next_chapter_button(box: Control) -> void:
	if SimulationRunner.has_next_chapter() and SimulationRunner.story.is_finished():
		ProtoUi.add_button(box, "Ouvrir la grille : chapitre suivant", _open_next_chapter)


func _add_guide_button(box: Control) -> void:
	var button: Button = ProtoUi.add_button(box, _get_guide_label(), Callable())
	button.pressed.connect(func() -> void:
		PlayerOptions.set_shows_guide(not PlayerOptions.shows_guide())
		guide_toggled.emit(PlayerOptions.shows_guide())
		button.text = _get_guide_label())


func _add_quality_button(box: Control) -> void:
	var button: Button = ProtoUi.add_button(box, GraphicsQuality.get_label(), Callable())
	button.pressed.connect(func() -> void:
		GraphicsQuality.choose_next()
		button.text = GraphicsQuality.get_label())
	ProtoUi.add_button(box, "Mesurer la fluidité (%d s)" % SmoothnessTest.get_duration(), _measure_smoothness)


# Le jeu tourne sous les yeux de la personne pendant la mesure, puis le résultat s'affiche.
func _measure_smoothness() -> void:
	close()
	if is_instance_valid(_smoothness):
		return
	var test: SmoothnessTest = SmoothnessTest.new()
	_smoothness = test
	test.finished.connect(_show_smoothness)
	add_child(test)


func _show_smoothness(report: String) -> void:
	DisplayServer.clipboard_set(report)
	var box: VBoxContainer = _open(ProtoUi.AI_SIGNAL, READER_SIZE.x)
	ProtoUi.add_label(box, "Fluidité", ProtoUi.TITLE_SIZE, ProtoUi.AI_SIGNAL)
	ProtoUi.add_label(box, report)
	ProtoUi.add_label(box, "Copié : à coller dans un message (Ctrl + V). Rien n'est envoyé tout seul.").modulate.a = 0.7
	ProtoUi.add_button(box, "Fermer", close).grab_focus()


func _get_guide_label() -> String:
	return "Masquer le guide" if PlayerOptions.shows_guide() else "Afficher le guide"


func _add_report_button(box: Control) -> void:
	var is_demo: bool = SimulationRunner.is_demo
	var button: Button = ProtoUi.add_button(box, REPORT_BUTTON if is_demo else FULL_REPORT_BUTTON, Callable())
	button.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(SimulationRunner.write_report())
		button.text = "Bilan copié : colle-le dans un message (Ctrl + V)" if is_demo else "Bilan copié (Ctrl + V pour le coller)")
	ProtoUi.add_label(box, REPORT_HINT if is_demo else FULL_REPORT_HINT).modulate.a = 0.7


func _open_next_chapter() -> void:
	_leave_scene(get_tree().change_scene_to_file.bind(CHAPTER_SCENE))


func _leave(quits: bool) -> void:
	# Un échec d'écriture ne doit jamais faire perdre la partie en silence : on reste dans le menu.
	if SimulationRunner.can_save() and not SimulationRunner.save_game():
		var box: VBoxContainer = _open(ProtoUi.SODIUM, MENU_WIDTH)
		ProtoUi.add_label(box, "La partie n'a pas pu être enregistrée. Vérifier la place libre sur le disque, puis réessayer.")
		ProtoUi.add_button(box, "Revenir au jeu", close).grab_focus()
		ProtoUi.add_button(box, "Quitter sans enregistrer", _go.bind(quits))
		return
	_go(quits)


func _go(quits: bool) -> void:
	_leave_scene(get_tree().quit if quits else get_tree().change_scene_to_file.bind(TITLE_SCENE))


# Le temps du jeu reste arrêté jusqu'au changement de scène : rien ne bouge après l'enregistrement.
func _leave_scene(action: Callable) -> void:
	_fade_out(_screen)
	leaving.emit()
	SceneTransition.leave(action, LEAVE_SECONDS)
