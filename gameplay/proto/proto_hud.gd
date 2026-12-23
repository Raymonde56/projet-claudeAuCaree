extends CanvasLayer
## Interface provisoire du prototype. L'interface définitive est au rôle B.

signal tool_chosen(type_id: StringName)

## Au-delà, les boutons de construction passent à la ligne.
const TOOLBAR_WIDTH: float = 1260.0
const PANEL_COLOR: Color = Color(0.13, 0.14, 0.15, 0.88)
const TEXT_COLOR: Color = Color(0.9, 0.9, 0.87)
const WARM_COLOR: Color = Color(0.86, 0.6, 0.28)
const DANGER_COLOR: Color = Color(0.78, 0.3, 0.2)
const FONT_SIZE: int = 20
const SANDBOX_HINT: String = "Relie un extracteur à la fonderie, puis au point de livraison. Chaque machine doit être câblée au noyau."
const MESSAGE_SECONDS: float = 6.0
const NAMES: Dictionary[StringName, String] = {
	&"extractor": "Extracteur",
	&"smelter": "Fonderie",
	&"conveyor": "Convoyeur",
	&"delivery": "Point de livraison",
	&"relay": "Relais",
	&"generator": "Générateur",
	&"core": "Noyau de l'IA",
	&"cable": "Câble",
	&"floodlight": "Projecteur",
	&"counter": "Compteur",
	&"timer": "Minuterie",
	&"gate": "Porte",
	&"drill": "Foreuse",
	&"assembler": "Assembleur",
	&"house": "Maison",
	&"market": "Marché du village",
	&"metal": "métal",
	&"silicon": "silicium",
	&"circuit": "circuits",
	&"plate": "plaques",
}
const REASONS: Dictionary[StringName, String] = {
	&"valid": "",
	&"out_of_zone": "Hors de la zone",
	&"occupied": "Emplacement occupé",
	&"no_deposit": "À placer sur le bon gisement (pierres brunes : extracteur, pierres pâles : foreuse)",
	&"too_expensive": "Pas assez de crédits",
	&"unlinked": "Hors de portée du réseau : il faut un relais plus près",
	&"not_a_node": "Ce bâtiment ne se branche pas au réseau",
	&"no_relay": "Un câble part toujours du noyau ou d'un relais",
	&"too_far": "Trop loin pour un seul câble",
	&"full": "Plus de branchement libre",
	&"already_linked": "Déjà reliés",
	&"locked": "Pas encore débloqué",
}

var _default_hint: String
var _status: Label
var _mistrust_label: Label
var _mistrust_bar: ProgressBar
var _bar_fill: StyleBoxFlat = StyleBoxFlat.new()
var _hint: Label
var _message: Label
var _energy_label: Label
var _village_label: Label
var _blackout_label: Label
var _infiltration_label: Label
var _message_left: float = 0.0
var _buttons: Dictionary[StringName, Button] = {}


## `is_sandbox` : salle d'essai, avec les touches qui appellent les menaces.
func setup(catalog: FactoryCatalog, build_actions: Dictionary[StringName, StringName], is_sandbox: bool) -> void:
	_default_hint = SANDBOX_HINT if is_sandbox else ""
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var top: VBoxContainer = _add_panel(root, Control.PRESET_TOP_LEFT)
	_status = _add_label(top)
	_energy_label = _add_label(top)
	_village_label = _add_label(top)
	_blackout_label = _add_label(top)
	_blackout_label.add_theme_color_override("font_color", WARM_COLOR)
	_infiltration_label = _add_label(top)
	_infiltration_label.add_theme_color_override("font_color", WARM_COLOR)
	_mistrust_label = _add_label(top)
	_mistrust_bar = ProgressBar.new()
	_mistrust_bar.custom_minimum_size = Vector2(380, 12)
	_mistrust_bar.show_percentage = false
	_mistrust_bar.add_theme_stylebox_override("fill", _bar_fill)
	top.add_child(_mistrust_bar)
	_message = _add_label(top)
	_message.add_theme_color_override("font_color", WARM_COLOR)
	_message.hide()

	var bottom: VBoxContainer = _add_panel(root, Control.PRESET_BOTTOM_LEFT)
	var row: HFlowContainer = HFlowContainer.new()
	row.custom_minimum_size.x = TOOLBAR_WIDTH
	row.add_theme_constant_override("h_separation", 10)
	row.add_theme_constant_override("v_separation", 6)
	bottom.add_child(row)
	for type_id: StringName in build_actions:
		var button: Button = Button.new()
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", FONT_SIZE)
		button.text = "%s  %s" % [get_key(build_actions[type_id]), NAMES[type_id]]
		if catalog.types.has(type_id):
			button.text += " (%d)" % catalog.types[type_id].cost
		button.pressed.connect(func() -> void: tool_chosen.emit(type_id))
		row.add_child(button)
		_buttons[type_id] = button
	_hint = _add_label(bottom)
	var help: Label = _add_label(bottom)
	help.modulate.a = 0.75
	help.text = "Clic gauche : construire   Clic droit : démonter   %s : tourner   %s : ouvrier / robot   %s : pause   %s : vitesse\n%s%s%s%s : déplacer la vue   %s %s : la tourner   Molette : zoom   %s : approcher un bâtiment   %s : vue réseau   %s : régler un bloc\nBouton du milieu : orbiter   Maj + bouton du milieu : glisser la vue   %s : menu" % [
			get_key(&"build_rotate"), get_key(&"toggle_operator"), get_key(&"toggle_pause"), get_key(&"cycle_speed"),
			get_key(&"camera_forward"), get_key(&"camera_left"), get_key(&"camera_back"), get_key(&"camera_right"),
			get_key(&"camera_rotate_left"), get_key(&"camera_rotate_right"), get_key(&"camera_focus"),
			get_key(&"toggle_network_view"), get_key(&"adjust_building"), get_key(&"cancel_tool")]
	if is_sandbox:
		help.text += "\nPour essayer : %s : couper un câble   %s : détruire une machine   %s : coupure de quartier   %s : appeler un technicien" % [
				get_key(&"debug_saboteur"), get_key(&"debug_destroyer"), get_key(&"debug_blackout"), get_key(&"debug_technician")]
	else:
		help.text += "   %s : mémoire de l'IA" % get_key(&"open_memory")


