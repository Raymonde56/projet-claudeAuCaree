class_name HammerStrikes
extends RefCounted
## Où et comment frapper chaque machine : la masse arrive à plat sur la vraie tôle, et rien ne traverse la machine pendant l'élan.
## Calculé une fois par type de bâtiment.

## Hauteurs du coup, à l'échelle 1, et inclinaisons du manche à l'impact.
const LOWEST: float = 0.26
const HIGHEST: float = 0.6
const HEIGHT_STEP: float = 0.04
const LEANS: Array[float] = [0.3, 0.45, 0.6, 0.75, 0.9, 1.05]
## Écarts essayés de part et d'autre du milieu d'un côté, en cellules.
const SHIFTS: Array[float] = [0.0, -0.12, 0.12, -0.24, 0.24, -0.33, 0.33]
## Coups de biais, pour se tenir à côté d'un pupitre : angle avec le côté, en radians.
const TURNS: Array[float] = [0.0, 0.4, -0.4, 0.7, -0.7]
## D'où part la recherche de la paroi, par rapport au centre du bâtiment.
const OUTSIDE: float = 0.8
## Cosinus au-dessous duquel la masse glisserait sur la tôle.
const FLATTEST: float = 0.6
## Demi-largeur du plat de la face qui frappe, sans son chanfrein, à l'échelle 1. Si elle arrive de biais, c'est son arête qui touche : recul maximal de son milieu.
const FACE_HALF: float = 0.024
const EDGE_GAP: float = 0.026
const FACE_POINTS: Array[Vector2] = [Vector2.ZERO, Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]
const PROBE: float = 0.12
const MISS: float = 0.002
const TRIES: int = 5
## Écart moyen au-delà duquel la masse ne ferait qu'accrocher un bord.
const HOLLOW: float = 0.085
## Écart toléré entre un poing et le manche.
const LOOSE: float = 0.004
## Un coup de biais, un coup trop bas ou trop haut, un dos plié : ce que cela coûte dans le choix, en cellules.
const SLANT_COST: float = 1.5
## Effleurer un bord se voit comme un coup dans le vide : la pleine tôle vaut un grand détour. Par mètre de vide moyen sous la face.
const HOLLOW_COST: float = 60.0
const HEIGHT_COST: float = 0.8
const BEST_HEIGHT: float = 0.42
const SHIFT_COST: float = 0.3
const STOOP_COST: float = 8.0
const TURN_COST: float = 0.2
## Images du coup où l'on vérifie que rien ne traverse : la chute, l'impact, le rebond.
const PHASES: Array[float] = [0.84, 0.9, 0.95, 0.98, 0.0, 0.05, 0.12, 0.25]
## Os vérifiés : de l'articulation du premier membre à celle du second.
const BONES: Array[Vector2i] = [
	Vector2i(FigureRig.Part.PELVIS, FigureRig.Part.TORSO), Vector2i(FigureRig.Part.TORSO, FigureRig.Part.HEAD),
	Vector2i(FigureRig.Part.ARM_L, FigureRig.Part.FOREARM_L), Vector2i(FigureRig.Part.FOREARM_L, FigureRig.Part.HAND_L),
	Vector2i(FigureRig.Part.ARM_R, FigureRig.Part.FOREARM_R), Vector2i(FigureRig.Part.FOREARM_R, FigureRig.Part.HAND_R),
	Vector2i(FigureRig.Part.ARM_L, FigureRig.Part.ARM_R), Vector2i(FigureRig.Part.SHIN_L, FigureRig.Part.SHIN_R),
	Vector2i(FigureRig.Part.THIGH_L, FigureRig.Part.SHIN_L), Vector2i(FigureRig.Part.SHIN_L, FigureRig.Part.FOOT_L),
	Vector2i(FigureRig.Part.THIGH_R, FigureRig.Part.SHIN_R), Vector2i(FigureRig.Part.SHIN_R, FigureRig.Part.FOOT_R),
]
## Points de la masse, dans son repère : bout et haut du manche, puis une arête de la tête, de l'arrière à la face avant moins ce que
## l'impact laisse entrer. Puis bout du pied et visage.
const HANDLE_END: Vector3 = Vector3(0.0, -0.12, 0.0)
const HANDLE_TOP: Vector3 = Vector3(0.0, 0.17, 0.0)
const HEAD_BACK: Vector3 = Vector3(-0.064, 0.2, 0.0)
const HEAD_FRONT: Vector3 = Vector3(0.044, 0.2, 0.0)
const HEAD_EDGES: Array[Vector3] = [Vector3(0.0, 0.03, 0.03), Vector3(0.0, 0.03, -0.03), Vector3(0.0, -0.03, 0.03), Vector3(0.0, -0.03, -0.03)]
const TOE: Vector3 = Vector3(0.068, -0.02, 0.0)
const FACE: Vector3 = Vector3(0.075, 0.05, 0.0)


