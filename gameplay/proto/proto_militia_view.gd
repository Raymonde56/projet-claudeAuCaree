extends Node3D
## Miliciens et décharges des pylônes, avec un fanion provisoire.
## La version définitive est au rôle B.

const SIZE: float = VisitorsView.SIZE
const MARGIN: float = 4.0
const HEIGHT: float = 3.0
const TINT: float = 0.9
## Temps entre deux coups de masse, celui des étincelles.
const HIT_SECONDS: float = 0.8
const PENNANT: Vector3 = Vector3(0.3, 0.2, 0.03)
const PENNANT_HEIGHT: float = 1.1
## Distance sur laquelle il quitte le milieu des cellules pour sa place de travail, puis y revient.
const APPROACH: float = 1.3
## Fanion : orange = en route, rouge = à l'œuvre, gris = repli.
const COLORS: Dictionary[StringName, Color] = {
	Visitor.APPROACHING: Color("db912e"),
	Militiaman.BREAKING: Color("d0492f"),
	Militiaman.RETREATING: Color("b9bdb8"),
}
const CLIPS: Dictionary[StringName, FigureClips.Clip] = {
	Visitor.APPROACHING: FigureClips.Clip.SNEAK_HAMMER,
	Militiaman.BREAKING: FigureClips.Clip.HIT,
	Militiaman.RETREATING: FigureClips.Clip.FLEE,
}
const ARC_COLOR: Color = Color("e8f1ea")
const ARC_SECONDS: float = 0.3
const ARC_STEPS: int = 7
const ARC_SPREAD: float = 0.16
const ARC_WIDTH: float = 0.04
const TIP_HEIGHT: float = 1.3
const CHEST_HEIGHT: float = 0.6


class Figure:
	var man: Militiaman
	var walker: FigureWalker
	var pennant: MeshInstance3D
	## Place dégagée devant la machine visée ; null tant qu'il en est loin.
	var stance: WorkStance
	var target: Building
	## Écart avec sa position dans la simulation.
	var shift: Vector2 = Vector2.ZERO
	var last_point: Vector2


var _militia: MilitiaSystem
var _factory: FactorySystem
var _operators: OperatorsView
var _crowd: FigureCrowd
var _figures: Dictionary[int, Figure] = {}
var _arc: MeshInstance3D
var _arc_mesh: ImmediateMesh = ImmediateMesh.new()
# Décharges visibles : [départ, arrivée, heure de fin].
var _arcs: Array[Array] = []
var _time: float = 0.0


func setup(militia: MilitiaSystem, factory: FactorySystem, operators: OperatorsView) -> void:
	_militia = militia
	_factory = factory
	_operators = operators
	operators.militia = militia
	var size: Vector2 = Vector2(factory.zone.size) + Vector2.ONE * 2.0 * MARGIN
	_crowd = FigureCrowd.new(&"militiaman", FigureRig.get_rest_joints(), AABB(Vector3(-MARGIN, -1.0, -MARGIN), Vector3(size.x, HEIGHT, size.y)))
	add_child(_crowd)
	_arc = _make_mesh(_arc_mesh, ARC_COLOR)
	add_child(_arc)
	Events.human_state_changed.connect(_on_state_changed)
	Events.pylon_fired.connect(_on_pylon_fired)
	for man: Militiaman in militia.squad:
		_show(man)


## À appeler à chaque image.
func refresh(simulation: Simulation) -> void:
	var interpolation: float = simulation.get_interpolation()
	var game_time: float = (simulation.tick + interpolation) * simulation.tick_duration
	var delta: float = maxf(game_time - _time, 0.0)
	_time = game_time
	_crowd.clock = game_time
	for figure: Figure in _figures.values():
		if figure.man.building != null:
			HammerStrikes.prepare(figure.man.building.type.id, SIZE)
		var point: Vector2 = _get_place(figure, interpolation)
		figure.walker.move_to(point, _operators.footing.get_ground(point), delta)
		if figure.man.state == Militiaman.BREAKING and figure.man.building != null:
			figure.walker.face(figure.stance.facing, delta)
			var left: float = figure.man.work_left - interpolation * simulation.tick_duration
			_crowd.set_phase(figure.walker.slot, 1.0 - fposmod(left / HIT_SECONDS, 1.0))
		figure.pennant.position = Vector3(point.x, figure.walker.height + PENNANT_HEIGHT, point.y)
	_crowd.commit(game_time)
	_draw_arcs()


## Point touché par la masse, ou `fallback` si ce milicien n'est pas en place.
func get_hit_point(id: int, fallback: Vector3) -> Vector3:
	var figure: Figure = _figures.get(id)
	return fallback if figure == null or figure.stance == null else figure.stance.hit_point


