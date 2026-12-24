class_name FigureRig
extends RefCounted
## Membres des personnages et calcul d'une pose. Un membre : une articulation, une rotation. La peau plie entre deux membres.
## Le personnage regarde vers +X, sa droite est vers +Z. Mêmes numéros que assets/modeles/source/construire.py.

enum Part { PELVIS, TORSO, HEAD, ARM_L, FOREARM_L, ARM_R, FOREARM_R, THIGH_L, SHIN_L, THIGH_R, SHIN_R, FOOT_L, FOOT_R, TOOL_A, TOOL_B, TOOL_C,
	HAND_L, FINGERS_L, TIPS_L, THUMB_L, THUMB_TIP_L, HAND_R, FINGERS_R, TIPS_R, THUMB_R, THUMB_TIP_R }
enum RobotPart { BASE, TURRET, UPPER, FORE, CLAW }

const PART_COUNT: int = 26
## Articulations au repos, en mètres. Au poste, TOOL_A est le levier du pupitre et TOOL_B son pied.
const JOINTS: Array[Vector3] = [
	Vector3(0.0, 0.31, 0.0), Vector3(0.0, 0.335, 0.0), Vector3(0.0, 0.505, 0.0),
	Vector3(0.0, 0.475, -0.072), Vector3(0.0, 0.37, -0.072), Vector3(0.0, 0.475, 0.072), Vector3(0.0, 0.37, 0.072),
	Vector3(0.0, 0.3, -0.036), Vector3(0.0, 0.165, -0.036), Vector3(0.0, 0.3, 0.036), Vector3(0.0, 0.165, 0.036),
	Vector3(0.0, 0.03, -0.036), Vector3(0.0, 0.03, 0.036),
	Vector3(0.22, 0.16, 0.0), Vector3(0.22, 0.0, 0.0), Vector3(0.22, 0.32, 0.0),
	Vector3(0.0, 0.275, -0.072), Vector3(0.0, 0.233, -0.070), Vector3(0.0, 0.219, -0.070), Vector3(0.012, 0.261, -0.068), Vector3(0.0214, 0.2497, -0.0650),
	Vector3(0.0, 0.275, 0.072), Vector3(0.0, 0.233, 0.070), Vector3(0.0, 0.219, 0.070), Vector3(0.012, 0.261, 0.068), Vector3(0.0214, 0.2497, 0.0650),
]
const ROBOT_JOINTS: Array[Vector3] = [
	Vector3.ZERO, Vector3(0.0, 0.05, 0.0), Vector3(0.0, 0.18, 0.0), Vector3(-0.05, 0.4, 0.0), Vector3(0.16, 0.42, 0.0),
	Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO,
	Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO,
	Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO,
	Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO,
]
## Dans les modèles, les bras sont écartés du corps, en radians : la manche ne se froisse ni bras ballants ni bras levés.
## Même valeur que SPREAD dans assets/modeles/source/humain.py.
const REST_SPREAD: float = deg_to_rad(40.0)
const UPPER_ARM: float = 0.105
## Du coude au poignet.
const FOREARM: float = 0.095
## Du poignet à l'axe de ce qui est tenu : vers les doigts, puis vers la paume.
const GRIP: Vector2 = Vector2(0.0340, 0.0188)
## Du poignet à la peau de la paume, pour une main ouverte posée sur quelque chose.
const PALM: float = 0.0115
## Dans un poing, un manche peut se tenir un peu en biais, en radians : le poignet se casse moins.
const GRIP_TILT: float = 0.35
## Poing fermé : pli de la base des doigts, puis de leur milieu.
const CURL: Vector2 = Vector2(1.05, 0.8)
## Pouce, dans le repère de la main (vers le pouce, vers les doigts, vers la paume) : tendu, puis refermé, phalange par phalange.
const THUMB_OPEN: Vector3 = Vector3(0.62, 0.75, 0.2)
const THUMB_SHUT: Array[Vector3] = [Vector3(0.36, 0.0, 0.95), Vector3(-0.15, 0.78, 0.74)]
## L'épaule monte avec le bras.
const SHRUG: float = 0.014
const ARM_PASSES: int = 6
const THIGH: float = 0.135
const SHIN: float = 0.135
## Du sol au sommet du casque.
const HEIGHT: float = 0.65
const ANKLE_HEIGHT: float = 0.03
## Du poignet du robot au creux de sa pince.
const CLAW_LENGTH: float = 0.075
## Un membre n'est jamais tout à fait tendu : son coude ou son genou ne claque pas.
const MAX_STRETCH: float = 0.985


## Orientation d'un membre dans le modèle, par rapport à un bras vertical.
static func get_rest_turn(part: int) -> Basis:
	if part in [Part.ARM_L, Part.FOREARM_L] or (part >= Part.HAND_L and part <= Part.THUMB_TIP_L):
		return Basis(Vector3.RIGHT, REST_SPREAD)
	if part in [Part.ARM_R, Part.FOREARM_R] or part >= Part.HAND_R:
		return Basis(Vector3.RIGHT, -REST_SPREAD)
	return Basis.IDENTITY


## Articulations telles qu'elles sont dans les modèles.
static func get_rest_joints() -> Array[Vector3]:
	var joints: Array[Vector3] = []
	for part: int in PART_COUNT:
		var turn_at_rest: Basis = get_rest_turn(part)
		var shoulder: Vector3 = JOINTS[Part.ARM_L if turn_at_rest.y.z > 0.0 else Part.ARM_R]
		joints.append(shoulder + turn_at_rest * (JOINTS[part] - shoulder))
	return joints


## Orientation à partir d'une inclinaison vers l'avant, d'une torsion vers la gauche et d'un penché vers la droite, en radians.
static func turn(lean: float, twist: float = 0.0, side: float = 0.0) -> Basis:
	return Basis(Vector3.UP, twist) * Basis(Vector3.BACK, -lean) * Basis(Vector3.RIGHT, side)


## Remplit `parts` (un Transform3D par membre) à partir de quelques réglages : bassin, dos, tête, pieds, mains, outils.
static func solve(pose: FigurePose, parts: Array[Transform3D]) -> void:
	var hips: Transform3D = Transform3D(pose.hips_turn, JOINTS[Part.PELVIS] + pose.hips)
	var torso: Transform3D = pose.get_torso()
	parts[Part.PELVIS] = hips
	parts[Part.TORSO] = torso
	parts[Part.HEAD] = pose.get_head()
	var forward: Vector3 = hips.basis.x
	_solve_leg(parts, Part.THIGH_L, Part.FOOT_L, hips, pose.foot_l, pose.toe_l, forward)
	_solve_leg(parts, Part.THIGH_R, Part.FOOT_R, hips, pose.foot_r, pose.toe_r, forward)
	parts[Part.TOOL_A] = Transform3D(pose.tool_a_turn, pose.tool_a)
	parts[Part.TOOL_B] = Transform3D(pose.tool_b_turn, pose.tool_b)
	parts[Part.TOOL_C] = pose.get_tool_c()
	for side: int in 2:
		_solve_arm(parts, pose, side, torso)


