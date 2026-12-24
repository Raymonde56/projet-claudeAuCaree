class_name ProtoTransportView
extends CanvasLayer
## Relie la fenêtre des lignes (LinePanel) et les clics sur les quais à la simulation. Cartes à routes seulement.

signal message_sent(text: String)
signal place_asked(center: Vector3)
signal site_asked(site: int)

const EDGE: int = 24
## Dans l'histoire, l'objectif occupe déjà la droite : la fenêtre passe en bas à gauche, au-dessus des touches.
const STORY_BOTTOM: int = 90
const FACTORY_SITE: int = 0

## Premier quai choisi pour une nouvelle ligne.
## Faux pendant une cinématique.
var is_shown: bool = true
var selected: Building

var _factory: FactorySystem
var _network: NetworkSystem
var _transport: TransportSystem
var _roadblocks: RoadblockSystem
var _panel: LinePanel = LinePanel.new()
## Ligne montrée : la dernière ouverte ou choisie.
var _line: TransportLine


func setup(factory: FactorySystem, network: NetworkSystem, transport: TransportSystem, roadblocks: RoadblockSystem, has_story: bool = false) -> void:
	_factory = factory
	_network = network
	_transport = transport
	_roadblocks = roadblocks
	var root: MarginContainer = MarginContainer.new()
	for side: String in ["left", "top", "right", "bottom"]:
		root.add_theme_constant_override("margin_" + side, STORY_BOTTOM if has_story and side == "bottom" else EDGE)
	root.theme = preload("res://ui/theme/theme.tres")
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	_panel.setup(factory.zone.site_names, transport.self_driving_cost)
	root.add_child(_panel)
	_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if has_story else Control.SIZE_SHRINK_END
	_panel.size_flags_vertical = Control.SIZE_SHRINK_END if has_story else Control.SIZE_SHRINK_BEGIN
	_panel.buy_pressed.connect(func() -> void: _transport.add_truck(_line))
	_panel.replace_pressed.connect(func() -> void: _transport.replace_driver(_line))
	_panel.rehire_pressed.connect(func() -> void: _transport.rehire_driver(_line))
	_panel.repair_pressed.connect(_repair_truck)
	_panel.close_pressed.connect(func() -> void: _transport.remove_line(_line))
	_panel.place_pressed.connect(func(index: int) -> void:
		place_asked.emit(get_site_center(index))
		site_asked.emit(index))
	Events.building_removed.connect(_on_building_removed)
	refresh()


func get_site_center(index: int) -> Vector3:
	var center: Vector2 = Rect2(_factory.zone.sites[index]).get_center()
	return Vector3(center.x - 0.5, 0.0, center.y - 0.5)


func refresh() -> void:
	# Rien à en dire tant que l'histoire n'a pas donné les quais.
	visible = is_shown and not _factory.locked.has(TransportSystem.DOCK)
	if not _line in _transport.lines:
		_line = null if _transport.lines.is_empty() else _transport.lines.back()
	var advice: String = _get_advice()
	_panel.show_advice(advice)
	if _line == null:
		_panel.hide_line()
		return
	_panel.show_line("%s  >  %s" % [_get_place(_line.from), _get_place(_line.to)], _get_problem(_line) if advice == "" else "", _line.is_rail)
	_panel.show_stocks(_get_stock(_line.from), _get_stock(_line.to))
	var spec: VehicleSpec = _line.spec
	var rate: int = floori(_transport.get_line_capacity(_line))
	var refund: int = _transport.get_refund(_line)
	if _line.is_rail:
		_panel.show_train("%d / %d" % [_line.trucks[0].count_cargo(), spec.capacity], rate, refund)
	else:
		_panel.show_trucks(_line.trucks.size(), spec.max_per_line, spec.cost, rate, _factory.credits >= spec.cost, refund)
	_panel.show_breakdowns(_line.count_broken(), _transport.get_repair_cost(), _factory.credits >= _transport.get_repair_cost())
	var self_driven: int = _line.count_self_driven()
	_panel.show_drivers(_line.trucks.size() - self_driven, self_driven, _factory.credits >= _transport.self_driving_cost)