# Il suit les cellules de la simulation, puis glisse vers une place d'où la masse touche la machine, à l'écart de l'opérateur.
func _get_place(figure: Figure, interpolation: float) -> Vector2:
	var man: Militiaman = figure.man
	var point: Vector2 = man.get_position(interpolation)
	var step: float = point.distance_to(figure.last_point)
	figure.last_point = point
	var acting: bool = man.state == Militiaman.BREAKING and man.building != null
	var left: float = 0.0 if acting else _get_distance_left(man, point)
	if man.building != null and man.state != Militiaman.RETREATING and left < APPROACH:
		if figure.stance == null or figure.target != man.building:
			figure.target = man.building
			figure.stance = WorkStance.to_hit(_operators.footing, man.building, point + figure.shift, SIZE)
			_play(figure)
		var wanted: Vector2 = (figure.stance.place - point) * smoothstep(0.0, 1.0, 1.0 - left / APPROACH)
		# Une cible voisine de la précédente : il y marche au lieu d'y sauter.
		figure.shift = wanted if figure.shift.distance_to(wanted) < maxf(2.0 * step, 0.02) else figure.shift.move_toward(wanted, maxf(2.0 * step, 0.02))
	else:
		figure.shift = figure.shift.move_toward(Vector2.ZERO, step)
	point += figure.shift
	return point if acting else _operators.footing.push_away(point, VisitorsView.ROOM)


func _get_distance_left(man: Militiaman, point: Vector2) -> float:
	var left: float = 0.0
	for cell: Vector2i in man.path:
		left += point.distance_to(cell)
		point = Vector2(cell)
	return left


func _on_state_changed(id: int, state: StringName) -> void:
	if state == Visitor.GONE:
		if _figures.has(id):
			_crowd.remove(_figures[id].walker.slot)
			_figures[id].pennant.queue_free()
			_figures.erase(id)
		return
	if _figures.has(id):
		_play(_figures[id])
		return
	for man: Militiaman in _militia.squad:
		if man.id == id:
			_show(man)


func _show(man: Militiaman) -> void:
	var figure: Figure = Figure.new()
	figure.man = man
	figure.last_point = man.get_position()
	figure.walker = FigureWalker.new(_crowd, _crowd.add(CLIPS[man.state], 0.0, 0.0, TINT), SIZE, man.get_position(), 0.0)
	var plate: BoxMesh = BoxMesh.new()
	plate.size = PENNANT
	figure.pennant = _make_mesh(plate, COLORS[man.state])
	add_child(figure.pennant)
	_figures[man.id] = figure
	_play(figure)


func _play(figure: Figure) -> void:
	var clip: FigureClips.Clip = CLIPS[figure.man.state]
	if figure.stance != null and clip == figure.stance.clip:
		clip = figure.stance.fit_clip() as FigureClips.Clip
	_crowd.play(figure.walker.slot, clip, 0.0, 0.0)
	(figure.pennant.material_override as StandardMaterial3D).albedo_color = COLORS[figure.man.state]


func _on_pylon_fired(pylon_id: int, human_id: int) -> void:
	if not _figures.has(human_id):
		return
	var from: Vector2i = _factory.buildings[pylon_id].cell
	var to: Vector2 = _figures[human_id].walker.point
	_arcs.append([Vector3(from.x, TIP_HEIGHT, from.y), Vector3(to.x, CHEST_HEIGHT, to.y), _time + ARC_SECONDS])


# Trait brisé, redessiné à chaque image tant qu'il dure.
func _draw_arcs() -> void:
	_arcs = _arcs.filter(func(arc: Array) -> bool: return arc[2] > _time)
	_arc_mesh.clear_surfaces()
	if _arcs.is_empty():
		return
	_arc_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for arc: Array in _arcs:
		var previous: Vector3 = arc[0]
		for step: int in range(1, ARC_STEPS + 1):
			var next: Vector3 = (arc[0] as Vector3).lerp(arc[1], float(step) / ARC_STEPS)
			if step < ARC_STEPS:
				next += Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * ARC_SPREAD
			_add_ribbon(previous, next)
			previous = next
	_arc_mesh.surface_end()


func _add_ribbon(from: Vector3, to: Vector3) -> void:
	var side: Vector3 = Vector3.UP * ARC_WIDTH
	for point: Vector3 in [from - side, from + side, to + side, from - side, to + side, to - side]:
		_arc_mesh.surface_add_vertex(point)


func _make_mesh(mesh: Mesh, color: Color) -> MeshInstance3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = color
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance
