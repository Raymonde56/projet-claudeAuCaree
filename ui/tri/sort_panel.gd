class_name SortPanel
extends PanelContainer
## Fenêtre de réglage d'un trieur : la pièce vue de dessus, une case par côté trié.
## On choisit un côté, puis ce qui a le droit d'y passer. La fenêtre ne modifie rien elle-même.
## Le plan est tourné comme la pièce à l'écran : la case de droite est bien la sortie que l'on voit à droite.

## `side` : quart de tour depuis l'avant de la pièce (JunctionMesh). `rule` : ressource, SortSigns.REST ou CLOSED.
signal rule_chosen(side: int, rule: StringName)

const SLOT_SIDE: float = 92.0
const CHOICE_SIDE: float = 62.0
const GAP: int = 8
const TITLE_SIZE: int = 26
const NAME_SIZE: int = 18
## Côté à l'écran, en quarts de tour depuis le haut -> case du plan, ligne par ligne.
const PLACES: Dictionary[int, int] = {
	0: 1, 1: 5, 2: 7, 3: 3,
}
const PLAN_CELLS: int = 9
const PLAN_COLUMNS: int = 3
const CENTER: int = 4
const RULE_NAMES: Dictionary[StringName, String] = {
	SortSigns.REST: "tout le reste",
	SortSigns.CLOSED: "rien, fermé",
}

var _title: Label
var _plan: GridContainer
var _choices: HBoxContainer
var _rule_name: Label
var _slots: Dictionary[int, SortSlot] = {}
var _choice_slots: Dictionary[StringName, SortSlot] = {}
var _rules: Dictionary[int, StringName] = {}
var _selected: int = 0
var _turn: int = 0


## `resources` : ressources que l'on peut trier, dans l'ordre d'affichage.
func setup(resources: Array[StringName]) -> void:
	add_theme_stylebox_override("panel", UiPalette.make_plate(Color.TRANSPARENT, Vector2(22, 18)))
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", GAP * 2)
	add_child(column)
	_title = UiPalette.add_title(column, "", TITLE_SIZE)
	_plan = GridContainer.new()
	_plan.columns = PLAN_COLUMNS
	_plan.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_plan.add_theme_constant_override("h_separation", GAP)
	_plan.add_theme_constant_override("v_separation", GAP)
	column.add_child(_plan)
	_rule_name = UiPalette.add_label(column, "", NAME_SIZE, UiPalette.AI_SIGNAL)
	_rule_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_choices = HBoxContainer.new()
	_choices.alignment = BoxContainer.ALIGNMENT_CENTER
	_choices.add_theme_constant_override("separation", GAP)
	column.add_child(_choices)
	for rule: StringName in resources + [SortSigns.REST, SortSigns.CLOSED]:
		var choice: SortSlot = SortSlot.new(CHOICE_SIDE)
		choice.show_rule(rule)
		choice.tooltip_text = _get_rule_name(rule)
		choice.pressed.connect(_choose.bind(rule))
		_choices.add_child(choice)
		_choice_slots[rule] = choice
	hide()


## `turn` : quarts de tour entre le haut de l'écran et l'avant de la pièce.
## `rules` : côté trié -> règle. Les côtés de `inputs` et `outputs` absents de `rules` laissent tout passer.
func open(title: String, inputs: Array[int], outputs: Array[int], rules: Dictionary[int, StringName],
		turn: int = 0) -> void:
	_title.text = title
	_turn = turn
	_rules = rules.duplicate()
	_slots.clear()
	for old: Node in _plan.get_children():
		_plan.remove_child(old)
		old.queue_free()
	for place: int in PLAN_CELLS:
		_plan.add_child(_make_cell(place, inputs, outputs))
	_select(_rules.keys().min())
	show()
	reset_size()


func close() -> void:
	hide()


func _make_cell(place: int, inputs: Array[int], outputs: Array[int]) -> Control:
	var side: int = posmod(PLACES.find_key(place) - _turn, 4) if PLACES.values().has(place) else -1
	if side == -1 or not (side in inputs or side in outputs):
		var gap: Control = Control.new()
		gap.custom_minimum_size = Vector2.ONE * SLOT_SIDE
		if place == CENTER:
			var flow: SortFlow = SortFlow.new(inputs, outputs, _turn)
			flow.custom_minimum_size = gap.custom_minimum_size
			gap.free()
			return flow
		return gap
	var slot: SortSlot = SortSlot.new(SLOT_SIDE)
	slot.show_arrow(posmod(side + _turn, 4), side in outputs)
	if _rules.has(side):
		slot.show_rule(_rules[side])
		slot.pressed.connect(_select.bind(side))
		_slots[side] = slot
	else:
		slot.disabled = true
	return slot


func _select(side: int) -> void:
	_selected = side
	_update()


func _choose(rule: StringName) -> void:
	if _rules[_selected] == rule:
		return
	_rules[_selected] = rule
	_slots[_selected].show_rule(rule)
	_update()
	rule_chosen.emit(_selected, rule)


func _update() -> void:
	for side: int in _slots:
		_slots[side].set_marked(side == _selected)
	for rule: StringName in _choice_slots:
		_choice_slots[rule].set_marked(rule == _rules[_selected])
	_rule_name.text = _get_rule_name(_rules[_selected])


static func _get_rule_name(rule: StringName) -> String:
	return RULE_NAMES[rule] if RULE_NAMES.has(rule) else UiTexts.NAMES[rule]
