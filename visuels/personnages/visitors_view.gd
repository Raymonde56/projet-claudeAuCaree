class_name VisitorsView
extends Node3D
## Saboteurs et technicien. Lit la simulation, sans la modifier.

const SIZE: float = 1.15
const MARKER_HEIGHT: float = 1.0
const MARKER_SIZE: Vector3 = Vector3(0.11, 0.13, 0.11)
const MARKER_BOB: float = 0.03
## Marqueur : orange = en route, rouge = à l'œuvre, gris = repart. L'action se lit aussi au geste.
const COMING: Color = Color("db912e")
const ACTING: Color = Color("d0492f")
const GOING: Color = Color("b9bdb8")
## Distance sur laquelle il quitte le milieu des cellules pour sa place de travail, puis y revient.
const APPROACH: float = 1.3
## Il arrive de plus loin que le bord de la zone, et disparaît au loin. La simulation, elle, s'arrête au bord.
const ENTRY: float = 2.5
const EXIT: float = 9.0
## Dernière image de l'approche des lames : au-delà, la boucle repartirait au début.
const REACH_END: float = 1.0 - 1.0 / PoseAtlas.FRAMES
## Écart gardé avec les opérateurs au poste.
const ROOM: float = 0.24


class Figure:
	var visitor: Visitor
	var walker: FigureWalker
	var marker: MeshInstance3D
	## Place de travail ; null tant qu'il est loin de sa cible.
	var stance: WorkStance
	var target: Object
	## Secondes passées devant le câble : les lames s'approchent d'abord, puis coupent.
	var cutting: float = 0.0
	## Chemin fait depuis qu'il a fini de travailler, en cellules.
	var walked: float = APPROACH
	var last_point: Vector2
	## Décalage vers l'extérieur à l'arrivée, résorbé en marchant.
	var entry: Vector2 = Vector2.ZERO


class Departure:
	var walker: FigureWalker
	var way: Vector2
	var speed: float
	var left: float = EXIT


var saboteurs: FigureCrowd
var technicians: FigureCrowd
## fonction(Truck) -> Transform3D : place d'un camion à l'écran.
var find_truck: Callable = Callable()

var _sabotage: SabotageSystem
var _infiltration: InfiltrationSystem
var _factory: FactorySystem
var _network: NetworkSystem
var _operators: OperatorsView
var _figures: Dictionary[int, Figure] = {}
var _departures: Array[Departure] = []
var _hit_seconds: float
var _time: float = 0.0


## `hit_seconds` : temps entre deux coups de masse, celui des étincelles.
func setup(sabotage: SabotageSystem, infiltration: InfiltrationSystem, factory: FactorySystem, network: NetworkSystem, operators: OperatorsView, hit_seconds: float, area: AABB) -> void:
	_sabotage = sabotage
	_infiltration = infiltration
	_factory = factory
	_network = network
	_operators = operators
	_hit_seconds = hit_seconds
	saboteurs = FigureCrowd.new(&"saboteur", FigureRig.get_rest_joints(), area)
	technicians = FigureCrowd.new(&"technician", FigureRig.get_rest_joints(), area)
	add_child(saboteurs)
	add_child(technicians)
	Events.human_state_changed.connect(_on_state_changed)
	for saboteur: Saboteur in sabotage.saboteurs:
		_show(saboteur)
	if infiltration.technician != null:
		_show(infiltration.technician)


## `game_time` : secondes de jeu. `interpolation` : avancée entre deux ticks. `tick_duration` : en secondes.
func refresh(game_time: float, interpolation: float, tick_duration: float) -> void:
	var delta: float = maxf(game_time - _time, 0.0)
	_time = game_time
	saboteurs.clock = game_time
	technicians.clock = game_time
	for figure: Figure in _figures.values():
		if figure.stance == null and figure.visitor is Saboteur and (figure.visitor as Saboteur).building != null:
			HammerStrikes.prepare((figure.visitor as Saboteur).building.type.id, SIZE)
		_move(figure, interpolation, delta)
		if figure.visitor.state == Saboteur.BREAKING:
			# L'impact tombe quand le temps restant passe un multiple de la cadence, comme les étincelles.
			var left: float = (figure.visitor as Saboteur).work_left - interpolation * tick_duration
			saboteurs.set_phase(figure.walker.slot, 1.0 - fposmod(left / _hit_seconds, 1.0))
	_walk_away(delta)
	saboteurs.commit(game_time)
	technicians.commit(game_time)