# L'avant-bras cherche le poignet, le poignet dépend de la prise, et la prise de l'avant-bras : quelques passes suffisent.
static func _solve_arm(parts: Array[Transform3D], pose: FigurePose, side: int, torso: Transform3D) -> void:
	var arm: Part = Part.ARM_L if side == 0 else Part.ARM_R
	var outward: float = -1.0 if side == 0 else 1.0
	var place: Vector3 = pose.hand_l if side == 0 else pose.hand_r
	var thumb: Vector3 = pose.thumb_l if side == 0 else pose.thumb_r
	var point: Vector3 = pose.point_l if side == 0 else pose.point_r
	var closed: float = pose.grip_l if side == 0 else pose.grip_r
	if pose.hands_follow_torso:
		place = torso * (place - JOINTS[Part.TORSO])
		thumb = torso.basis * thumb
		point = torso.basis * point
	thumb = thumb.normalized()
	var shoulder: Vector3 = torso * (JOINTS[arm] - JOINTS[Part.TORSO])
	shoulder += torso.basis.y * SHRUG * smoothstep(-0.2, 1.0, (place - shoulder).normalized().dot(torso.basis.y))
	var elbow: Vector3 = (-torso.basis.x * pose.elbows_back + torso.basis.z * outward * pose.elbows_out - torso.basis.y * 0.4).normalized()
	var forearm: Vector3 = (place - shoulder).normalized()
	var hand: Basis = Basis.IDENTITY
	var hold: Vector2 = get_hold(closed)
	for i: int in ARM_PASSES:
		var fingers: Vector3 = forearm if point.is_zero_approx() else point.normalized()
		if closed >= 1.0:
			fingers = _wrap(fingers, thumb)
		hand = _aim(-fingers, thumb)
		var wrist: Vector3 = place - fingers * hold.x + hand.z * outward * hold.y
		wrist = _solve_limb(parts, arm, shoulder, wrist, UPPER_ARM, FOREARM, elbow, -1.0)
		var way: Vector3 = (wrist - parts[arm + 1].origin).normalized()
		forearm = way if i == 0 else (forearm + way).normalized()
	# L'avant-bras prend la moitié de la torsion : la manche ne s'étrangle ni au coude ni au poignet.
	var lower: Basis = parts[arm + 1].basis
	var across: Vector3 = hand.x - lower.y * hand.x.dot(lower.y)
	parts[arm + 1].basis = Basis(lower.y, 0.5 * lower.x.signed_angle_to(across, lower.y)) * lower
	_close_hand(parts, side, Transform3D(hand, parts[arm + 1] * Vector3(0.0, -FOREARM, 0.0)), closed)


## Du poignet au point que vise la main : vers les doigts, puis vers la paume. Axe du manche pour un poing, peau de la paume sinon.
static func get_hold(closed: float) -> Vector2:
	return Vector2(GRIP.x, lerpf(PALM, GRIP.y, clampf(closed, 0.0, 1.0)))


# Direction des doigts autour d'un manche : en travers, au plus près de l'avant-bras.
static func _wrap(forearm: Vector3, bar: Vector3) -> Vector3:
	var across: Vector3 = (forearm - bar * forearm.dot(bar)).normalized()
	var tilt: float = clampf(asin(clampf(forearm.dot(bar), -1.0, 1.0)), -GRIP_TILT, GRIP_TILT)
	return across * cos(tilt) + bar * sin(tilt)


# `closed` : 0 = main plate, 0,35 = au repos, 1 = poing serré sur un manche.
static func _close_hand(parts: Array[Transform3D], side: int, hand: Transform3D, closed: float) -> void:
	var first: int = Part.HAND_L if side == 0 else Part.HAND_R
	var palm: float = 1.0 if side == 0 else -1.0
	parts[first] = hand
	var fingers: Transform3D = hand * Transform3D(Basis(Vector3.RIGHT, -palm * CURL.x * closed), JOINTS[first + 1] - JOINTS[first])
	parts[first + 1] = fingers
	parts[first + 2] = fingers * Transform3D(Basis(Vector3.RIGHT, -palm * CURL.y * closed), JOINTS[first + 2] - JOINTS[first + 1])
	var open: Vector3 = _in_hand(THUMB_OPEN, palm)
	var turns: Array[Quaternion] = []
	for shut: Vector3 in THUMB_SHUT:
		turns.append(Quaternion.IDENTITY.slerp(Quaternion(open, _in_hand(shut, palm)), minf(closed, 1.0)))
	var thumb: Transform3D = hand * Transform3D(Basis(turns[0]), JOINTS[first + 3] - JOINTS[first])
	parts[first + 3] = thumb
	parts[first + 4] = Transform3D(hand.basis * Basis(turns[1]), thumb * (JOINTS[first + 4] - JOINTS[first + 3]))


