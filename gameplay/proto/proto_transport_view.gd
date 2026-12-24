class_name ProtoTransportView
extends CanvasLayer
## Relie la fenêtre de la ligne (LinePanel) et les clics sur les quais à la simulation. Carte d'essai des camions seulement.

signal message_sent(text: String)
signal place_asked(center: Vector3)

const EDGE: float = 24.0
const FACTORY_SLAB: int = 0
const STATE_NAMES: Dictionary[StringName, String] = {
	Truck.PARKED: "À l'arrêt, sans quai à servir",
	Truck.RETURNING: "Roule à vide vers le chargement",
	Truck.LOADING: "Charge",
	Truck.HAULING: "Roule chargé vers l'arrivée",
	Truck.UNLOADING: "Décharge",
	Truck.LEAVING: "Quitte la carte",
}
const REASONS: Dictionary[StringName, String] = {
	TransportSystem.NOT_A_DOCK: "Une ligne relie deux quais.",
	TransportSystem.SAME_SLAB: "Ces deux quais sont sur le même site : ici, un tapis suffit.",
}
## Attente au-delà de laquelle le camion dit ce qui lui manque, en secondes.
const NOTABLE_WAIT: float = 1.5
const BEST_CARGO: StringName = &"plate"

## Quai de chargement choisi, en attendant celui d'arrivée.
var selected: Building

var _factory: FactorySystem
var _transport: TransportSystem
var _panel: LinePanel = LinePanel.new()


func setup(factory: FactorySystem, transport: TransportSystem) -> void:
	_factory = factory
	_transport = transport
	var root: MarginContainer = MarginContainer.new()
	for side: String in ["left", "top", "right", "bottom"]:
		root.add_theme_constant_override("margin_" + side, int(EDGE))
	root.theme = preload("res://ui/theme/theme.tres")
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var names: Array[String] = []
	for slab: RoadMap.Slab in transport.roads.slabs:
		names.append(slab.title)
	_panel.setup(names, transport.settings.truck_cost)
	root.add_child(_panel)
	_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_panel.buy_pressed.connect(_buy)
	_panel.sell_pressed.connect(transport.sell_truck)
	_panel.close_pressed.connect(transport.close_line)
	_panel.place_pressed.connect(func(index: int) -> void: place_asked.emit(get_slab_center(index)))
	Events.building_removed.connect(func(id: int, _cause: StringName) -> void:
		if selected != null and selected.id == id:
			selected = null)


func get_slab_center(index: int) -> Vector3:
	var area: Rect2 = Rect2(_transport.roads.slabs[index].area)
	return Vector3(area.get_center().x - 0.5, 0.0, area.get_center().y - 0.5)


func refresh() -> void:
	_panel.show_advice(_get_advice())
	if not _transport.has_line():
		_panel.hide_line()
	else:
		_panel.show_line("%s  >  %s" % [_get_place(_transport.source), _get_place(_transport.target)],
				_transport.source.count_stock(), _transport.target.count_stock(), _factory.catalog.dock_capacity)
		var truck: Truck = _transport.truck
		if truck == null:
			_panel.show_no_truck(_factory.credits >= _transport.settings.truck_cost)
		else:
			_panel.show_truck(_describe_state(truck), truck.cargo.size(), _transport.settings.capacity, _list_cargo(truck),
					_transport.items_per_minute, not _transport.is_leaving())


## Deux clics ouvrent la ligne, dans n'importe quel ordre : le camion livre toujours l'usine. Renvoie true si le clic a servi à cela.
func click(building: Building) -> bool:
	if building == null or not building.is_dock():
		selected = null
		return false
	if selected == null or selected == building:
		selected = null if selected == building else building
		return true
	var starts_in_factory: bool = _is_in_factory(selected) and not _is_in_factory(building)
	var state: StringName = _transport.open_line(building, selected) if starts_in_factory else _transport.open_line(selected, building)
	if state == TransportSystem.VALID:
		message_sent.emit("Ligne ouverte : %s vers %s." % [_get_place(_transport.source), _get_place(_transport.target)])
	else:
		message_sent.emit(REASONS[state])
	selected = null
	return true


