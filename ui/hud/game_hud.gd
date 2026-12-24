class_name GameHud
extends CanvasLayer
## HUD du jeu. Reçoit ce qu'il doit montrer, ne modifie jamais la simulation.

signal tool_chosen(type_id: StringName)

## Histoire, mode libre (sans menace ni méfiance), ou salle d'essai (avec les touches qui appellent les menaces).
enum Mode { STORY, FREE, SANDBOX }

const EDGE: float = 24.0
## Agrandissement de la jauge, et décalage vers la droite pour laisser sa place au bandeau.
const GAUGE_SCALE: float = 1.12
const GAUGE_SHIFT: float = 50.0
## Laisse les aides du curseur passer entre les commandes et le rappel des touches.
const HELP_GAP: int = 80
const FREE_LOCK_HINT: String = "Inutile en mode libre : rien ne me menace."
const SANDBOX_HINT: String = "Relier un extracteur à la fonderie, puis au point de livraison. Chaque machine doit être câblée à mon noyau."

var _strip: ResourceStrip
var _village_plate: PanelContainer
var _village_text: Label
var _alerts: AlertStack
var _gauge: MistrustGauge
var _tools: ToolBar
var _help: HelpPanel
var _menu: RadialMenu
var _catalog: FactoryCatalog


func setup(catalog: FactoryCatalog, build_actions: Dictionary[StringName, StringName], mode: Mode, mistrust: MistrustSystem) -> void:
	_catalog = catalog
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var left: VBoxContainer = VBoxContainer.new()
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.position = Vector2.ONE * EDGE
	left.add_theme_constant_override("separation", 10)
	root.add_child(left)
	_strip = ResourceStrip.new()
	_strip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(_strip)
	_village_plate = UiPalette.make_panel(UiPalette.make_plate())
	_village_plate.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_village_plate.hide()
	left.add_child(_village_plate)
	_village_text = UiPalette.add_label(_village_plate)
	_alerts = AlertStack.new()
	_alerts.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(_alerts)

	_gauge = MistrustGauge.new()
	root.add_child(_gauge)
	_gauge.setup(read_thresholds(), mistrust.value, mistrust.scar)
	_gauge.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE)
	_gauge.scale = Vector2.ONE * GAUGE_SCALE
	_gauge.visible = mode != Mode.FREE
	_gauge.position.x += GAUGE_SHIFT - _gauge.size.x * (GAUGE_SCALE - 1.0) / 2.0

	_tools = ToolBar.new()
	root.add_child(_tools)
	_tools.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_tools.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_tools.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, int(EDGE))

	var corner: VBoxContainer = VBoxContainer.new()
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner.add_theme_constant_override("separation", HELP_GAP)
	root.add_child(corner)
	_help = HelpPanel.new()
	_help.setup(mode)
	_help.hide()
	corner.add_child(_help)
	var reminder: PanelContainer = _add_reminder(corner)
	corner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	corner.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, int(EDGE))
	_tools.keep_clear_of(reminder)

	_menu = RadialMenu.new()
	root.add_child(_menu)
	_menu.setup(catalog, build_actions)
	_menu.tool_chosen.connect(tool_chosen.emit)
	if mode == Mode.FREE:
		_menu.lock_hint = FREE_LOCK_HINT
	if mode == Mode.SANDBOX:
		show_message(SANDBOX_HINT)


## Réglages illisibles : le jeu n'a pas démarré, on dit quoi corriger.
func show_errors(errors: Array[String]) -> void:
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	UiPalette.add_label(center, "Le jeu ne peut pas démarrer, un fichier de réglages est abîmé :\n\n" + "\n".join(errors))


func show_status(factory: FactorySystem, mistrust: MistrustSystem, speed: float) -> void:
	_strip.show_status(factory, speed)
	_gauge.show_mistrust(mistrust.value, mistrust.scar)
	_menu.show_state(factory.credits, factory.locked)


func show_energy(network: NetworkSystem) -> void:
	_strip.show_energy(network)
	var ratio: float = network.get_energy_ratio()
	_alerts.show_lasting(&"energy", "Surcharge : tout le réseau tourne à %d %%. Un générateur l'aiderait." % roundi(ratio * 100.0) if ratio < 1.0 else "")
	_alerts.show_lasting(&"cut", _describe_cuts(network))


