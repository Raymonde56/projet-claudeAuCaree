class_name MachineEffects
extends RefCounted
## Coups de masse, casse, épave et réparation d'une machine, d'un générateur ou d'un camion.

## Une masse vient de toucher une machine ou un camion.
signal struck(place: Vector3)

const DUST_COLOR: Color = Color(0.62, 0.605, 0.575, 0.85)
const REPAIR_DUST_COLOR: Color = Color(0.725, 0.741, 0.722, 0.6)
const DEBRIS_COLOR: Color = Color(0.3, 0.27, 0.25)
const HIT_HEIGHT: float = 0.45
const WRECK_HEIGHT: float = 0.35
const TOP_HEIGHT: float = 0.75
const HIT_FLASH: float = 0.25
const ECHO_FLASH: float = 0.35
## Marge, en secondes : sans elle, une erreur d'arrondi montre le coup un tick après que la masse a touché.
const HIT_MARGIN: float = 0.05

var _feel: EffectsFeel
var _factory: FactorySystem
var _sabotage: SabotageSystem
var _sparks: ParticleLayer
var _debris: ParticleLayer
var _dust: ParticleLayer
var _flashes: FlashLights
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
# Épave -> secondes avant son prochain crachat d'étincelles.
var _wrecks: Dictionary[int, float] = {}
# Saboteur ou milicien -> numéro du dernier coup montré.
var _hits: Dictionary[Visitor, int] = {}
## Point touché par la masse d'un saboteur, donné par son identifiant. Sans lui, le milieu de la face la plus proche.
var find_hit_point: Callable = Callable()
## Miliciens, qui frappent à la même cadence, et le point que touche leur masse.
var militia: MilitiaSystem
var find_militia_hit_point: Callable = Callable()
## Lignes de camions, et fonction(Truck) -> Transform3D qui donne la place d'un camion à l'écran.
var transport: TransportSystem
var find_truck: Callable = Callable()
# Camion en panne -> secondes avant son prochain crachat d'étincelles.
var _stalled: Dictionary[int, float] = {}
# Étincelles secondaires à venir : x = secondes restantes, puis la position au sol.
var _echoes: Array[Vector3] = []


func _init(feel: EffectsFeel, factory: FactorySystem, sabotage: SabotageSystem, sparks: ParticleLayer,
		debris: ParticleLayer, dust: ParticleLayer, flashes: FlashLights) -> void:
	_feel = feel
	_factory = factory
	_sabotage = sabotage
	_sparks = sparks
	_debris = debris
	_dust = dust
	_flashes = flashes
	Events.machine_state_changed.connect(_on_state_changed)
	Events.building_removed.connect(_on_building_removed)
	Events.truck_broken_changed.connect(_on_truck_changed)
	for building: Building in factory.buildings.values():
		if building.is_broken():
			_wrecks[building.id] = _pick_wait()


func count_wrecks() -> int:
	return _wrecks.size()


func refresh(delta: float) -> void:
	_show_hits()
	_show_echoes(delta)
	for id: int in _wrecks:
		_wrecks[id] -= delta
		if _wrecks[id] <= 0.0:
			_wrecks[id] = _pick_wait()
			_spit(_get_place(_factory.buildings[id], WRECK_HEIGHT), _feel.wreck_sparks)
	_show_stalled(delta)


func _show_stalled(delta: float) -> void:
	if transport == null or not find_truck.is_valid():
		return
	for line: TransportLine in transport.lines:
		for truck: Truck in line.trucks:
			if not truck.is_broken:
				continue
			_stalled[truck.id] = _stalled.get(truck.id, _pick_wait()) - delta
			if _stalled[truck.id] <= 0.0:
				_stalled[truck.id] = _pick_wait()
				_spit(_get_truck_place(truck) + Vector3.UP * WRECK_HEIGHT, _feel.wreck_sparks)


func _on_truck_changed(_line_id: int, truck_id: int, is_broken: bool) -> void:
	var truck: Truck = null if transport == null else transport.get_truck(truck_id)
	if truck == null or not find_truck.is_valid():
		return
	if is_broken:
		_break(_get_truck_place(truck))
	else:
		_stalled.erase(truck_id)
		_raise_dust(_get_truck_place(truck) + Vector3.UP * WRECK_HEIGHT)


func _get_truck_place(truck: Truck) -> Vector3:
	return (find_truck.call(truck) as Transform3D).origin


func _on_state_changed(id: int, state: StringName) -> void:
	var building: Building = _factory.buildings.get(id)
	if building == null:
		return
	if state == Building.BROKEN:
		_wrecks[id] = _pick_wait()
		_break(_get_place(building, 0.0))
	elif _wrecks.erase(id):
		# La machine se redresse : la poussière accumulée sur le dessus retombe.
		_raise_dust(_get_place(building, TOP_HEIGHT))


func _raise_dust(place: Vector3) -> void:
	_dust.burst(place, _feel.repair_dust, Vector2(0.2, 1.1), Vector2(0.12, 0.26), Vector2(0.9, 1.7), REPAIR_DUST_COLOR, 1.0, 0.45)


