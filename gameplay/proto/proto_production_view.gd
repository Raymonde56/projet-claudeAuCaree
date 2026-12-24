extends CanvasLayer
## Tableau de production, en version provisoire : débits, occupation des machines, causes d'attente et défis.
## Le jeu continue derrière : on corrige sa ligne en regardant les chiffres bouger.

const WIDTH: float = 620.0
const EDGE: int = 24
## Laisse voir le rappel des touches, en bas à gauche.
const BOTTOM_EDGE: int = 96
const REFRESH_SECONDS: float = 0.5
const SHOWN_CHALLENGES: int = 2
const CAUSES: Dictionary[StringName, String] = {
	ProductionStats.TOO_FEW_MAKERS: "manque de %s : il en faut plus",
	ProductionStats.BADLY_ROUTED: "manque de %s : mal acheminé",
	ProductionStats.FULL_OUTPUT: "sortie pleine : la suite ne suit pas",
	ProductionStats.UNLINKED: "sans réseau",
	ProductionStats.STOPPED: "à l'arrêt : épave ou grève",
}

var _stats: ProductionStats
var _factory: FactorySystem
var _wages: Label
var _catalog: FactoryCatalog
## Null dans la salle d'essai.
var _challenges: ChallengeSystem
var _rates: GridContainer
var _machines: GridContainer
var _challenge_box: VBoxContainer
var _wait: float = 0.0


func setup(stats: ProductionStats, factory: FactorySystem, challenges: ChallengeSystem) -> void:
	_stats = stats
	_factory = factory
	_catalog = factory.catalog
	_challenges = challenges
	var edge: MarginContainer = MarginContainer.new()
	edge.set_anchors_preset(Control.PRESET_FULL_RECT)
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edge.add_theme_constant_override("margin_left", EDGE)
	edge.add_theme_constant_override("margin_bottom", BOTTOM_EDGE)
	add_child(edge)
	var panel: PanelContainer = ProtoUi.make_panel(ProtoUi.AI_SIGNAL, WIDTH)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	panel.size_flags_vertical = Control.SIZE_SHRINK_END
	edge.add_child(panel)
	var box: VBoxContainer = ProtoUi.add_box(panel, 8)
	ProtoUi.add_label(box, "Production, dernière minute", ProtoUi.TITLE_SIZE - 4, ProtoUi.AI_SIGNAL)
	_rates = _add_grid(box)
	_rates.columns = 4
	_wages = ProtoUi.add_label(box, "")
	_machines = _add_grid(box)
	_challenge_box = ProtoUi.add_box(box, 4)
	hide()


func toggle() -> void:
	visible = not visible
	_wait = 0.0


func _process(delta: float) -> void:
	_wait -= delta
	if not visible or _stats == null or _wait > 0.0:
		return
	_wait = REFRESH_SECONDS
	_fill_rates()
	_fill_wages()
	_fill_machines()
	_fill_challenges()


func _fill_rates() -> void:
	_clear(_rates)
	for text: String in ["", "produit", "livré", "payé plein tarif"]:
		_add_cell(_rates, text, ProtoUi.FOG)
	for item: StringName in _catalog.prices:
		var produced: int = _stats.get_produced(item)
		var delivered: int = _stats.get_delivered(item)
		if produced > 0 or delivered > 0:
			_add_cell(_rates, UiTexts.NAMES[item].capitalize(), ProtoUi.AI_SIGNAL)
			_add_cell(_rates, str(produced), ProtoUi.FOG)
			_add_cell(_rates, str(delivered), ProtoUi.FOG)
			_add_cell(_rates, "%d par quai" % roundi(_catalog.demands[item]), ProtoUi.FOG)


func _fill_wages() -> void:
	var workers: int = _factory.count_operators(Building.HUMAN)
	_wages.text = "Salaires : %d par minute pour %d %s" % [roundi(workers * _catalog.wage_per_minute), workers, "ouvriers" if workers > 1 else "ouvrier"]
	_wages.visible = workers > 0


func _fill_machines() -> void:
	_clear(_machines)
	for type: BuildingType in _catalog.types.values():
		var count: int = _stats.count_machines(type.id) if type.kind == BuildingType.Kind.MACHINE else 0
		if count == 0:
			continue
		var cause: Array[StringName] = _stats.find_cause(type.id)
		_add_cell(_machines, "%s ×%d" % [UiTexts.NAMES[type.id], count], ProtoUi.AI_SIGNAL)
		_add_cell(_machines, "%d %%" % roundi(_stats.get_usage(type.id).busy * 100.0), ProtoUi.FOG)
		_add_cell(_machines, _describe(cause), ProtoUi.SODIUM)


func _describe(cause: Array[StringName]) -> String:
	if cause[0] == ProductionStats.NONE:
		return ""
	var text: String = CAUSES[cause[0]]
	return text % UiTexts.NAMES[cause[1]] if cause[1] != &"" else text


func _fill_challenges() -> void:
	_clear(_challenge_box)
	if _challenges == null:
		return
	for challenge: Challenge in _challenges.get_open().slice(0, SHOWN_CHALLENGES):
		ProtoUi.add_label(_challenge_box, "Défi : %s   (%d crédits)" % [challenge.title, challenge.reward], ProtoUi.TEXT_SIZE, ProtoUi.AI_SIGNAL)
		ProtoUi.add_label(_challenge_box, challenge.hint)


func _add_grid(parent: Control) -> GridContainer:
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 24)
	parent.add_child(grid)
	return grid


func _add_cell(grid: GridContainer, text: String, color: Color) -> void:
	ProtoUi.add_label(grid, text, ProtoUi.TEXT_SIZE, color).autowrap_mode = TextServer.AUTOWRAP_OFF


func _clear(parent: Control) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