## Rien ne s'affiche tant que la carte n'a pas de village.
func show_village(village: VillageSystem) -> void:
	var total: int = village.get_houses().size()
	_village_plate.visible = total > 0
	_village_text.text = "Maisons éclairées : %d / %d" % [village.count_served(), total]


## Alerte de WreckAdvice : reste affichée tant qu'aucune épave n'est réparable.
func show_wrecks(text: String) -> void:
	_alerts.show_lasting(&"wrecks", text)


func show_blackout(blackout: BlackoutSystem) -> void:
	_alerts.show_lasting(&"blackout", _describe_blackout(blackout))


## Rien ne s'affiche tant que la carte n'a pas de syndicat.
func show_union(union: UnionSystem) -> void:
	var text: String = ""
	if union.is_below_quota():
		text = "Accord bientôt rompu : il faut %d ouvriers dans %d s" % [union.quota, ceili(union.grace_left)]
	elif union.phase == UnionSystem.NOTICE:
		text = "Préavis de grève : %d s. Signer l'accord à la maison du syndicat, ou rendre des postes aux ouvriers." % ceili(union.time_left)
	elif union.phase == UnionSystem.STRIKE:
		text = "Grève : les ouvriers reprennent dans %d s" % ceili(union.time_left)
	_alerts.show_lasting(&"union", text)


## Contrôle annoncé par les ingénieurs du barrage : ce qu'ils mesurent, et où en est l'usine.
func show_inspection(inspection: InspectionSystem) -> void:
	var text: String = ""
	if inspection.phase == InspectionSystem.NOTICE:
		var state: String = "en règle" if inspection.is_met() else "pas en règle"
		if inspection.is_forged:
			state = "rapport falsifié"
		elif not inspection.is_active():
			state = "suspendu, la centrale est coupée de mon noyau"
		text = "Contrôle dans %d s. %s   %s, %s" % [ceili(inspection.time_left), inspection.get_text(inspection.criterion, "request"),
				inspection.get_text(inspection.criterion, "unit") % roundi(inspection.get_measure()), state]
	_alerts.show_lasting(&"inspection", text)


## Commande des habitants : demande proposée, ou livraison en cours avec son temps restant.
func show_orders(orders: OrderSystem) -> void:
	var text: String = ""
	if orders.phase != OrderSystem.PAUSE:
		var goods: String = "%d × %s" % [orders.amount, UiTexts.NAMES[orders.item]]
		if orders.phase == OrderSystem.OFFERED:
			text = "Commande proposée : %s en %d s, prime de %d crédits%s. %s : accepter   %s : une autre   (%d s)" % [
					goods, roundi(orders.get_duration()), orders.get_reward(), " (variété)" if orders.is_varied() else "",
					UiTexts.get_key(&"accept_order"), UiTexts.get_key(&"other_order"), ceili(orders.time_left)]
		else:
			text = "Commande au marché : %d / %s, encore %d s" % [orders.get_progress(), goods, ceili(orders.time_left)]
	_alerts.show_lasting(&"orders", text)


## Rien ne s'affiche tant que la carte n'a pas de caserne.
func show_militia(militia: MilitiaSystem) -> void:
	if not militia.is_present():
		return
	var state: String = "Relève de la milice dans %d s : " % ceili(militia.get_shift_left())
	var threshold: int = roundi(militia.get_threshold())
	state += "sans assaut (méfiance sous %d %%)" % threshold if militia.is_calm() else "assaut (méfiance au-dessus de %d %%)" % threshold
	if militia.phase != MilitiaSystem.WATCH or militia.is_mobilized:
		state = "Relève de la milice suspendue"
	_village_text.text += "\n" + state
	var alert: String = ""
	if militia.phase == MilitiaSystem.WARNING:
		alert = "La milice descend dans %d s. Repasser sous %d %% de méfiance pour la retenir." % [ceili(militia.warning_left), threshold]
	elif militia.phase == MilitiaSystem.ASSAULT and not militia.is_mobilized:
		alert = "Assaut de la milice : %d dans la zone" % militia.squad.size()
	_alerts.show_lasting(&"militia", alert)


## Barrage sur une route : temps avant son départ. Pendant une vague, il dure autant qu'elle.
func show_roadblock(roadblocks: RoadblockSystem) -> void:
	var text: String = ""
	if roadblocks.phase == RoadblockSystem.BLOCKED:
		text = "Barrage sur la route : il part dans %d s. Clic dessus : payer %d crédits" % [ceili(roadblocks.time_left), roadblocks.get_price()]
	elif roadblocks.phase == RoadblockSystem.WAVE:
		text = "Route fermée pendant la vague : mes camions attendent"
	_alerts.show_lasting(&"roadblock", text)