## Renvoie true s'il y avait un choix à abandonner.
func cancel() -> bool:
	var was_choosing: bool = selected != null
	selected = null
	return was_choosing


## `can_click` : aucun outil en main.
func describe(dock: Building, can_click: bool) -> String:
	var text: String = "%s, %s   %d / %d items" % [UiTexts.NAMES[dock.type.id], _get_place(dock).to_lower(), dock.count_stock(), _factory.catalog.dock_capacity]
	if dock == _transport.source:
		text += "   le camion charge ici"
	elif dock == _transport.target:
		text += "   le camion décharge ici, vers l'avant"
	if not can_click:
		return text
	if selected == null:
		return text + "   Clic : choisir ce quai pour la ligne"
	if selected == dock:
		return text + "   Clique sur l'autre quai   Clic ici : annuler"
	return text + "   Clic : ouvrir la ligne"


func _buy() -> void:
	if not _transport.buy_truck():
		message_sent.emit("Il faut une ligne et %d crédits." % _transport.settings.truck_cost)


func _describe_state(truck: Truck) -> String:
	if _transport.is_leaving() and truck.state != Truck.LEAVING:
		return "Finit son trajet, puis repart"
	if truck.state == Truck.LOADING and truck.idle_seconds > NOTABLE_WAIT and truck.cargo.size() < _transport.settings.capacity:
		return "Attend : le quai de chargement est vide"
	if truck.state == Truck.UNLOADING and truck.idle_seconds > NOTABLE_WAIT and not truck.cargo.is_empty():
		return "Attend : le quai d'arrivée est plein"
	return STATE_NAMES[truck.state]


func _list_cargo(truck: Truck) -> String:
	var names: Array[String] = []
	for item: StringName in truck.cargo:
		if not UiTexts.NAMES[item] in names:
			names.append(UiTexts.NAMES[item])
	return ", ".join(names)


# Une étape à la fois, dans l'ordre où elle sert.
func _get_advice() -> String:
	var source: Building = _transport.source if _transport.source != null else _find_dock(false)
	var target: Building = _transport.target if _transport.target != null else _find_dock(true)
	var menu_key: String = UiTexts.get_key(&"build_menu")
	if source == null:
		return "Pose un quai dans la carrière, sur un emplacement marqué au bord de la route.   %s : construire" % menu_key
	if source.feeders.is_empty():
		return "Extrais du métal dans la carrière et amène-le au quai par un tapis."
	if _transport.trips == 0 and source.count_stock() == 0 and (_transport.truck == null or _transport.truck.cargo.is_empty()):
		return "Le quai de la carrière attend son premier item. S'il reste vide, vise un extracteur et tourne sa sortie vers le tapis.   %s : tourner" % UiTexts.get_key(&"build_rotate")
	if target == null:
		return "Pose un quai dans l'usine, au bord de la route."
	if not _transport.has_line():
		if selected == null:
			return "Clique sur le quai de la carrière, puis sur celui de l'usine."
		return "Clique maintenant sur le quai de la carrière." if _is_in_factory(selected) else "Clique maintenant sur le quai de l'usine."
	if _transport.truck == null:
		return "La ligne est ouverte. Achète le camion."
	if target.exits.is_empty():
		return "Relie l'avant du quai de l'usine au point de livraison, par un tapis."
	if _transport.trips > 0 and _factory.delivered.get(BEST_CARGO, 0) == 0:
		return "Le camion a peu de place : fondre le métal dans la carrière remplit ses voyages de plaques, bien mieux payées."
	return ""


func _find_dock(in_factory: bool) -> Building:
	for bay: RoadMap.Bay in _transport.roads.bays:
		var dock: Building = _factory.get_building_at(bay.dock)
		if dock != null and dock.is_dock() and _is_in_factory(dock) == in_factory:
			return dock
	return null


func _is_in_factory(dock: Building) -> bool:
	return _transport.roads.slabs[FACTORY_SLAB].area.has_point(dock.cell)


func _get_place(dock: Building) -> String:
	for slab: RoadMap.Slab in _transport.roads.slabs:
		if slab.area.has_point(dock.cell):
			return slab.title
	return ""