static func _in_hand(way: Vector3, palm: float) -> Vector3:
	return Vector3(way.x, -way.y, way.z * palm).normalized()


static func _solve_leg(parts: Array[Transform3D], thigh: Part, foot: Part, hips: Transform3D, place: Vector3, toe: float, forward: Vector3) -> void:
	var hip: Vector3 = hips * (JOINTS[thigh] - JOINTS[Part.PELVIS])
	var ankle: Vector3 = _solve_limb(parts, thigh, hip, place, THIGH, SHIN, forward, 1.0)
	parts[foot] = Transform3D(Basis(Vector3.UP, atan2(-forward.z, forward.x)) * turn(toe), ankle)


# Deux os vers une cible. `bend` : côté où sort l'articulation. `front` : 1 si elle sort vers l'avant du membre, -1 vers l'arrière.
static func _solve_limb(parts: Array[Transform3D], first: Part, start: Vector3, target: Vector3, upper: float, lower: float, bend: Vector3, front: float) -> Vector3:
	var reach: Vector3 = target - start
	var distance: float = clampf(reach.length(), 0.02, (upper + lower) * MAX_STRETCH)
	var direction: Vector3 = reach.normalized()
	var side: Vector3 = (bend - direction * bend.dot(direction)).normalized()
	var along: float = (upper * upper - lower * lower + distance * distance) / (2.0 * distance)
	var middle: Vector3 = start + direction * along + side * sqrt(maxf(upper * upper - along * along, 0.0))
	var end: Vector3 = start + direction * distance
	parts[first] = Transform3D(_aim(start - middle, side * front), start)
	parts[first + 1] = Transform3D(_aim(middle - end, side * front), middle)
	return end


## Orientation dont l'axe Y suit `up`, et l'axe X se rapproche de `front`.
static func _aim(up: Vector3, front: Vector3) -> Basis:
	var y: Vector3 = up.normalized()
	var x: Vector3 = (front - y * front.dot(y)).normalized()
	return Basis(x, y, x.cross(y))


## Bras du robot. `grip` : creux de la pince, dans le plan de la tourelle. `claw` : direction de la pince, 0 = vers le bas,
## positif = vers l'avant, en radians.
static func solve_robot(yaw: float, grip: Vector2, claw: float, parts: Array[Transform3D]) -> void:
	parts[RobotPart.BASE] = Transform3D.IDENTITY
	parts[RobotPart.TURRET] = Transform3D(Basis(Vector3.UP, yaw), ROBOT_JOINTS[RobotPart.TURRET])
	var shoulder: Vector2 = _flat(RobotPart.UPPER)
	var upper: Vector2 = _flat(RobotPart.FORE) - shoulder
	var lower: Vector2 = _flat(RobotPart.CLAW) - _flat(RobotPart.FORE)
	var reach: Vector2 = grip - Vector2(sin(claw), -cos(claw)) * CLAW_LENGTH - shoulder
	var distance: float = clampf(reach.length(), 0.05, (upper.length() + lower.length()) * MAX_STRETCH)
	# Le coude reste toujours en haut et en arrière.
	var bend: float = acos(clampf((upper.length_squared() + distance * distance - lower.length_squared())
			/ (2.0 * upper.length() * distance), -1.0, 1.0))
	var elbow: Vector2 = shoulder + reach.normalized().rotated(bend) * upper.length()
	var wrist: Vector2 = shoulder + reach.normalized() * distance
	var frame: Transform3D = Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO)
	var angles: Array[float] = [upper.angle_to(elbow - shoulder), lower.angle_to(wrist - elbow), claw]
	var places: Array[Vector2] = [shoulder, elbow, wrist]
	for i: int in angles.size():
		parts[RobotPart.UPPER + i] = frame * Transform3D(Basis(Vector3.BACK, angles[i]), Vector3(places[i].x, places[i].y, 0.0))


static func _flat(part: RobotPart) -> Vector2:
	return Vector2(ROBOT_JOINTS[part].x, ROBOT_JOINTS[part].y)
