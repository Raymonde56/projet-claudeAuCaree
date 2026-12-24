class_name OperatorsView
extends Node3D
## Ouvriers et robots au poste. Lit la simulation, sans la modifier.
##
##   ouvrier   au levier quand la machine tourne, poing sur la hanche quand elle attend, mains sur la tête quand
##             le courant manque, qu'une machine casse, qu'un saboteur approche ou qu'un robot remplace un voisin
##   robot     le même levier, précis et régulier ; replié quand la machine attend, bras tombé et lampe éteinte hors tension
##   pupitre   son levier joue le même mouvement que l'opérateur, à la même phase

const SIZE: float = 1.12
## De l'opérateur au milieu de son pupitre, à l'échelle 1. Comme TOOL_B dans assets/modeles/source/construire.py.
const DESK_AT: float = 0.22
## Une machine sur POLL_SHARE est relue à chaque image : les ouvriers ne réagissent pas tous au même instant.
const POLL_SHARE: int = 16
const SABOTEUR_FEAR: float = 3.5
const BREAK_FEAR: float = 5.0
const BREAK_FEAR_SECONDS: float = 12.0
const REPLACED_FEAR: float = 4.5
const REPLACED_FEAR_SECONDS: float = 7.0
const IDLE_LAMP: float = 0.3
## Départ d'un ouvrier remplacé.
const LEAVE_SPEED: float = 0.5
const LEAVE_BEYOND: float = 9.0
const MAX_LEAVING: int = 24
const ROBOT_DELAY: float = 0.7
const ROBOT_RISE: float = 0.6
## Quand une construction prend sa place, il fait le tour de la machine à pied.
const MOVE_SPEED: float = 0.8
const CORNER: float = 0.76
## On casse sa machine : il recule de quelques pas, et ne revient qu'une fois l'épave réparée.
const ESCAPE_SPEED: float = 1.9
const THREAT: float = 1.9
const FACING_MARGIN: float = 0.06
## Écart gardé par ceux qui passent devant un poste.
const PASS_ROOM: float = 0.22


class Post:
	var building: Building
	var is_robot: bool
	var slot: int
	var console: int
	var stance: WorkStance
	## Place où il s'est réfugié ; null s'il n'est pas menacé.
	var refuge: WorkStance
	## Construction pour laquelle la place a été choisie.
	var revision: int
	## En chemin vers une nouvelle place ; null au poste.
	var walker: FigureWalker
	var path: Array[Vector2] = []


class Fear:
	var cell: Vector2
	var reach: float
	var until: float


class Leaver:
	var walker: FigureWalker
	## Avancée sur le chemin, avant de s'écarter des postes.
	var point: Vector2
	var building_id: int
	var path: Array[Vector2] = []


var workers: FigureCrowd
var robots: FigureCrowd
var consoles: FigureCrowd
var footing: Footing
## Assaillants craints comme les saboteurs, quand la milice existe.
var militia: MilitiaSystem

var _factory: FactorySystem
var _network: NetworkSystem
var _sabotage: SabotageSystem
var _posts: Dictionary[int, Post] = {}
var _order: Array[int] = []
var _cursor: int = 0
var _fears: Array[Fear] = []
var _leavers: Array[Leaver] = []
## Robots qui montent du sol : machine -> heure d'arrivée.
var _rising: Dictionary[int, float] = {}
var _time: float = 0.0
## Change à chaque construction ou câble posé : les places sont alors à revoir.
var _revision: int = 0


func setup(factory: FactorySystem, network: NetworkSystem, sabotage: SabotageSystem, area: AABB) -> void:
	_factory = factory
	_network = network
	_sabotage = sabotage
	footing = Footing.new(factory, network)
	workers = FigureCrowd.new(&"worker", FigureRig.get_rest_joints(), area)
	robots = FigureCrowd.new(&"robot", FigureRig.ROBOT_JOINTS, area)
	consoles = FigureCrowd.new(&"console", FigureRig.get_rest_joints(), area)
	add_child(consoles)
	add_child(workers)
	add_child(robots)
	Events.building_placed.connect(func(id: int, _type: StringName, _cell: Vector2i, _steps: int) -> void: _on_building_placed(id))
	Events.building_removed.connect(_on_building_removed)
	Events.building_rotated.connect(func(_id: int, _steps: int) -> void: _revision += 1)
	Events.network_link_added.connect(func(_id: int, _from: int, _to: int) -> void: _revision += 1)
	Events.operator_changed.connect(_on_operator_changed)
	Events.machine_state_changed.connect(_on_machine_state_changed)
	for id: int in factory.buildings:
		_add_post(id)