class Strike:
	## D'où vient le coup, autour du bâtiment non tourné : 0 = sa droite, comme dans WorkStance. En radians.
	var angle: float
	## Point frappé, vu de là : vers la droite, hauteur, vers celui qui frappe. En mètres.
	var point: Vector3
	## Inclinaison du manche à l'impact.
	var lean: float
	var cost: float


# Élans déjà posés, communs à toutes les machines : [hauteur, inclinaison] -> segments à vérifier.
static var _sweeps: Dictionary[Vector2, PackedVector3Array] = {}
static var _strikes: Dictionary[StringName, Array] = {}
# Places déjà étudiées pour chaque type.
static var _done: Dictionary[StringName, int] = {}


## Coups possibles sur ce type de bâtiment : le meilleur de chaque angle et de chaque écart.
static func get_strikes(type_id: StringName, size: float) -> Array[Strike]:
	while not prepare(type_id, size):
		pass
	return _strikes[type_id]


## Étudie une place de plus, environ une milliseconde. À appeler à chaque image pendant que l'attaquant marche. Vrai quand tout est prêt.
static func prepare(type_id: StringName, size: float) -> bool:
	var done: int = _done.get(type_id, 0)
	var per_side: int = TURNS.size() * SHIFTS.size()
	if done == WorkStance.SIDES.size() * per_side:
		return true
	if done == 0:
		_strikes[type_id] = [] as Array[Strike]
	var turn: float = TURNS[done % per_side / SHIFTS.size()]
	var angle: float = WorkStance.SIDES[done / per_side] * PI / 2.0 + turn
	var strike: Strike = _find_strike(MachineShape.get_shape(type_id), angle, SHIFTS[done % SHIFTS.size()], size)
	if strike != null:
		strike.cost += absf(turn) * TURN_COST
		_strikes[type_id].append(strike)
	_done[type_id] = done + 1
	return false


static func _find_strike(shape: MachineShape, angle: float, shift: float, size: float) -> Strike:
	var frame: Basis = Basis(Vector3.UP, -angle)
	var choices: Array[Strike] = []
	for i: int in roundi((HIGHEST - LOWEST) / HEIGHT_STEP) + 1:
		var height: float = LOWEST + i * HEIGHT_STEP
		var wall: Dictionary = shape.find_surface(frame * Vector3(shift, height * size, OUTSIDE), frame * Vector3.FORWARD)
		if wall.is_empty() or wall.is_moving:
			continue
		var point: Vector3 = frame.inverse() * (wall.position as Vector3)
		var normal: Vector3 = frame.inverse() * (wall.normal as Vector3)
		for lean: float in LEANS:
			var way: Vector3 = Vector3(0.0, -sin(lean), -cos(lean))
			var flat: float = absf(normal.dot(way))
			if point.z < 0.0 or flat < FLATTEST:
				continue
			var strike: Strike = Strike.new()
			strike.angle = angle
			strike.point = point
			strike.lean = lean
			strike.cost = (1.0 - flat) * SLANT_COST + absf(height - BEST_HEIGHT) * HEIGHT_COST + absf(shift) * SHIFT_COST
			strike.cost += maxf(FigureClips.HIT_EASY_GRIP - FigureClips.get_hit_grip(height, lean).y, 0.0) * STOOP_COST
			choices.append(strike)
	choices.sort_custom(func(a: Strike, b: Strike) -> bool: return a.cost < b.cost)
	var best: Strike = null
	for strike: Strike in choices:
		if best != null and strike.cost >= best.cost:
			break
		var way: Vector3 = Vector3(0.0, -sin(strike.lean), -cos(strike.lean))
		strike.point = _touch(shape, frame, strike.point, way, size)
		if strike.point == Vector3.INF:
			continue
		strike.cost += _get_gaps(shape, frame, strike.point, way, size).y * HOLLOW_COST
		if (best == null or strike.cost < best.cost) and _is_clear(shape, frame, strike, size):
			best = strike
	return best


