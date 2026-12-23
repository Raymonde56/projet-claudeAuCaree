class_name OperatorsView
extends Node3D
## Ouvriers et robots au poste. Lit la simulation, sans la modifier.
##
##   ouvrier   au levier quand la machine tourne, poing sur la hanche quand elle attend, mains sur la tête quand
##             le courant manque, qu'une machine casse, qu'un saboteur approche ou qu'un robot remplace un voisin
##   robot     précis et régulier, replié quand la machine attend, bras tombé et lampe éteinte hors tension

const SIZE: float = 1.3
## Place au poste, vue d'un côté de la machine : contre sa paroi, face à elle.
const POST: Vector3 = Vector3(-0.2, 0.0, 0.53)
const POST_HEADING: float = PI / 2.0
## Côtés possibles, en quarts de tour, par ordre de préférence. Jamais celui de la sortie.
const SIDES: Array[int] = [0, 2, 3]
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
const BELT_HEIGHT: float = 0.2


class Post:
	var building: Building
	var is_robot: bool
	var slot: int
	## Côté de la machine, en quarts de tour dans la grille.
	var side: int


class Fear:
	var cell: Vector2
	var reach: float
	var until: float


class Leaver:
	var walker: FigureWalker
	var path: Array[Vector2] = []


var workers: FigureCrowd
var robots: FigureCrowd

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


func setup(factory: FactorySystem, network: NetworkSystem, sabotage: SabotageSystem, area: AABB) -> void:
	_factory = factory
	_network = network
	_sabotage = sabotage
	workers = FigureCrowd.new(&"worker", FigureRig.JOINTS, area)
	robots = FigureCrowd.new(&"robot", FigureRig.ROBOT_JOINTS, area)
	add_child(workers)
	add_child(robots)
	Events.building_placed.connect(func(id: int, _type: StringName, _cell: Vector2i, _steps: int) -> void: _add_post(id))
	Events.building_removed.connect(_on_building_removed)
	Events.building_rotated.connect(_on_building_rotated)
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
	_fears = _fears.filter(func(fear: Fear) -> bool: return fear.until > _time)
	for i: int in ceili(float(_order.size()) / POLL_SHARE):
		_cursor = (_cursor + 1) % _order.size()
		_update_post(_posts[_order[_cursor]])
	if delta > 0.0:
		_raise_robots()
		_walk_leavers(delta)
	workers.commit(game_time)
	robots.commit(game_time)


## Hauteur du sol pour quelqu'un qui marche : il enjambe les tapis.
static func get_ground(factory: FactorySystem, point: Vector2) -> float:
	var building: Building = factory.get_building_at(Vector2i(point.round()))
	return BELT_HEIGHT if building != null and building.is_conveyor() else 0.0


## Place au sol de l'opérateur d'une machine, ou le centre du bâtiment s'il n'en a pas.
func get_post_point(building: Building) -> Vector2:
	if not _posts.has(building.id):
		return Vector2(building.cell)
	var place: Vector3 = _get_place(_posts[building.id], SIZE).origin
	return Vector2(place.x, place.z)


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
	post.side = _choose_side(post.building)
	post.slot = crowd.add(clip, _get_offset(post, clip), _get_rate(post, clip), _get_tint(post.building.id))
	crowd.place(post.slot, _get_place(post, SIZE))
	_update_post(post)


func _update_post(post: Post) -> void:
	var crowd: FigureCrowd = _get_crowd(post)
	var clip: FigureClips.Clip = _choose_clip(post)
	crowd.play(post.slot, clip, _get_offset(post, clip), _get_rate(post, clip))
	var side: int = _choose_side(post.building)
	if side != post.side:
		post.side = side
		crowd.place(post.slot, _get_place(post, SIZE))
	if post.is_robot:
		var online: bool = _network.is_cabled(post.building) and _network.is_core_enabled() and not _network.is_dark(post.building)
		var level: float = 0.0
		if online and clip != FigureClips.Clip.ROBOT_OFF:
			level = IDLE_LAMP if clip == FigureClips.Clip.ROBOT_WAIT else 1.0
		crowd.set_lamp(post.slot, level)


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


# Le côté le plus dégagé : personne ne travaille debout sur un tapis.
func _choose_side(building: Building) -> int:
	var best: int = 0
	var least: int = 3
	for quarter: int in SIDES:
		var side: int = posmod(building.rotation_steps + quarter, 4)
		var neighbour: Building = _factory.get_building_at(building.cell + Building.DIRECTIONS[(side + 1) % 4])
		var clutter: int = 0
		if neighbour != null:
			clutter = 2 if neighbour.is_conveyor() else 1
		if clutter < least:
			least = clutter
			best = side
	return best


func _get_place(post: Post, size: float) -> Transform3D:
	var angle: float = -post.side * PI / 2.0
	var place: Vector3 = Vector3(post.building.cell.x, 0.0, post.building.cell.y) + POST.rotated(Vector3.UP, angle)
	return Transform3D(Basis(Vector3.UP, angle + POST_HEADING).scaled(Vector3.ONE * maxf(size, 0.001)), place)


func _get_crowd(post: Post) -> FigureCrowd:
	return robots if post.is_robot else workers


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
	if not _posts.has(id):
		return
	_leave(_posts[id])
	_posts.erase(id)
	_order.erase(id)
	_rising.erase(id)


func _on_building_rotated(id: int, _steps: int) -> void:
	if _posts.has(id):
		_update_post(_posts[id])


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
	if post.is_robot or _leavers.size() >= MAX_LEAVING:
		_get_crowd(post).remove(post.slot)
		return
	var place: Transform3D = _get_place(post, SIZE)
	var start: Vector2 = Vector2(place.origin.x, place.origin.z)
	var leaver: Leaver = Leaver.new()
	leaver.walker = FigureWalker.new(workers, post.slot, SIZE, start, place.basis.get_euler().y)
	for cell: Vector2i in _sabotage.paths.find_path_out(start):
		leaver.path.append(Vector2(cell))
	var last: Vector2 = start if leaver.path.is_empty() else leaver.path.back()
	leaver.path.append(last + _get_way_out(last) * LEAVE_BEYOND)
	workers.play(post.slot, FigureClips.Clip.TRUDGE, 0.0, 0.0)
	_leavers.append(leaver)


# Direction du bord le plus proche.
func _get_way_out(point: Vector2) -> Vector2:
	var end: Vector2 = Vector2(_factory.zone.size - Vector2i.ONE)
	var gaps: Dictionary[Vector2, float] = {
		Vector2.LEFT: point.x, Vector2.RIGHT: end.x - point.x, Vector2.UP: point.y, Vector2.DOWN: end.y - point.y,
	}
	return gaps.keys().reduce(func(best: Vector2, way: Vector2) -> Vector2: return way if gaps[way] < gaps[best] else best)


func _walk_leavers(delta: float) -> void:
	for leaver: Leaver in _leavers.duplicate():
		var point: Vector2 = leaver.walker.point
		var left: float = LEAVE_SPEED * delta
		while left > 0.0 and not leaver.path.is_empty():
			var gap: float = point.distance_to(leaver.path[0])
			point = point.move_toward(leaver.path[0], left)
			if gap <= left:
				leaver.path.pop_front()
			left -= gap
		leaver.walker.move_to(point, get_ground(_factory, point), delta)
		if leaver.path.is_empty():
			workers.remove(leaver.walker.slot)
			_leavers.erase(leaver)