func _on_building_removed(id: int, _cause: StringName) -> void:
	_wrecks.erase(id)


func _break(place: Vector3) -> void:
	var middle: Vector3 = place + Vector3.UP * HIT_HEIGHT
	_flashes.flash(middle + Vector3.UP * HIT_HEIGHT)
	_sparks.burst(middle, _feel.break_sparks, Vector2(1.5, 7.5), Vector2(0.014, 0.034), Vector2(0.45, 1.3), Color.WHITE, 0.1, 0.25)
	_debris.burst(middle, _feel.break_debris, Vector2(1.2, 4.2), Vector2(0.09, 0.22), Vector2(1.6, 3.2), DEBRIS_COLOR, 0.2, 0.3)
	# Deux couches : une couronne qui file au ras du sol, une bouffée qui monte lentement.
	_dust.burst(place + Vector3.UP * 0.12, _feel.break_dust, Vector2(1.6, 4.6), Vector2(0.24, 0.42), Vector2(0.9, 2.0), DUST_COLOR, 1.0, 0.35)
	_dust.burst(middle, _feel.break_dust / 2, Vector2(0.3, 1.4), Vector2(0.3, 0.5), Vector2(1.4, 2.8), DUST_COLOR.darkened(0.45), 0.0, 0.25)
	for delay: float in _feel.break_echoes:
		_echoes.append(Vector3(delay, place.x, place.z))


func _show_echoes(delta: float) -> void:
	for i: int in range(_echoes.size() - 1, -1, -1):
		_echoes[i].x -= delta
		if _echoes[i].x <= 0.0:
			var place: Vector3 = Vector3(_echoes[i].y, WRECK_HEIGHT, _echoes[i].z)
			_flashes.flash(place + Vector3.UP * HIT_HEIGHT, ECHO_FLASH)
			_spit(place, _feel.echo_sparks)
			_echoes.remove_at(i)


# Les coups suivent le temps de travail de la simulation : le dernier tombe quand la machine cède.
func _show_hits() -> void:
	var seen: Dictionary[Visitor, int] = {}
	for saboteur: Saboteur in _sabotage.saboteurs:
		if saboteur.state == Saboteur.BREAKING and saboteur.building != null:
			seen[saboteur] = _show_work(saboteur, saboteur.work_left, _get_place(saboteur.building, HIT_HEIGHT), find_hit_point)
		elif saboteur.state == Saboteur.BREAKING and saboteur.truck != null and find_truck.is_valid():
			seen[saboteur] = _show_work(saboteur, saboteur.work_left, _get_truck_place(saboteur.truck) + Vector3.UP * WRECK_HEIGHT, find_hit_point)
	if militia != null:
		for man: Militiaman in militia.squad:
			if man.state == Militiaman.BREAKING and man.building != null:
				seen[man] = _show_work(man, man.work_left, _get_place(man.building, HIT_HEIGHT), find_militia_hit_point)
	_hits = seen


# Montre un coup si le temps restant vient d'en passer un. Renvoie son numéro.
func _show_work(visitor: Visitor, work_left: float, target: Vector3, find_point: Callable) -> int:
	var hit: int = floori(maxf(work_left - HIT_MARGIN, 0.0) / _feel.hit_interval)
	if _hits.get(visitor, hit) != hit:
		_hit(visitor, target, find_point)
	return hit


func _hit(visitor: Visitor, target: Vector3, find_point: Callable) -> void:
	# L'impact est sur la face tournée vers celui qui frappe.
	var from: Vector3 = Vector3(visitor.position.x, HIT_HEIGHT, visitor.position.y)
	var place: Vector3 = target.move_toward(from, 0.4)
	if find_point.is_valid():
		place = find_point.call(visitor.id, place)
	struck.emit(place)
	_flashes.flash(place + Vector3.UP * 0.2, HIT_FLASH)
	_sparks.burst(place, _feel.hit_sparks, Vector2(0.8, 4.2), Vector2(0.01, 0.024), Vector2(0.3, 0.8), Color.WHITE, 0.15, 0.04)
	_dust.burst(place, 3, Vector2(0.2, 0.9), Vector2(0.08, 0.16), Vector2(0.5, 1.0), DUST_COLOR, 0.4, 0.1)


func _spit(place: Vector3, count: int) -> void:
	var offset: Vector3 = Vector3(_random.randf_range(-0.2, 0.2), 0.0, _random.randf_range(-0.2, 0.2))
	_sparks.burst(place + offset, count, Vector2(0.8, 4.2), Vector2(0.01, 0.024), Vector2(0.3, 0.8), Color.WHITE, 0.15, 0.04)


func _pick_wait() -> float:
	return _random.randf_range(_feel.wreck_interval.x, _feel.wreck_interval.y)


func _get_place(building: Building, height: float) -> Vector3:
	return Vector3(building.cell.x, height, building.cell.y)