## Clic sur un quai. Deux quais libres ouvrent une ligne : elle va du premier au second, sauf depuis la carrière, qui livre toujours.
## Un quai déjà servi montre sa ligne. Renvoie true si le clic a servi à cela.
func click(building: Building) -> bool:
	if building == null or not building.is_dock():
		selected = null
		return false
	if selected == null:
		var line: TransportLine = _transport.get_line_of(building)
		if line == null:
			selected = building
		else:
			_line = line
			_panel.set_open(true)
		return true
	if selected != building:
		_open_line(selected, building)
	selected = null
	return true


## Renvoie true s'il y avait un choix à abandonner.
func cancel() -> bool:
	var was_choosing: bool = selected != null
	selected = null
	return was_choosing


func describe(dock: Building) -> String:
	var text: String = "%s, %s   %s items" % [UiTexts.NAMES[dock.type.id], _get_place(dock).to_lower(), _get_stock(dock)]
	if not _network.is_online(dock):
		text += "   sans lien avec mon noyau : %s" % ("aucun train n'est servi" if _is_station(dock) else "aucun camion n'est servi")
	if selected == dock:
		return "%s\n%s : ouvrir la ligne   Clic ici : annuler" % [text, "Gare choisie. Clic sur l'autre gare" if _is_station(dock) else "Quai choisi. Clic sur l'autre quai"]
	if selected != null:
		var state: StringName = _transport.check_line(selected, dock)
		if state != TransportSystem.VALID:
			return "%s\n%s" % [text, UiTexts.REASONS[state]]
		if _is_station(dock):
			return "%s\nClic : ouvrir la ligne et son train, %d crédits%s" % [text, _transport.get_opening_cost(dock),
					"" if _transport.is_rail_restored else ", remise en état de la voie comprise (%d)" % _transport.rail_repair_cost]
		return "%s\nClic : ouvrir la ligne, %d cases de route (premier camion : %d crédits)" % [
				text, _transport.find_road(selected, dock).size(), _transport.truck_cost]
	var line: TransportLine = _transport.get_line_of(dock)
	if line == null:
		return "%s\nClic : choisir %s" % [text, "cette gare pour une ligne de train" if _is_station(dock) else "ce quai pour une ligne de camions"]
	if line.is_rail:
		return "%s\n%s" % [text, "Le train charge ici" if line.from == dock else "Le train décharge ici, la marchandise sort par l'arrière"]
	return "%s\n%s" % [text, "Les camions chargent ici" if line.from == dock else "Les camions déchargent ici, la marchandise sort par l'arrière"]


func _open_line(first: Building, second: Building) -> void:
	var is_reversed: bool = _is_in_quarry(second) and not _is_in_quarry(first)
	var from: Building = second if is_reversed else first
	var to: Building = first if is_reversed else second
	var state: StringName = _transport.check_line(from, to)
	if state != TransportSystem.VALID:
		message_sent.emit(UiTexts.REASONS[state])
		return
	_line = _transport.add_line(from, to)
	_panel.set_open(true)
	message_sent.emit(("Ligne ouverte : %s vers %s. Le train est en gare." if _line.is_rail else "Ligne ouverte : %s vers %s. Le premier camion est en route.") % [_get_place(from), _get_place(to)])


func _on_building_removed(id: int, _cause: StringName) -> void:
	if selected != null and selected.id == id:
		selected = null


func _repair_truck() -> void:
	for truck: Truck in _line.trucks:
		if _transport.repair_truck(truck):
			return


