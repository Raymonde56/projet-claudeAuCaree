class_name TransportSystem
extends SimulationSystem
## Ligne de camion entre deux quais. Essai de l'Issue 105 : une seule ligne, un seul camion.
##
## Un quai est un bâtiment comme un autre : ses tapis y entrent ou en sortent, le camion prend et pose le reste.

signal line_changed
signal truck_changed

const DOCK: StringName = &"dock"
## Résultats de check_line().
const VALID: StringName = &"valid"
const NOT_A_DOCK: StringName = &"not_a_dock"
const SAME_SLAB: StringName = &"same_slab"

var settings: TransportSettings
var roads: RoadMap
## Quai où le camion charge et quai où il décharge, ou null.
var source: Building
var target: Building
## Null tant qu'il n'est pas acheté.
var truck: Truck
## Items déchargés depuis le début, et débit du dernier voyage en items par minute.
var delivered: int = 0
var trips: int = 0
var items_per_minute: float = 0.0

var _factory: FactorySystem
var _seconds: float = 0.0
var _last_unload_seconds: float = -1.0
var _delivered_before: int = 0
var _wants_to_leave: bool = false


func _init(factory: FactorySystem, transport_settings: TransportSettings) -> void:
	_factory = factory
	settings = transport_settings
	roads = factory.zone.roads
	factory.building_dropped.connect(_on_building_dropped)


func step(_tick: int, tick_duration: float) -> void:
	_seconds += tick_duration
	if truck == null:
		return
	truck.previous_distance = truck.distance
	match truck.state:
		Truck.RETURNING, Truck.HAULING, Truck.LEAVING:
			_drive(tick_duration)
		Truck.LOADING:
			_load(tick_duration)
		Truck.UNLOADING:
			_unload(tick_duration)
		Truck.PARKED:
			if has_line() or _wants_to_leave:
				_choose_trip()


# --- Commandes du joueur ---

func has_line() -> bool:
	return source != null and target != null


func check_line(from: Building, to: Building) -> StringName:
	if from == null or to == null or not from.is_dock() or not to.is_dock():
		return NOT_A_DOCK
	for slab: RoadMap.Slab in roads.slabs:
		if slab.area.has_point(from.cell) and slab.area.has_point(to.cell):
			return SAME_SLAB
	return VALID


## Le camion chargera à `from` et livrera à `to`. Remplace la ligne en cours.
func open_line(from: Building, to: Building) -> StringName:
	var state: StringName = check_line(from, to)
	if state != VALID:
		return state
	close_line()
	source = from
	target = to
	_factory.set_dock_role(target, true)
	line_changed.emit()
	return VALID


## Le camion finit son trajet, puis attend une autre ligne avec ce qu'il porte.
func close_line() -> void:
	if target != null:
		_factory.set_dock_role(target, false)
	source = null
	target = null
	items_per_minute = 0.0
	_last_unload_seconds = -1.0
	line_changed.emit()


## Achète le camion. Il arrive par la route, du bord de la carte.
func buy_truck() -> bool:
	if truck != null or not has_line() or not _factory.spend(settings.truck_cost):
		return false
	_wants_to_leave = false
	truck = Truck.new()
	_send(Truck.RETURNING, roads.get_bay(source.cell))
	truck_changed.emit()
	return true


## Le camion repart par la route dès qu'il est à l'arrêt et vide ; son prix est alors rendu.
func sell_truck() -> void:
	_wants_to_leave = truck != null
	truck_changed.emit()


func is_leaving() -> bool:
	return _wants_to_leave


# --- Conduite ---

func _drive(tick_duration: float) -> void:
	truck.speed = minf(truck.speed + settings.acceleration * tick_duration, truck.path.get_speed_limit(truck.distance))
	# La vitesse doit aussi convenir là où ce pas l'amène, sinon le freinage finit par un coup sec.
	truck.speed = minf(truck.speed, truck.path.get_speed_limit(truck.distance + truck.speed * tick_duration))
	truck.distance += truck.speed * tick_duration
	if truck.distance < truck.path.end:
		return
	truck.distance = truck.path.end
	truck.speed = 0.0
	if truck.state == Truck.LEAVING:
		truck = null
		_factory.credits += settings.truck_cost
		_wants_to_leave = false
		truck_changed.emit()
		return
	_stop_at_bay()