# Avance ou recule la masse jusqu'à ce que sa face, à plat ou par une arête, touche la tôle sans y entrer. INF si elle n'y arrive pas,
# ou si l'essentiel de la face est dans le vide.
static func _touch(shape: MachineShape, frame: Basis, point: Vector3, way: Vector3, size: float) -> Vector3:
	var contact: Vector3 = point
	for i: int in TRIES:
		var gaps: Vector2 = _get_gaps(shape, frame, contact, way, size)
		if absf(gaps.x) < MISS:
			return contact if gaps.y < HOLLOW else Vector3.INF
		contact.z += gaps.x / way.z
		if absf(contact.z - point.z) > EDGE_GAP * size / absf(way.z):
			return Vector3.INF
	return Vector3.INF


# De la face à la tôle, dans le sens du coup : plus petit écart (négatif si elle y entre), puis écart moyen.
static func _get_gaps(shape: MachineShape, frame: Basis, point: Vector3, way: Vector3, size: float) -> Vector2:
	var up: Vector3 = way.cross(Vector3.RIGHT)
	var total: float = 0.0
	var least: float = PROBE
	for spot: Vector2 in FACE_POINTS:
		var start: Vector3 = point + (Vector3.RIGHT * spot.x + up * spot.y) * FACE_HALF * size - way * PROBE
		var gap: float = minf(shape.get_distance(frame * start, frame * way) - PROBE, PROBE)
		least = minf(least, gap)
		total += gap
	return Vector2(least, total / FACE_POINTS.size())


static func _is_clear(shape: MachineShape, frame: Basis, strike: Strike, size: float) -> bool:
	var figure: Transform3D = get_figure(strike, size)
	var sweep: PackedVector3Array = _get_sweep(strike.point.y / size, strike.lean)
	if sweep.is_empty():
		return false
	for i: int in range(0, sweep.size(), 2):
		if shape.is_crossed(frame * (figure * sweep[i]), frame * (figure * sweep[i + 1])):
			return false
	return true


## Pose du personnage qui porte ce coup, dans le repère du coup. Il regarde vers -Z.
static func get_figure(strike: Strike, size: float) -> Transform3D:
	var turn: Basis = Basis(Vector3.UP, PI / 2.0).scaled(Vector3.ONE * size)
	var contact: Vector3 = FigureClips.get_hit_contact(strike.point.y / size, strike.lean)
	return Transform3D(turn, strike.point - turn * contact)


# Segments à vérifier pour cet élan. Vide si les bras sont trop courts.
static func _get_sweep(height: float, lean: float) -> PackedVector3Array:
	var key: Vector2 = Vector2(height, lean).snappedf(0.001)
	if _sweeps.has(key):
		return _sweeps[key]
	var segments: PackedVector3Array = []
	var parts: Array[Transform3D] = []
	parts.resize(FigureRig.PART_COUNT)
	for phase: float in PHASES:
		var pose: FigurePose = FigureClips.pose_hit(phase, height, lean)
		FigureRig.solve(pose, parts)
		if get_grip_gap(pose, parts) > LOOSE:
			_sweeps[key] = PackedVector3Array()
			return _sweeps[key]
		var hammer: Transform3D = parts[FigureRig.Part.TOOL_B]
		segments.append_array([hammer * HANDLE_END, hammer * HANDLE_TOP])
		for edge: Vector3 in HEAD_EDGES:
			segments.append_array([hammer * (HEAD_BACK + edge), hammer * (HEAD_FRONT + edge)])
		for bone: Vector2i in BONES:
			segments.append_array([parts[bone.x].origin, parts[bone.y].origin])
		for foot: int in [FigureRig.Part.FOOT_L, FigureRig.Part.FOOT_R]:
			segments.append_array([parts[foot].origin, parts[foot] * TOE])
		segments.append_array([parts[FigureRig.Part.HEAD].origin, parts[FigureRig.Part.HEAD] * FACE])
	_sweeps[key] = segments
	return segments


## Plus grand écart entre un poing et le manche qu'il doit tenir.
static func get_grip_gap(pose: FigurePose, parts: Array[Transform3D]) -> float:
	var hold: Vector2 = FigureRig.get_hold(1.0)
	var left: Vector3 = parts[FigureRig.Part.HAND_L] * Vector3(0.0, -hold.x, hold.y)
	var right: Vector3 = parts[FigureRig.Part.HAND_R] * Vector3(0.0, -hold.x, -hold.y)
	return maxf(left.distance_to(pose.hand_l), right.distance_to(pose.hand_r))