func _process(delta: float) -> void:
	_message_left -= delta
	if _message_left <= 0.0:
		_message.hide()


## Réglages illisibles : le jeu n'a pas démarré, on dit quoi corriger.
func show_errors(errors: Array[String]) -> void:
	set_process(false)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var label: Label = _add_label(center)
	label.text = "Le jeu ne peut pas démarrer, un fichier de réglages est abîmé :\n\n" + "\n".join(errors)


func show_status(factory: FactorySystem, mistrust: MistrustSystem, speed: float) -> void:
	_status.text = "Crédits : %d     Plaques livrées : %d     Ouvriers : %d   Robots : %d     %s" % [
			factory.credits, factory.delivered.get(&"plate", 0),
			factory.count_operators(Building.HUMAN), factory.count_operators(Building.ROBOT),
			"PAUSE" if speed == 0.0 else "Vitesse x%d" % roundi(speed)]
	_mistrust_label.text = "Méfiance : %d %%   (dont %d %% définitifs)" % [roundi(mistrust.value), roundi(mistrust.scar)]
	_mistrust_bar.value = mistrust.value
	_bar_fill.bg_color = WARM_COLOR.lerp(DANGER_COLOR, clampf(mistrust.value / 85.0, 0.0, 1.0))


## Rien ne s'affiche tant qu'il n'y a pas de village.
func show_village(village: VillageSystem) -> void:
	var total: int = village.get_houses().size()
	_village_label.visible = total > 0
	_village_label.text = "Maisons éclairées : %d / %d" % [village.count_served(), total]


func show_energy(network: NetworkSystem) -> void:
	_energy_label.text = "Énergie : %d / %d" % [network.energy_used, network.energy_produced]
	var overloaded: bool = network.get_energy_ratio() < 1.0
	if overloaded:
		_energy_label.text += "   Surcharge : le réseau tourne à %d %%" % roundi(network.get_energy_ratio() * 100.0)
	_energy_label.add_theme_color_override("font_color", WARM_COLOR if overloaded else TEXT_COLOR)


func show_blackout(blackout: BlackoutSystem) -> void:
	_blackout_label.visible = blackout.district != null
	if blackout.district == null:
		return
	var seconds: int = ceili(blackout.time_left)
	var place: String = blackout.district.display_name
	if blackout.phase == BlackoutSystem.Phase.WARNING:
		_blackout_label.text = "%s : coupure de courant dans %d s." % [place, seconds]
		_blackout_label.text += " Le générateur tiendra." if blackout.has_backup(blackout.district) else " Un générateur dans ce quartier l'éviterait."
	elif blackout.is_dark:
		_blackout_label.text = "%s : plus de courant, retour dans %d s" % [place, seconds]
	else:
		_blackout_label.text = "%s : coupure en cours, le générateur tient (%d s)" % [place, seconds]


func show_infiltration(infiltration: InfiltrationSystem) -> void:
	var technician: Technician = infiltration.technician
	var working: bool = technician != null and technician.state == Technician.DISABLING
	_infiltration_label.visible = working or infiltration.is_core_down()
	if infiltration.is_core_down():
		_infiltration_label.text = "Noyau arrêté, redémarrage dans %d s" % ceili(infiltration.core_down_left)
	elif working:
		_infiltration_label.text = "Désactivation du noyau : %d %%" % roundi(infiltration.get_work_progress() * 100.0)


func show_tool(selected: StringName) -> void:
	for type_id: StringName in _buttons:
		_buttons[type_id].set_pressed_no_signal(type_id == selected)


## Cache les bâtiments que l'histoire n'a pas encore débloqués.
func show_locked(locked: Dictionary[StringName, bool]) -> void:
	for type_id: StringName in _buttons:
		_buttons[type_id].visible = not locked.has(type_id)


func show_hint(text: String) -> void:
	_hint.text = text if text != "" else _default_hint


func show_message(text: String) -> void:
	_message.text = text
	_message.show()
	_message_left = MESSAGE_SECONDS


## Nom de la touche sur le clavier de la personne (QWERTZ, AZERTY…).
func get_key(action: StringName) -> String:
	for event: InputEvent in InputMap.action_get_events(action):
		var key: InputEventKey = event as InputEventKey
		if key == null:
			continue
		var label: Key = key.physical_keycode
		if DisplayServer.get_name() != "headless":
			label = DisplayServer.keyboard_get_label_from_physical(key.physical_keycode)
		return "Espace" if label == KEY_SPACE else OS.get_keycode_string(label)
	return "?"


func _add_panel(root: Control, preset: Control.LayoutPreset) -> VBoxContainer:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.set_content_margin_all(16)
	style.set_corner_radius_all(3)
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", style)
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, 24)
	if preset == Control.PRESET_BOTTOM_LEFT:
		panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	return box


func _add_label(parent: Control) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.add_theme_color_override("font_color", TEXT_COLOR)
	parent.add_child(label)
	return label