## Offensive du dernier chapitre : temps avant la vague, puis nombre d'assaillants restants.
func show_offensive(offensive: OffensiveSystem, militia: MilitiaSystem) -> void:
	var text: String = ""
	if offensive.phase == OffensiveSystem.WARNING:
		text = "Prochaine vague dans %d s : environ %d assaillants, de tous les côtés" % [ceili(offensive.warning_left), offensive.get_wave_size()]
	elif offensive.phase == OffensiveSystem.WAVE:
		var aiming: int = militia.squad.filter(func(man: Militiaman) -> bool: return man.aims_core and man.state != Militiaman.RETREATING).size()
		text = "Vague en cours : %d dans la zone, dont %d vers mon noyau" % [militia.squad.size(), aiming]
	_alerts.show_lasting(&"offensive", text)


func show_infiltration(infiltration: InfiltrationSystem) -> void:
	var technician: Technician = infiltration.technician
	var text: String = ""
	if infiltration.is_core_down():
		text = "Mon noyau est arrêté, redémarrage dans %d s" % ceili(infiltration.core_down_left)
	elif technician != null and technician.state == Technician.DISABLING:
		text = "Désactivation de mon noyau : %d %%" % roundi(infiltration.get_work_progress() * 100.0)
	_alerts.show_lasting(&"infiltration", text)


func show_tool(selected: StringName) -> void:
	var type: BuildingType = _catalog.types.get(selected)
	_tools.show_tool(selected, type.cost if type != null else 0)
	_menu.close()
	_menu.current_tool = selected


func show_hint(text: String) -> void:
	_tools.show_hint(text)


## `is_threat` : un humain s'en prend à l'usine, ou va le faire.
func show_message(text: String, is_threat: bool = false) -> void:
	_alerts.show_message(text, is_threat)


func toggle_help() -> void:
	_help.visible = not _help.visible


func close_help() -> void:
	_help.hide()


func open_build_menu() -> void:
	_menu.open(_menu.get_global_mouse_position())


func close_build_menu() -> void:
	_menu.close()


func is_build_menu_open() -> bool:
	return _menu.is_open()


func _describe_blackout(blackout: BlackoutSystem) -> String:
	if blackout.district == null:
		return ""
	var seconds: int = ceili(blackout.time_left)
	var place: String = blackout.district.display_name
	if blackout.phase == BlackoutSystem.Phase.WARNING:
		var advice: String = "Le générateur tiendra." if blackout.has_backup(blackout.district) else "Un générateur dans ce quartier l'éviterait."
		return "%s : coupure de courant dans %d s. %s" % [place, seconds, advice]
	if blackout.is_dark:
		return "%s : plus de courant, retour dans %d s" % [place, seconds]
	return "%s : coupure en cours, le générateur tient (%d s)" % [place, seconds]


func _add_reminder(parent: Node) -> PanelContainer:
	var panel: PanelContainer = UiPalette.make_panel(UiPalette.make_plate())
	panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	parent.add_child(panel)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	panel.add_child(row)
	KeyHint.add_to(row, &"build_menu", "construire")
	KeyHint.add_to(row, &"toggle_network_view", "réseau")
	KeyHint.add_to(row, &"toggle_production", "production")
	KeyHint.add_to(row, &"toggle_help", "commandes")
	return panel


# Les seuils viennent du fichier d'équilibrage : la jauge suit s'ils changent.
static func read_thresholds() -> Array[float]:
	var found: Array[String] = []
	var values: Dictionary = JsonFile.load_dictionary(MistrustSystem.DEFAULT_PATH, MistrustSystem.SCHEMA, found)
	var thresholds: Array[float] = []
	thresholds.assign(values.get("thresholds", []))
	return thresholds


# Un câble coupé dont rien ne dépend n'est pas signalé en continu.
func _describe_cuts(network: NetworkSystem) -> String:
	var severed: int = network.severed_machines
	if severed == 0:
		return ""
	var percent: int = roundi(network.get_cut_speed() * 100.0)
	var speed: String = "à l'arrêt" if percent == 0 else "à %d %% de vitesse" % percent
	var machines: String = "1 machine coupée de mon noyau" if severed == 1 else "%d machines coupées de mon noyau" % severed
	return "%s, %s. Câbles à réparer." % [machines, speed]