## Point touché par la masse, ou `fallback` si ce saboteur n'est pas en place.
func get_hit_point(id: int, fallback: Vector3) -> Vector3:
	var figure: Figure = _figures.get(id)
	return fallback if figure == null or figure.stance == null else figure.stance.hit_point


func _move(figure: Figure, interpolation: float, delta: float) -> void:
	var visitor: Visitor = figure.visitor
	var acting: bool = _is_acting(visitor)
	var point: Vector2 = visitor.get_position(interpolation)
	var step: float = point.distance_to(figure.last_point)
	figure.walked += step
	figure.last_point = point
	figure.entry = figure.entry.move_toward(Vector2.ZERO, step * 0.5)
	point += figure.entry
	var closeness: float = 0.0
	if acting or visitor.state == Visitor.APPROACHING:
		var left: float = 0.0 if acting else _get_distance_left(visitor, point)
		if left < APPROACH:
			_find_stance(figure)
			closeness = 1.0 - left / APPROACH
			figure.walked = 0.0 if closeness == 1.0 else APPROACH * (1.0 - closeness)
	else:
		closeness = maxf(1.0 - figure.walked / APPROACH, 0.0)
	if closeness < 1.0:
		_play(figure)
		if figure.stance != null:
			point = point.lerp(figure.stance.place, smoothstep(0.0, 1.0, closeness))
		point = _operators.footing.push_away(point, ROOM)
	elif figure.stance != null:
		point = figure.stance.place
	figure.walker.move_to(point, _operators.footing.get_ground(point), delta)
	if acting and figure.stance != null:
		figure.walker.face(figure.stance.facing, delta)
		var was_reaching: bool = _is_reaching(figure)
		figure.cutting += delta
		if visitor.state == Saboteur.CUTTING and was_reaching:
			saboteurs.set_phase(figure.walker.slot, minf(figure.cutting / FigureClips.REACH_SECONDS, REACH_END))
			if not _is_reaching(figure):
				_play(figure)
	else:
		figure.cutting = 0.0
	figure.marker.position = Vector3(point.x, figure.walker.height + MARKER_HEIGHT + MARKER_BOB * sin(_time * 3.0), point.y)


func _is_acting(visitor: Visitor) -> bool:
	return visitor.state in [Saboteur.CUTTING, Saboteur.BREAKING, Technician.DISABLING]


func _get_distance_left(visitor: Visitor, point: Vector2) -> float:
	var left: float = 0.0
	for cell: Vector2i in visitor.path:
		left += point.distance_to(cell)
		point = Vector2(cell)
	return left


# Sa place de travail est choisie une fois par cible, en arrivant.
func _find_stance(figure: Figure) -> void:
	var visitor: Visitor = figure.visitor
	var target: Object = _get_target(visitor)
	if figure.stance != null and figure.target == target:
		return
	figure.target = target
	var end: Vector2 = visitor.position if visitor.path.is_empty() else Vector2(visitor.path.back())
	if target is NetworkLink:
		figure.stance = WorkStance.to_cut(_operators.footing, target, end, SIZE)
	elif target is Truck:
		if find_truck.is_valid():
			figure.stance = WorkStance.to_hit_truck(_operators.footing, find_truck.call(target), end, SIZE)
	elif visitor is Technician:
		figure.stance = WorkStance.to_repair(_operators.footing, target, end, SIZE)
	else:
		figure.stance = WorkStance.to_hit(_operators.footing, target, end, SIZE)
	if _is_acting(visitor):
		_play(figure)


func _on_state_changed(id: int, state: StringName) -> void:
	if state == Visitor.GONE:
		if _figures.has(id):
			var gone: Figure = _figures[id]
			gone.marker.queue_free()
			_depart(gone)
			_figures.erase(id)
		return
	if _figures.has(id):
		_play(_figures[id])
		return
	if _infiltration.technician != null and _infiltration.technician.id == id:
		_show(_infiltration.technician)
		return
	for saboteur: Saboteur in _sabotage.saboteurs:
		if saboteur.id == id:
			_show(saboteur)


