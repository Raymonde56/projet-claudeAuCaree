class_name VisitorsView
extends Node3D
## Saboteurs et technicien. Lit la simulation, sans la modifier.

const SIZE: float = 1.35
const MARKER_HEIGHT: float = 1.2
const MARKER_SIZE: Vector3 = Vector3(0.2, 0.22, 0.2)
const MARKER_BOB: float = 0.04
## Marqueur : orange = en route, rouge = à l'œuvre, gris = repart. L'action se lit aussi au geste.
const COMING: Color = Color("db912e")
const ACTING: Color = Color("d0492f")
const GOING: Color = Color("b9bdb8")
## Écart gardé avec la cible pendant l'action, et plus grand pas fait pour l'atteindre, en cellules.
const CABLE_GAP: float = 0.12
const MACHINE_GAP: float = 0.8
const CORE_GAP: float = 0.78
## Pas de côté pour ne pas frapper à travers l'ouvrier.
const SIDE_STEP: float = 0.36
const MAX_APPROACH: float = 0.55
const APPROACH_EASE: float = 5.0


class Figure:
	var visitor: Visitor
	var walker: FigureWalker
	var marker: MeshInstance3D
	## Rapprochement de la cible, de 0 à 1.
	var closeness: float = 0.0
	var target: Vector2


var saboteurs: FigureCrowd
var technicians: FigureCrowd

var _sabotage: SabotageSystem
var _infiltration: InfiltrationSystem
var _factory: FactorySystem
var _network: NetworkSystem
var _operators: OperatorsView
var _figures: Dictionary[int, Figure] = {}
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
	saboteurs = FigureCrowd.new(&"saboteur", FigureRig.JOINTS, area)
	technicians = FigureCrowd.new(&"technician", FigureRig.JOINTS, area)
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
		_move(figure, interpolation, delta)
		if figure.visitor.state == Saboteur.BREAKING:
			# L'impact tombe quand le temps restant passe un multiple de la cadence, comme les étincelles.
			var left: float = (figure.visitor as Saboteur).work_left - interpolation * tick_duration
			saboteurs.set_phase(figure.walker.slot, 1.0 - fposmod(left / _hit_seconds, 1.0))
	saboteurs.commit(game_time)
	technicians.commit(game_time)


func _move(figure: Figure, interpolation: float, delta: float) -> void:
	var visitor: Visitor = figure.visitor
	var acting: bool = visitor.state in [Saboteur.CUTTING, Saboteur.BREAKING, Technician.DISABLING]
	if acting:
		figure.target = _get_target(visitor)
	else:
		_play(figure)
	figure.closeness = lerpf(1.0 if acting else 0.0, figure.closeness, exp(-APPROACH_EASE * delta))
	var point: Vector2 = visitor.get_position(interpolation)
	if figure.closeness > 0.001:
		var gap: float = _get_gap(visitor)
		var way: Vector2 = figure.target - point
		point += way.normalized() * clampf(way.length() - gap, -MAX_APPROACH, MAX_APPROACH) * figure.closeness
	figure.walker.move_to(point, OperatorsView.get_ground(_factory, point), delta)
	if acting:
		figure.walker.face(figure.target - point, delta)
	figure.marker.position = Vector3(point.x, figure.walker.height + MARKER_HEIGHT + MARKER_BOB * sin(_time * 4.0), point.y)


func _on_state_changed(id: int, state: StringName) -> void:
	if state == Visitor.GONE:
		if _figures.has(id):
			var gone: Figure = _figures[id]
			gone.walker.crowd.remove(gone.walker.slot)
			gone.marker.queue_free()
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


func _show(visitor: Visitor) -> void:
	var figure: Figure = Figure.new()
	figure.visitor = visitor
	var crowd: FigureCrowd = technicians if visitor is Technician else saboteurs
	var clip: FigureClips.Clip = _choose_clip(visitor)
	var start: Vector2 = visitor.get_position()
	var next: Vector2 = Vector2(visitor.path[0]) if not visitor.path.is_empty() else _get_target(visitor)
	figure.target = start
	figure.walker = FigureWalker.new(crowd, crowd.add(clip, 0.0, 0.0, 0.5), SIZE, start, FigureWalker.get_heading(next - start))
	figure.marker = _make_marker()
	_figures[visitor.id] = figure
	_play(figure)


func _play(figure: Figure) -> void:
	var clip: FigureClips.Clip = _choose_clip(figure.visitor)
	var follows_simulation: bool = FigureClips.is_gait(clip) or clip == FigureClips.Clip.HIT
	var rate: float = 0.0 if follows_simulation else 1.0 / FigureClips.SECONDS[clip]
	figure.walker.crowd.play(figure.walker.slot, clip, 0.0, rate)
	(figure.marker.material_override as StandardMaterial3D).albedo_color = _get_marker_color(figure.visitor.state)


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
	return FigureClips.Clip.SNEAK if (visitor as Saboteur).building == null else FigureClips.Clip.SNEAK_HAMMER


func _get_target(visitor: Visitor) -> Vector2:
	if visitor is Technician:
		return Vector2(_network.get_core().cell)
	var saboteur: Saboteur = visitor
	if saboteur.building != null:
		var center: Vector2 = Vector2(saboteur.building.cell)
		var across: Vector2 = (center - saboteur.position).normalized().orthogonal()
		var side: float = signf((_operators.get_post_point(saboteur.building) - center).dot(across))
		return center - across * side * SIDE_STEP
	if saboteur.link != null:
		return Vector2(saboteur.link.from.cell + saboteur.link.to.cell) / 2.0
	return saboteur.position


func _get_gap(visitor: Visitor) -> float:
	if visitor is Technician:
		return CORE_GAP
	return CABLE_GAP if (visitor as Saboteur).building == null else MACHINE_GAP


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