func _get_problem(line: TransportLine) -> String:
	if line.count_broken() > 0:
		return "Camion en panne : ceux qui le suivent attendent derrière lui."
	if _transport.is_line_blocked(line):
		if _roadblocks.phase == RoadblockSystem.WAVE:
			return "Route barrée jusqu'à la fin de la vague."
		return "Route barrée, côté « %s » : encore %d s." % [_factory.zone.get_nearest_site_name(_transport.blocked_cell), ceili(_roadblocks.time_left)]
	if line.is_rail and _factory.is_on_strike and line.count_self_driven() == 0:
		return "Grève des conducteurs : le train reste en gare."
	if _factory.is_on_strike and line.count_self_driven() < line.trucks.size():
		if line.count_self_driven() > 0:
			return "Grève des conducteurs : leurs camions à quai bloquent aussi les miens."
		return "Grève des conducteurs : les camions restent à quai."
	for dock: Building in [line.from, line.to]:
		if not _network.is_online(dock):
			return ("Gare sans lien avec mon noyau, %s : le train y attend." if line.is_rail else "Quai non relié au noyau, %s : les camions y attendent.") % _get_place(dock).to_lower()
	if line.to.get_stored() >= line.to.type.capacity:
		return "%s : rien ne l'évacue assez vite." % ("La gare d'arrivée est pleine" if line.is_rail else "Le quai d'arrivée est plein")
	if _transport.is_waiting_for_track(line):
		return "La voie est unique : ce train attend qu'un autre la libère."
	return ""


# Une étape à la fois, dans l'ordre où elle sert. Vide dès qu'un camion a de quoi livrer.
func _get_advice() -> String:
	if _line != null and _line.is_rail:
		return _get_rail_advice()
	var source: Building = _line.from if _line != null else _find_dock(false)
	var target: Building = _line.to if _line != null else _find_dock(true)
	if source == null and target == null and _count_vein_left() > 0:
		return "La vieille veine de l'usine tient encore %d métaux : de quoi payer une ligne vers la carrière, deux quais et un camion." % _count_vein_left()
	if source == null:
		return "Poser un quai à la carrière, au bord de la route.   %s : construire" % UiTexts.get_key(&"build_menu")
	if source.feeders.is_empty():
		return "Extraire du métal à la carrière et l'amener au quai par un tapis."
	if target == null:
		return "Poser un quai à l'usine, au bord de la route."
	if target.exits.is_empty():
		return "À l'usine, mener un tapis de l'arrière du quai au point de livraison, par une fonderie si possible."
	if not _network.is_online(target) or not _network.is_online(source):
		return "Relier les deux quais au noyau : des relais se posent aussi sur la terre, le long de la route."
	if _line == null:
		if selected == null:
			return "Cliquer sur un quai, puis sur l'autre : la ligne s'ouvre avec son premier camion."
		return "Cliquer sur l'autre quai, %s." % ("à la carrière" if _is_in_factory(selected) else "à l'usine")
	return ""


func _get_rail_advice() -> String:
	if _line.from.feeders.is_empty():
		return "Amener la marchandise à l'arrière de la gare de départ par un tapis."
	return "Mener un tapis de l'arrière de la gare d'arrivée jusqu'à ce qui en a besoin." if _line.to.exits.is_empty() else ""


static func _is_station(dock: Building) -> bool:
	return dock.type.id == TransportSystem.STATION


func _count_vein_left() -> int:
	var total: int = 0
	for cell: Vector2i in _factory.zone.veins:
		total += _factory.get_vein_left(cell)
	return total


func _find_dock(in_factory: bool) -> Building:
	for building: Building in _factory.buildings.values():
		if building.type.id == TransportSystem.DOCK and _is_in_factory(building) == in_factory:
			return building
	return null


func _is_in_factory(dock: Building) -> bool:
	return _factory.zone.sites[FACTORY_SITE].has_point(dock.cell)


func _is_in_quarry(dock: Building) -> bool:
	var index: int = _factory.zone.site_kinds.find(Zone.QUARRY_KIND)
	return index >= 0 and _factory.zone.sites[index].has_point(dock.cell)


func _get_place(dock: Building) -> String:
	for index: int in _factory.zone.sites.size():
		if _factory.zone.sites[index].has_point(dock.cell):
			return _factory.zone.site_names[index]
	return ""


func _get_stock(dock: Building) -> String:
	return "%d / %d" % [dock.get_stored(), dock.type.capacity]