# Il est sorti de la zone : il continue tout droit vers la brume.
func _depart(figure: Figure) -> void:
	var departure: Departure = Departure.new()
	departure.walker = figure.walker
	departure.way = _operators.get_way_out(figure.visitor.position)
	departure.speed = 2.6 if figure.visitor is Saboteur else 1.2
	var clip: FigureClips.Clip = FigureClips.Clip.FLEE if figure.visitor is Saboteur else FigureClips.Clip.STRIDE
	figure.walker.crowd.play(figure.walker.slot, clip, 0.0, 0.0)
	_departures.append(departure)


func _walk_away(delta: float) -> void:
	for departure: Departure in _departures.duplicate():
		var step: float = departure.speed * delta
		departure.left -= step
		var point: Vector2 = departure.walker.point + departure.way * step
		departure.walker.move_to(point, _operators.footing.get_ground(point), delta)
		if departure.left <= 0.0:
			departure.walker.crowd.remove(departure.walker.slot)
			_departures.erase(departure)


func _show(visitor: Visitor) -> void:
	var figure: Figure = Figure.new()
	figure.visitor = visitor
	var crowd: FigureCrowd = technicians if visitor is Technician else saboteurs
	var clip: FigureClips.Clip = _choose_clip(visitor)
	var start: Vector2 = visitor.get_position()
	var next: Vector2 = Vector2(visitor.path[0]) if not visitor.path.is_empty() else start + Vector2.RIGHT
	figure.last_point = start
	if visitor.state == Visitor.APPROACHING and _operators.is_on_border(start):
		figure.entry = _operators.get_way_out(start) * ENTRY
		start += figure.entry
		next += figure.entry * 0.5
	figure.walker = FigureWalker.new(crowd, crowd.add(clip, 0.0, 0.0, 0.5), SIZE, start, FigureWalker.get_heading(next - start))
	figure.marker = _make_marker()
	_figures[visitor.id] = figure
	_play(figure)


func _play(figure: Figure) -> void:
	var clip: FigureClips.Clip = _choose_clip(figure.visitor)
	var follows_simulation: bool = FigureClips.is_gait(clip) or clip == FigureClips.Clip.HIT
	if figure.stance != null and clip == figure.stance.clip:
		clip = figure.stance.fit_clip(_is_reaching(figure)) as FigureClips.Clip
	var rate: float = 0.0 if follows_simulation else 1.0 / FigureClips.SECONDS[_choose_clip(figure.visitor)]
	if figure.visitor.state == Saboteur.CUTTING and _is_reaching(figure):
		rate = 0.0
	figure.walker.crowd.play(figure.walker.slot, clip, 0.0, rate)
	(figure.marker.material_override as StandardMaterial3D).albedo_color = _get_marker_color(figure.visitor.state)


func _is_reaching(figure: Figure) -> bool:
	return figure.cutting < FigureClips.REACH_SECONDS


func _choose_clip(visitor: Visitor) -> FigureClips.Clip:
	match visitor.state:
		Saboteur.CUTTING:
			return FigureClips.Clip.CUT
		Saboteur.BREAKING:
			return FigureClips.Clip.HIT
		Saboteur.FLEEING:
			return FigureClips.Clip.FLEE
		Technician.DISABLING:
			return FigureClips.Clip.REPAIR
	if visitor is Technician:
		return FigureClips.Clip.STRIDE
	return FigureClips.Clip.SNEAK_HAMMER if (visitor as Saboteur).is_breaker() else FigureClips.Clip.SNEAK


# Machine, camion, câble ou noyau visé.
func _get_target(visitor: Visitor) -> Object:
	if visitor is Technician:
		return _network.get_core()
	var saboteur: Saboteur = visitor
	if saboteur.truck != null:
		return saboteur.truck
	return saboteur.link if saboteur.building == null else saboteur.building


func _get_marker_color(state: StringName) -> Color:
	if state == Visitor.APPROACHING:
		return COMING
	return GOING if state in [Saboteur.FLEEING, Technician.LEAVING] else ACTING


# Pointe tournée vers le bas : montre la personne, même derrière une machine.
func _make_marker() -> MeshInstance3D:
	var cone: CylinderMesh = CylinderMesh.new()
	cone.top_radius = MARKER_SIZE.x / 2.0
	cone.bottom_radius = 0.0
	cone.height = MARKER_SIZE.y
	cone.radial_segments = 4
	cone.rings = 1
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var marker: MeshInstance3D = MeshInstance3D.new()
	marker.mesh = cone
	marker.material_override = material
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(marker)
	return marker