# Le quai visé a pu être démonté ou changer de rôle pendant le trajet.
func _stop_at_bay() -> void:
	truck.idle_seconds = 0.0
	truck.handling = 0.0
	var dock: Building = _factory.get_building_at(truck.bay.dock)
	if dock != null and dock == target and not truck.cargo.is_empty():
		_set_state(Truck.UNLOADING)
	elif dock != null and dock == source and not _wants_to_leave and truck.cargo.is_empty():
		_set_state(Truck.LOADING)
	else:
		_set_state(Truck.PARKED)


func _choose_trip() -> void:
	if not truck.cargo.is_empty() and has_line():
		_send(Truck.HAULING, roads.get_bay(target.cell))
	elif _wants_to_leave:
		truck.cargo.clear()
		_send(Truck.LEAVING, null)
	elif has_line():
		_send(Truck.RETURNING, roads.get_bay(source.cell))
	else:
		_set_state(Truck.PARKED)


# `to` : place de quai visée, ou null pour quitter la carte.
func _send(state: StringName, to: RoadMap.Bay) -> void:
	if to != null and to == truck.bay:
		_stop_at_bay()
		return
	truck.path = _find_path(truck.bay, to)
	truck.distance = truck.path.start
	truck.previous_distance = truck.distance
	truck.bay = to
	_set_state(state)


## Trajets aller et retour de la ligne ouverte, ou aucun.
func get_line_paths() -> Array[TruckPath]:
	if not has_line():
		return []
	var from: RoadMap.Bay = roads.get_bay(source.cell)
	var to: RoadMap.Bay = roads.get_bay(target.cell)
	return [_find_path(from, to), _find_path(to, from)]


# Une place vide (null) est le bord de la carte.
func _find_path(from: RoadMap.Bay, to: RoadMap.Bay) -> TruckPath:
	var here: Vector2 = roads.entry if from == null else from.stop
	var corners: PackedVector2Array = PackedVector2Array() if from == null else from.points.slice(0, -1)
	corners.append_array(roads.find_way(roads.entry if from == null else from.points[-1], roads.exit if to == null else to.points[0]))
	if to != null:
		corners.append_array(to.points.slice(1))
	return TruckPath.new(corners, here, roads.exit if to == null else to.stop, settings)


# --- Chargement ---

func _load(tick_duration: float) -> void:
	if not has_line() or roads.get_bay(source.cell) != truck.bay or _wants_to_leave:
		_choose_trip()
		return
	truck.idle_seconds += tick_duration
	if truck.cargo.size() >= settings.capacity:
		if truck.idle_seconds >= settings.departure_seconds:
			_choose_trip()
		return
	if truck.idle_seconds >= settings.patience_seconds and not truck.cargo.is_empty():
		_choose_trip()
		return
	truck.handling = minf(truck.handling + tick_duration, settings.seconds_per_item)
	if truck.handling < settings.seconds_per_item:
		return
	var item: StringName = _find_stock(source.stock_in)
	if item == &"":
		return
	source.stock_in[item] -= 1
	truck.cargo.append(item)
	truck.handling = 0.0
	truck.idle_seconds = 0.0


func _unload(tick_duration: float) -> void:
	if not has_line() or roads.get_bay(target.cell) != truck.bay:
		_choose_trip()
		return
	truck.idle_seconds += tick_duration
	if truck.cargo.is_empty():
		if truck.idle_seconds >= settings.departure_seconds:
			_choose_trip()
		return
	truck.handling = minf(truck.handling + tick_duration, settings.seconds_per_item)
	if truck.handling < settings.seconds_per_item or target.count_stock() >= settings.dock_capacity:
		return
	var item: StringName = truck.cargo.pop_back()
	target.stock_out[item] = target.stock_out.get(item, 0) + 1
	truck.handling = 0.0
	truck.idle_seconds = 0.0
	delivered += 1
	if truck.cargo.is_empty():
		_measure_trip()


# Débit d'un voyage complet, d'un déchargement au suivant.
func _measure_trip() -> void:
	trips += 1
	if _last_unload_seconds >= 0.0:
		items_per_minute = (delivered - _delivered_before) * 60.0 / (_seconds - _last_unload_seconds)
	_last_unload_seconds = _seconds
	_delivered_before = delivered


func _find_stock(stock: Dictionary[StringName, int]) -> StringName:
	for item: StringName in stock:
		if stock[item] > 0:
			return item
	return &""


func _set_state(state: StringName) -> void:
	if truck.state != state:
		truck.state = state
		truck.idle_seconds = 0.0
		truck_changed.emit()


func _on_building_dropped(building: Building) -> void:
	if building == source or building == target:
		close_line()
