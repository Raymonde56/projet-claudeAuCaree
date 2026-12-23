class_name FigureRig
extends RefCounted
## Membres des personnages et calcul d'une pose. Un membre : une articulation, une rotation. La peau plie entre deux membres.
## Le personnage regarde vers +X, sa droite est vers +Z. Mêmes numéros que assets/modeles/source/construire.py.

enum Part { PELVIS, TORSO, HEAD, ARM_L, FOREARM_L, ARM_R, FOREARM_R, THIGH_L, SHIN_L, THIGH_R, SHIN_R, FOOT_L, FOOT_R, TOOL_A, TOOL_B, TOOL_C }
enum RobotPart { BASE, TURRET, UPPER, FORE, CLAW }

const PART_COUNT: int = 16
## Articulations au repos, en mètres. Au poste, TOOL_A est le levier du pupitre et TOOL_B son pied.
const JOINTS: Array[Vector3] = [
	Vector3(0.0, 0.31, 0.0), Vector3(0.0, 0.335, 0.0), Vector3(0.0, 0.505, 0.0),
	Vector3(0.0, 0.475, -0.078), Vector3(0.0, 0.37, -0.078), Vector3(0.0, 0.475, 0.078), Vector3(0.0, 0.37, 0.078),
	Vector3(0.0, 0.3, -0.036), Vector3(0.0, 0.165, -0.036), Vector3(0.0, 0.3, 0.036), Vector3(0.0, 0.165, 0.036),
	Vector3(0.0, 0.03, -0.036), Vector3(0.0, 0.03, 0.036),
	Vector3(0.22, 0.16, 0.0), Vector3(0.22, 0.0, 0.0), Vector3(0.22, 0.32, 0.0),
]
const ROBOT_JOINTS: Array[Vector3] = [
	Vector3.ZERO, Vector3(0.0, 0.05, 0.0), Vector3(0.0, 0.18, 0.0), Vector3(-0.05, 0.4, 0.0), Vector3(0.16, 0.42, 0.0),
	Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO,
	Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO,
]
const UPPER_ARM: float = 0.105
## Du coude au creux du poing.
const FOREARM: float = 0.13
const THIGH: float = 0.135
const SHIN: float = 0.135
## Du sol au sommet du casque.
const HEIGHT: float = 0.65
const ANKLE_HEIGHT: float = 0.03
## Du poignet du robot au creux de sa pince.
const CLAW_LENGTH: float = 0.075
## Un membre n'est jamais tout à fait tendu : son coude ou son genou ne claque pas.
const MAX_STRETCH: float = 0.985


## Orientation à partir d'une inclinaison vers l'avant, d'une torsion vers la gauche et d'un penché vers la droite, en radians.
static func turn(lean: float, twist: float = 0.0, side: float = 0.0) -> Basis:
	return Basis(Vector3.UP, twist) * Basis(Vector3.BACK, -lean) * Basis(Vector3.RIGHT, side)


## Remplit `parts` (un Transform3D par membre) à partir de quelques réglages : bassin, dos, tête, pieds, mains, outils.
static func solve(pose: FigurePose, parts: Array[Transform3D]) -> void:
	var hips: Transform3D = Transform3D(pose.hips_turn, JOINTS[Part.PELVIS] + pose.hips)
	var torso: Transform3D = hips * Transform3D(pose.torso, JOINTS[Part.TORSO] - JOINTS[Part.PELVIS])
	parts[Part.PELVIS] = hips
	parts[Part.TORSO] = torso
	parts[Part.HEAD] = torso * Transform3D(pose.head, JOINTS[Part.HEAD] - JOINTS[Part.TORSO])
	var forward: Vector3 = hips.basis.x
	_solve_leg(parts, Part.THIGH_L, Part.FOOT_L, hips, pose.foot_l, pose.toe_l, forward)
	_solve_leg(parts, Part.THIGH_R, Part.FOOT_R, hips, pose.foot_r, pose.toe_r, forward)
	parts[Part.TOOL_A] = Transform3D(pose.tool_a_turn, pose.tool_a)
	parts[Part.TOOL_B] = Transform3D(pose.tool_b_turn, pose.tool_b)
	parts[Part.TOOL_C] = parts[Part.TOOL_A] * Transform3D(Basis(Vector3.RIGHT, pose.tool_c_close), JOINTS[Part.TOOL_C] - JOINTS[Part.TOOL_A])
	for side: int in 2:
		var arm: Part = Part.ARM_L if side == 0 else Part.ARM_R
		var shoulder: Vector3 = torso * (JOINTS[arm] - JOINTS[Part.TORSO])
		var hand: Vector3 = pose.hand_l if side == 0 else pose.hand_r
		if pose.hands_follow_torso:
			hand = torso * (hand - JOINTS[Part.TORSO])
		var outward: Vector3 = torso.basis.z * (-1.0 if side == 0 else 1.0)
		var elbow: Vector3 = (-torso.basis.x + outward * pose.elbows_out - torso.basis.y * 0.4).normalized()
		_solve_limb(parts, arm, shoulder, hand, UPPER_ARM, FOREARM, elbow, -1.0)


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