## `game_time` : secondes de jeu.
func refresh(game_time: float) -> void:
	var delta: float = maxf(game_time - _time, 0.0)
	_time = game_time
	workers.clock = game_time
	robots.clock = game_time
	consoles.clock = game_time
	_fears = _fears.filter(func(fear: Fear) -> bool: return fear.until > _time)
	for i: int in ceili(float(_order.size()) / POLL_SHARE):
		_cursor = (_cursor + 1) % _order.size()
		_update_post(_posts[_order[_cursor]])
	if delta > 0.0:
		_raise_robots()
		_walk_to_new_places(delta)
		_walk_leavers(delta)
	workers.commit(game_time)
	robots.commit(game_time)
	consoles.commit(game_time)


func _add_post(id: int) -> void:
	var building: Building = _factory.buildings[id]
	if not building.is_machine():
		return
	var post: Post = Post.new()
	post.building = building
	post.is_robot = building.operator == Building.ROBOT
	_posts[id] = post
	_order.append(id)
	_enter(post)


func _enter(post: Post) -> void:
	var crowd: FigureCrowd = _get_crowd(post)
	var clip: FigureClips.Clip = _choose_clip(post)
	post.revision = _revision
	post.stance = WorkStance.at_post(footing, post.building)
	footing.posts[post.building.id] = post.stance.area
	post.slot = crowd.add(clip, _get_offset(post, clip), _get_rate(post, clip), _get_tint(post.building.id))
	crowd.place(post.slot, _get_place(post, SIZE))
	post.console = consoles.add(clip, _get_offset(post, clip), _get_rate(post, clip), 0.5)
	consoles.place(post.console, _get_place(post, SIZE))
	footing.desks[post.building.id] = post.stance.place + post.stance.facing * DESK_AT * SIZE
	_update_post(post)


func _update_post(post: Post) -> void:
	if post.revision != _revision:
		post.revision = _revision
		_review_place(post)
	if not post.is_robot and _is_attacked(post.building) != (post.refuge != null):
		_change_refuge(post)
	var crowd: FigureCrowd = _get_crowd(post)
	var clip: FigureClips.Clip = _choose_clip(post)
	if post.walker != null:
		consoles.play(post.console, FigureClips.Clip.WORRY, 0.0, 0.0)
		return
	for figure: FigureCrowd in [crowd, consoles]:
		figure.play(post.slot if figure == crowd else post.console, clip, _get_offset(post, clip), _get_rate(post, clip))
	if post.is_robot:
		var online: bool = _network.is_cabled(post.building) and _network.is_core_enabled() and not _network.is_dark(post.building)
		var level: float = 0.0
		if online and clip != FigureClips.Clip.ROBOT_OFF:
			level = IDLE_LAMP if clip == FigureClips.Clip.ROBOT_WAIT else 1.0
		crowd.set_lamp(post.slot, level)


# Une construction a changé les alentours : il ne bouge que si sa place est devenue moins bonne qu'une autre.
func _review_place(post: Post) -> void:
	var stance: WorkStance = WorkStance.at_post(footing, post.building)
	if stance.place.is_equal_approx(post.stance.place) and stance.facing.is_equal_approx(post.stance.facing):
		return
	var start: Vector2 = _get_standing(post).place if post.walker == null else post.walker.point
	post.stance = stance
	footing.posts[post.building.id] = stance.area
	consoles.place(post.console, _get_place(post, SIZE))
	footing.desks[post.building.id] = post.stance.place + post.stance.facing * DESK_AT * SIZE
	if post.is_robot:
		_rising[post.building.id] = _time
		robots.place(post.slot, _get_place(post, 0.0))
		return
	post.refuge = null
	_walk_to(post, start, _get_way_around(Vector2(post.building.cell), start, stance.place), FigureClips.Clip.TRUDGE)


func _walk_to(post: Post, start: Vector2, path: Array[Vector2], clip: FigureClips.Clip) -> void:
	post.path = path
	if post.walker == null:
		post.walker = FigureWalker.new(workers, post.slot, SIZE, start, FigureWalker.get_heading(_get_standing(post).facing))
	workers.play(post.slot, clip, 0.0, 0.0)


func _is_attacked(building: Building) -> bool:
	if building.is_broken():
		return true
	for saboteur: Saboteur in _sabotage.saboteurs:
		if saboteur.building == building and saboteur.position.distance_to(building.cell) < THREAT:
			return true
	if militia != null:
		for man: Militiaman in militia.squad:
			if man.building == building and man.position.distance_to(building.cell) < THREAT:
				return true
	return false


# Recule devant le saboteur, ou revient au poste après son départ.
func _change_refuge(post: Post) -> void:
	var start: Vector2 = _get_standing(post).place if post.walker == null else post.walker.point
	var flees: bool = post.refuge == null
	post.refuge = WorkStance.at_refuge(footing, post.building, post.stance) if flees else null
	footing.posts[post.building.id] = _get_standing(post).area
	_walk_to(post, start, [_get_standing(post).place], FigureClips.Clip.FLEE if flees else FigureClips.Clip.TRUDGE)


func _get_standing(post: Post) -> WorkStance:
	return post.stance if post.refuge == null else post.refuge


# Contourne la machine par ses coins, dans le sens le plus court.
func _get_way_around(center: Vector2, from: Vector2, to: Vector2) -> Array[Vector2]:
	var way: Array[Vector2] = []
	var start: float = (from - center).angle()
	var turn: float = angle_difference(start, (to - center).angle())
	var corners: Array[float] = [PI * 0.25, PI * 0.75, -PI * 0.75, -PI * 0.25]
	corners.sort_custom(func(a: float, b: float) -> bool: return absf(angle_difference(start, a)) < absf(angle_difference(start, b)))
	for corner: float in corners:
		var part: float = angle_difference(start, corner)
		if signf(part) == signf(turn) and absf(part) < absf(turn):
			way.append(center + Vector2.from_angle(corner) * CORNER * sqrt(2.0))
	way.append(to)
	return way


func _walk_to_new_places(delta: float) -> void:
	for id: int in _posts:
		var post: Post = _posts[id]
		if post.walker == null:
			continue
		var point: Vector2 = _advance(post.walker.point, post.path, (MOVE_SPEED if post.refuge == null else ESCAPE_SPEED) * delta)
		post.walker.move_to(point, footing.get_ground(point), delta)
		if post.path.is_empty():
			# Arrivé, il se retourne avant de reprendre.
			post.walker.face(_get_standing(post).facing, delta)
			if absf(angle_difference(post.walker.heading, FigureWalker.get_heading(_get_standing(post).facing))) > FACING_MARGIN:
				continue
			post.walker = null
			workers.place(post.slot, _place_at(_get_standing(post), SIZE))
			_update_post(post)


# Avance le long d'un chemin, dont les étapes atteintes sont retirées.
func _advance(point: Vector2, path: Array[Vector2], distance: float) -> Vector2:
	while distance > 0.0 and not path.is_empty():
		var gap: float = point.distance_to(path[0])
		point = point.move_toward(path[0], distance)
		if gap <= distance:
			path.pop_front()
		distance -= gap
	return point


func _choose_clip(post: Post) -> FigureClips.Clip:
	var building: Building = post.building
	var runs: bool = building.state == Building.RUNNING or building.state == Building.SLOWED
	if post.is_robot:
		if runs:
			return FigureClips.Clip.ROBOT_WORK
		return FigureClips.Clip.ROBOT_WAIT if building.state == Building.IDLE else FigureClips.Clip.ROBOT_OFF
	if building.is_broken() or _is_cut_off(building) or _is_afraid(Vector2(building.cell)):
		return FigureClips.Clip.WORRY
	return FigureClips.Clip.WORK if runs else FigureClips.Clip.WAIT


# Reliée au réseau, mais plus rien n'arrive : câble coupé, quartier éteint ou noyau arrêté. Jamais reliée, il attend.
func _is_cut_off(building: Building) -> bool:
	return building.state != Building.UNLINKED and (not _network.is_online(building) or _network.is_dark(building) or not _network.is_core_enabled())


func _is_afraid(cell: Vector2) -> bool:
	for saboteur: Saboteur in _sabotage.saboteurs:
		if saboteur.position.distance_to(cell) < SABOTEUR_FEAR:
			return true
	if militia != null:
		for man: Militiaman in militia.squad:
			if man.position.distance_to(cell) < SABOTEUR_FEAR:
				return true
	for fear: Fear in _fears:
		if fear.cell.distance_to(cell) < fear.reach:
			return true
	return false


func _add_fear(building: Building, reach: float, seconds: float) -> void:
	var fear: Fear = Fear.new()
	fear.cell = building.cell
	fear.reach = reach
	fear.until = _time + seconds
	_fears.append(fear)


# Boucles par seconde. Au travail, la cadence est celle de la machine.
func _get_rate(post: Post, clip: FigureClips.Clip) -> float:
	var speed: float = 1.0
	if clip == FigureClips.Clip.WORK or clip == FigureClips.Clip.ROBOT_WORK:
		speed = _factory.catalog.operator_speeds.get(post.building.operator, 1.0)
		if post.building.state == Building.SLOWED:
			speed *= post.building.network_speed
	return speed / FigureClips.SECONDS[clip]


# Deux ouvriers voisins ne bougent jamais ensemble ; les robots, si : c'est ce qui les rend inhumains.
func _get_offset(post: Post, clip: FigureClips.Clip) -> float:
	if post.is_robot:
		return fposmod(_time * _get_rate(post, clip), 1.0)
	return fposmod(post.building.id * 0.618034, 1.0)


func _get_tint(id: int) -> float:
	return fposmod(id * 0.381966, 1.0)


func _get_place(post: Post, size: float) -> Transform3D:
	return _place_at(post.stance, size)


func _place_at(stance: WorkStance, size: float) -> Transform3D:
	var turn: Basis = Basis(Vector3.UP, FigureWalker.get_heading(stance.facing))
	return Transform3D(turn.scaled(Vector3.ONE * maxf(size, 0.001)), Vector3(stance.place.x, 0.0, stance.place.y))


func _get_crowd(post: Post) -> FigureCrowd:
	return robots if post.is_robot else workers


func _on_building_placed(id: int) -> void:
	_revision += 1
	_add_post(id)


func _on_operator_changed(id: int, operator: StringName) -> void:
	if not _posts.has(id):
		return
	var post: Post = _posts[id]
	_leave(post)
	post.is_robot = operator == Building.ROBOT
	_rising.erase(id)
	_enter(post)
	if post.is_robot:
		_rising[id] = _time + ROBOT_DELAY
		robots.place(post.slot, _get_place(post, 0.0))
		_add_fear(post.building, REPLACED_FEAR, REPLACED_FEAR_SECONDS)


func _on_building_removed(id: int, _cause: StringName) -> void:
	_revision += 1
	if not _posts.has(id):
		return
	_leave(_posts[id])
	_posts.erase(id)
	_order.erase(id)
	_rising.erase(id)
	footing.posts.erase(id)
	footing.desks.erase(id)


func _on_machine_state_changed(id: int, state: StringName) -> void:
	if state == Building.BROKEN and _factory.buildings.has(id):
		_add_fear(_factory.buildings[id], BREAK_FEAR, BREAK_FEAR_SECONDS)


func _raise_robots() -> void:
	for id: int in _rising.keys():
		var post: Post = _posts[id]
		var progress: float = clampf((_time - _rising[id]) / ROBOT_RISE, 0.0, 1.0)
		robots.place(post.slot, _get_place(post, SIZE * smoothstep(0.0, 1.0, progress)))
		if progress == 1.0:
			_rising.erase(id)


# Un ouvrier renvoyé quitte l'usine à pied. Un robot disparaît avec sa machine.
func _leave(post: Post) -> void:
	consoles.remove(post.console)
	if post.is_robot or _leavers.size() >= MAX_LEAVING:
		_get_crowd(post).remove(post.slot)
		return
	var start: Vector2 = _get_standing(post).place if post.walker == null else post.walker.point
	var leaver: Leaver = Leaver.new()
	leaver.walker = post.walker
	if leaver.walker == null:
		leaver.walker = FigureWalker.new(workers, post.slot, SIZE, start, FigureWalker.get_heading(_get_standing(post).facing))
	post.walker = null
	post.refuge = null
	for cell: Vector2i in _sabotage.paths.find_path_out(start):
		leaver.path.append(Vector2(cell))
	leaver.point = start
	leaver.building_id = post.building.id
	var last: Vector2 = start if leaver.path.is_empty() else leaver.path.back()
	leaver.path.append(last + get_way_out(last) * LEAVE_BEYOND)
	workers.play(post.slot, FigureClips.Clip.TRUDGE, 0.0, 0.0)
	_leavers.append(leaver)


func is_on_border(point: Vector2) -> bool:
	var end: Vector2 = Vector2(_factory.zone.size - Vector2i.ONE)
	return minf(minf(point.x, point.y), minf(end.x - point.x, end.y - point.y)) < 0.5


## Direction du bord le plus proche.
func get_way_out(point: Vector2) -> Vector2:
	var end: Vector2 = Vector2(_factory.zone.size - Vector2i.ONE)
	var gaps: Dictionary[Vector2, float] = {
		Vector2.LEFT: point.x, Vector2.RIGHT: end.x - point.x, Vector2.UP: point.y, Vector2.DOWN: end.y - point.y,
	}
	return gaps.keys().reduce(func(best: Vector2, way: Vector2) -> Vector2: return way if gaps[way] < gaps[best] else best)


func _walk_leavers(delta: float) -> void:
	for leaver: Leaver in _leavers.duplicate():
		leaver.point = _advance(leaver.point, leaver.path, LEAVE_SPEED * delta)
		# Il s'écarte des autres postes, et peu à peu du sien, où son remplaçant arrive.
		var point: Vector2 = footing.push_away(leaver.point, PASS_ROOM, leaver.building_id)
		leaver.walker.move_to(point, footing.get_ground(point), delta)
		if leaver.path.is_empty():
			workers.remove(leaver.walker.slot)
			_leavers.erase(leaver)
