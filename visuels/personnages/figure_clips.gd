class_name FigureClips
extends RefCounted
## Tous les mouvements des personnages, écrits en poses clés. `phase` va de 0 à 1 et boucle.

enum Clip {
	WORK, WAIT, WORRY, TRUDGE,
	SNEAK, SNEAK_HAMMER, CUT, HIT, FLEE,
	STRIDE, REPAIR,
	ROBOT_WORK, ROBOT_WAIT, ROBOT_OFF,
	WALK, PULL,
}

## Durée d'une boucle, en secondes de jeu, à vitesse normale. Les marches n'y sont pas : elles suivent la distance.
const SECONDS: Dictionary[Clip, float] = {
	Clip.WORK: 5.6, Clip.WAIT: 9.0, Clip.WORRY: 6.0, Clip.CUT: 1.5, Clip.HIT: 0.8, Clip.REPAIR: 3.0,
	Clip.ROBOT_WORK: 4.0, Clip.ROBOT_WAIT: 8.0, Clip.ROBOT_OFF: 8.0,
}
## Marche -> [pose du pied devant, départ derrière, part du cycle où il touche le sol, hauteur du pied, inclinaison du dos,
## rebond, flexion des genoux].
const GAITS: Dictionary[Clip, Array] = {
	Clip.TRUDGE: [0.09, -0.10, 0.62, 0.028, 0.16, 0.005, 0.016],
	Clip.STRIDE: [0.112, -0.14, 0.54, 0.035, 0.05, 0.011, 0.016],
	Clip.WALK: [0.105, -0.125, 0.57, 0.034, 0.05, 0.009, 0.014],
	Clip.PULL: [0.09, -0.12, 0.62, 0.03, 0.3, 0.004, 0.02],
	Clip.SNEAK: [0.13, -0.17, 0.4, 0.05, 0.5, 0.01, 0.055],
	Clip.SNEAK_HAMMER: [0.13, -0.17, 0.4, 0.05, 0.34, 0.01, 0.045],
	Clip.FLEE: [0.12, -0.18, 0.26, 0.09, 0.36, 0.02, 0.035],
}
## Du bout de la cheville au point où le pied roule : talon, puis pointe.
const HEEL: Vector2 = Vector2(-0.031, -0.03)
const BALL: Vector2 = Vector2(0.066, -0.03)
const HAMMER_GRIP: float = 0.095
## Pince fermée : milieu d'un manche et direction de ce manche vers le pivot, depuis l'articulation TOOL_A. z change de signe d'un
## manche à l'autre. Formes dans cutter(), assets/modeles/source/construire.py.
const HANDLE: Vector3 = Vector3(0.0, 0.005, 0.0305)
const HANDLE_WAY: Vector3 = Vector3(0.0, 0.09, -0.003)
const CUTTER_PIVOT: Vector3 = Vector3(0.0, 0.16, 0.0)
## Du pivot au milieu du câble pris entre les lames.
const CUTTER_JAW: float = 0.046
## Moitié de l'ouverture, en radians : les deux tranchants touchent le câble, puis y entrent.
const JAW_TOUCH: float = 0.28
const JAW_BITE: float = 0.17
## Avant de couper, la pince monte grande ouverte dans son axe : ouverture, recul de départ, durée en secondes.
const JAW_WIDE: float = 0.42
const REACH_BACK: float = 0.085
const REACH_SECONDS: float = 0.7
## Les manches sont l'un au-dessus de l'autre : les lames se ferment en travers du câble.
const CUTTER_ROLL: float = deg_to_rad(78.0)
## Du milieu de la barre du levier au milieu de chaque main.
const BAR_HAND: float = 0.041
const LEVER_LENGTH: float = 0.2
## Hauteur du câble dans le geste d'exemple, et hauteurs que la pince atteint, à l'échelle 1.
const CUT_HEIGHT: float = 0.58
const CUT_LOWEST: float = 0.4
const CUT_HIGHEST: float = 0.67
## Pentes que les bras peuvent suivre, vers la gauche puis vers la droite du personnage.
const CUT_SLOPES: Vector2 = Vector2(-0.2, 0.5)
## Inclinaison de la pince vers l'avant selon la hauteur du câble (x) : couchée pour un câble bas, plus droite à partir de y.
const CUT_LEANS: Array[Vector2] = [Vector2(0.4, 1.1), Vector2(0.58, 0.4)]
## Du corps au câble, à l'échelle 1.
const CUT_REACH: float = 0.25
## Coup de masse d'exemple : hauteur du point frappé, à l'échelle 1, et inclinaison du manche à l'impact. Le vrai coup vient de HammerStrikes.
const HIT_HEIGHT: float = 0.36
const HIT_LEAN: float = 1.0
## À l'impact, les poings restent à cette distance du corps. La face de la masse, depuis les poings : vers l'avant, puis le long du manche.
const HIT_GRIP: Vector3 = Vector3(0.155, 0.0, 0.015)
const HAMMER_FACE: Vector3 = Vector3(0.064, 0.2, 0.0)
## Hauteur des poings au-dessous de laquelle il doit se baisser.
const HIT_EASY_GRIP: float = 0.3
## Manche armé derrière l'épaule.
const HAMMER_BACK: float = -1.1

## Brancards d'une charrette tirée : poing droit, à l'échelle 1. Même mesure que family_cart(), assets/modeles/source/verriers.py.
const CART_GRIP: Vector3 = Vector3(-0.055, 0.285, 0.1)

## Pointe du tournevis pendant le travail, à l'échelle 1, et sa distance à la prise.
const SCREW_TIP: Vector3 = Vector3(0.281, 0.2, -0.05)
const SCREWDRIVER: float = 0.105


## Distance parcourue en une boucle de marche, à l'échelle 1 : le pied posé ne glisse pas.
static func get_stride(clip: Clip) -> float:
	return (GAITS[clip][0] - GAITS[clip][1]) / GAITS[clip][2]


static func is_robot(clip: Clip) -> bool:
	return clip in [Clip.ROBOT_WORK, Clip.ROBOT_WAIT, Clip.ROBOT_OFF]


static func is_gait(clip: Clip) -> bool:
	return GAITS.has(clip)


## Angle du levier : positif = poussé vers la machine. Le robot et le pupitre suivent la même courbe.
static func _set_lever(parts: Array[Transform3D], angle: float) -> Vector2:
	var pivot: Vector3 = FigureRig.JOINTS[FigureRig.Part.TOOL_A]
	parts[FigureRig.Part.TOOL_A] = Transform3D(FigureRig.turn(angle), pivot)
	parts[FigureRig.Part.TOOL_B] = Transform3D(Basis.IDENTITY, FigureRig.JOINTS[FigureRig.Part.TOOL_B])
	return Vector2(pivot.x + sin(angle) * LEVER_LENGTH, pivot.y + cos(angle) * LEVER_LENGTH)


static func pose_robot(clip: Clip, phase: float, parts: Array[Transform3D]) -> void:
	match clip:
		Clip.ROBOT_WORK:
			# Le levier de l'ouvrier, sans effort ni fatigue : départs et arrêts nets, puis immobilité parfaite.
			var push: float = _key(phase, [[0.0, 1.0], [0.08, 1.0], [0.2, 0.0], [0.25, 0.0], [0.37, 1.0], [0.41, 1.0], [0.53, 0.0], [0.58, 0.0], [0.7, 1.0]], 4.0)
			var grip: Vector2 = _set_lever(parts, lerpf(-0.6, 0.2, push))
			FigureRig.solve_robot(0.0, grip, lerpf(0.1, 0.35, push), parts)
		Clip.ROBOT_WAIT:
			# Lâche le levier et se replie. Un seul geste par boucle : il vérifie, puis se fige.
			_set_lever(parts, 0.2)
			var look: float = _key(phase, [[0.0, 0.0], [0.6, 0.0], [0.65, 0.55], [0.78, 0.55], [0.83, 0.0]], 4.0)
			FigureRig.solve_robot(look, Vector2(0.13, 0.41), 0.5, parts)
		_:
			_set_lever(parts, 0.2)
			var sway: float = 0.002 * sin(phase * TAU)
			FigureRig.solve_robot(0.95, Vector2(0.125 + sway, 0.12), -0.35, parts)


static func pose_human(clip: Clip, phase: float) -> FigurePose:
	match clip:
		Clip.WORK:
			return _work(phase)
		Clip.WAIT:
			return _wait(phase)
		Clip.WORRY:
			return _worry(phase)
		Clip.CUT:
			return pose_cut(phase, CUT_HEIGHT, 0.0)
		Clip.HIT:
			return pose_hit(phase, HIT_HEIGHT, HIT_LEAN)
		Clip.REPAIR:
			return _repair(phase)
	return _walk(clip, phase)


# --- Ouvrier ---

# Deux tractions du levier de tout le poids du corps, puis le front essuyé du revers de la main.
static func _work(phase: float) -> FigurePose:
	var pose: FigurePose = FigurePose.new()
	# 1 : levier poussé contre la machine, 0 : tiré à soi. Il résiste, puis cède.
	var push: float = _key(phase, [[0.0, 1.0], [0.05, 1.0], [0.18, 0.0], [0.24, 0.0], [0.34, 1.0], [0.39, 1.0], [0.52, 0.0], [0.58, 0.0], [0.68, 1.0]])
	# Le corps part avant les bras et dépasse un peu.
	var lag: float = _key(phase, [[0.0, 1.0], [0.04, 1.05], [0.17, 0.0], [0.22, -0.06], [0.335, 1.0], [0.38, 1.05], [0.51, 0.0], [0.56, -0.06], [0.675, 1.0]])
	var wipe: float = _key(phase, [[0.0, 0.0], [0.7, 0.0], [0.78, 1.0], [0.89, 1.0], [0.97, 0.0]])
	var rub: float = wipe * sin(phase * TAU * 9.0)
	pose.tool_a_turn = FigureRig.turn(lerpf(lerpf(-0.6, 0.1, push), -0.3, wipe))
	pose.tool_a_scale = 1.0
	pose.tool_b_scale = 1.0
	var grip: Vector3 = pose.tool_a + pose.tool_a_turn.y * LEVER_LENGTH
	pose.hips = Vector3(lerpf(-0.049, 0.005, lag), lerpf(-0.045, -0.024, lag), 0.0)
	pose.hips_turn = FigureRig.turn(lerpf(-0.06, 0.08, lag), 0.1 * (1.0 - wipe))
	pose.torso = FigureRig.turn(lerpf(-0.1, 0.32, lag) * (1.0 - wipe) - 0.02 * wipe, -0.18 * wipe)
	pose.head = FigureRig.turn(lerpf(0.24, -0.12, lag) * (1.0 - wipe) - 0.05 * wipe, 0.2 * wipe)
	pose.foot_l = Vector3(0.055, FigureRig.ANKLE_HEIGHT, -0.05)
	pose.foot_r = Vector3(-0.095, FigureRig.ANKLE_HEIGHT, 0.052)
	pose.hands_follow_torso = false
	pose.hand_l = grip + Vector3(0.0, 0.0, -BAR_HAND)
	pose.thumb_l = Vector3.BACK
	pose.grip_l = 1.0
	# La main droite s'ouvre, contourne la barre, et passe le poignet sur le front, sous la visière.
	var brow: Vector3 = pose.get_head() * (Vector3(0.076, 0.561, 0.020 + 0.012 * rub) - FigureRig.JOINTS[FigureRig.Part.HEAD])
	pose.hand_r = (grip + Vector3(0.0, 0.0, BAR_HAND)).lerp(brow, wipe) + Vector3(0.02, 0.0, 0.085) * _bump(wipe)
	pose.thumb_r = Vector3.FORWARD.slerp(Vector3(-0.98, 0.17, 0.0), wipe)
	pose.grip_r = lerpf(1.0, 0.3, smoothstep(0.0, 0.25, wipe))
	pose.point_r = (pose.hand_r - (pose.get_torso() * Vector3(0.0, 0.1, 0.13))).normalized().slerp(pose.get_head().basis * Vector3(0.12, 0.05, -0.99), wipe)
	pose.elbows_out = lerpf(0.55, 1.0, wipe)
	pose.elbows_back = lerpf(1.0, -0.7, wipe)
	return pose


# Une main sur le levier, le poids passe d'une jambe à l'autre, il regarde ailleurs.
static func _wait(phase: float) -> FigurePose:
	var pose: FigurePose = FigurePose.new()
	var sway: float = _key(phase, [[0.0, -1.0], [0.38, -1.0], [0.5, 1.0], [0.88, 1.0]])
	var look: float = _key(phase, [[0.0, 0.0], [0.1, 0.0], [0.17, 0.85], [0.34, 0.85], [0.42, 0.0], [0.56, -0.7], [0.72, -0.7], [0.8, 0.0]])
	var breath: float = sin(phase * TAU * 3.0)
	pose.tool_a_turn = FigureRig.turn(-0.3)
	pose.tool_a_scale = 1.0
	pose.tool_b_scale = 1.0
	pose.hips = Vector3(0.0, -0.008, 0.018 * sway)
	pose.hips_turn = FigureRig.turn(0.0, -0.08, -0.05 * sway)
	pose.torso = FigureRig.turn(0.03 + 0.01 * breath, 0.14 * look, 0.08 * sway)
	pose.head = FigureRig.turn(0.05, 0.75 * look, -0.05 * sway)
	pose.foot_l = Vector3(0.025, FigureRig.ANKLE_HEIGHT, -0.052)
	pose.foot_r = Vector3(-0.03, FigureRig.ANKLE_HEIGHT, 0.056)
	pose.hands_follow_torso = false
	pose.hand_l = pose.tool_a + pose.tool_a_turn.y * LEVER_LENGTH + Vector3(0.0, 0.0, -BAR_HAND)
	pose.thumb_l = Vector3.BACK
	pose.grip_l = 1.0
	# L'autre main posée sur la hanche, doigts devant : la silhouette de l'attente.
	var hips: Transform3D = Transform3D(pose.hips_turn, FigureRig.JOINTS[FigureRig.Part.PELVIS] + pose.hips)
	pose.hand_r = hips * Vector3(0.006, 0.026, 0.07)
	pose.thumb_r = hips.basis * Vector3(0.5, 0.85, 0.15)
	pose.point_r = hips.basis * Vector3(0.83, -0.5, -0.25)
	pose.grip_r = 0.3
	pose.elbows_out = 1.7
	return pose


# Il lâche le levier, recule, les mains sur le casque, et cherche d'où vient le danger.
static func _worry(phase: float) -> FigurePose:
	var pose: FigurePose = FigurePose.new()
	var look: float = _key(phase, [[0.0, -1.0], [0.16, -1.0], [0.24, 1.0], [0.44, 1.0], [0.5, 0.15], [0.62, 0.15], [0.68, -1.0]], 3.0)
	var shift: float = _key(phase, [[0.0, -1.0], [0.18, -1.0], [0.27, 1.0], [0.6, 1.0], [0.72, -1.0]])
	var clutch: float = _key(phase, [[0.0, 1.0], [0.42, 1.0], [0.52, 0.0], [0.86, 0.0], [0.95, 1.0]])
	var shake: float = sin(phase * TAU * 24.0) * 0.002
	pose.tool_a_scale = 1.0
	pose.tool_a_turn = FigureRig.turn(0.2)
	pose.tool_b_scale = 1.0
	pose.hips = Vector3(-0.045, -0.03, 0.016 * shift)
	pose.hips_turn = FigureRig.turn(0.0, 0.22 * look)
	pose.torso = FigureRig.turn(0.12, 0.3 * look, 0.05 * shift)
	pose.head = FigureRig.turn(-0.04, 0.5 * look)
	pose.foot_l = Vector3(-0.02, FigureRig.ANKLE_HEIGHT, -0.058)
	pose.foot_r = Vector3(-0.08, FigureRig.ANKLE_HEIGHT, 0.058)
	# Mains à plat sur le casque, puis un poing serré dans l'autre main. Elles passent au large du visage.
	var around: float = _bump(clutch)
	var head: Transform3D = pose.get_head()
	var torso: Transform3D = pose.get_torso()
	pose.hands_follow_torso = false
	for side: float in [-1.0, 1.0]:
		var dome: Vector3 = head * (Vector3(0.004 + shake * side, 0.603, 0.0455 * side) - FigureRig.JOINTS[FigureRig.Part.HEAD])
		var chest: Vector3 = torso * ((Vector3(0.112, 0.402, 0.004) if side < 0.0 else Vector3(0.094, 0.40, 0.006)) - FigureRig.JOINTS[FigureRig.Part.TORSO])
		var place: Vector3 = chest.lerp(dome, clutch) + torso.basis * Vector3(0.05, 0.0, 0.085 * side) * around
		var thumb: Vector3 = (torso.basis * Vector3(0.1, 1.0, 0.0)).slerp(head.basis * Vector3(-0.95, -0.3, 0.0), clutch)
		var point: Vector3 = (torso.basis * Vector3(0.4, 0.05, -0.9 * side)).slerp(head.basis * Vector3(0.25, 0.88, -0.4 * side), clutch)
		if side < 0.0:
			pose.hand_l = place
			pose.thumb_l = thumb
			pose.point_l = point
			pose.grip_l = lerpf(0.62, 0.45, clutch)
		else:
			pose.hand_r = place
			pose.thumb_r = thumb
			pose.point_r = point
			pose.grip_r = lerpf(0.95, 0.45, clutch)
	pose.elbows_out = lerpf(0.7, 2.2, clutch)
	return pose


# --- Habitants ---

## À côté du câble, pince tendue : deux morsures par boucle, de plus en plus fortes. Le câble passe à CUT_REACH devant lui, à cette
## hauteur ; `slope` : sa pente en radians, positive s'il monte vers la droite du personnage.
static func pose_cut(phase: float, height: float, slope: float) -> FigurePose:
	return _cut(phase, height, slope, 0.0, 0.0)


## Le geste qui précède la coupe : les lames ouvertes passent de part et d'autre du câble, puis se posent dessus.
static func pose_reach(phase: float, height: float, slope: float) -> FigurePose:
	var back: float = REACH_BACK * (1.0 - smoothstep(0.35, 0.75, phase))
	return _cut(0.0, height, slope, back, (JAW_WIDE - JAW_TOUCH) * (1.0 - smoothstep(0.5, 0.85, phase)))


# `back` : recul de la pince dans son axe. `wide` : ouverture en plus.
static func _cut(phase: float, height: float, slope: float, back: float, wide: float) -> FigurePose:
	var pose: FigurePose = FigurePose.new()
	var bite: float = _key(phase, [[0.0, 0.0], [0.12, 0.0], [0.3, 1.0], [0.42, 1.0], [0.5, 0.0], [0.58, 0.0], [0.72, 1.0], [0.9, 1.0]])
	var strain: float = bite * sin(phase * TAU * 14.0) * 0.003
	# Il se baisse pour engager la pince par-dessous, et se redresse avec elle.
	pose.hips = Vector3(-0.012, -0.014 - 0.018 * bite - 0.55 * back, 0.0)
	# Épaules de biais : le poing du haut passe à côté du visage. La tête reste tournée vers les lames.
	pose.torso = FigureRig.turn(0.06 + 0.05 * bite, 0.8)
	pose.head = FigureRig.turn(-0.14 - 0.06 * bite, -0.64)
	pose.foot_l = Vector3(0.055, FigureRig.ANKLE_HEIGHT, -0.056)
	pose.foot_r = Vector3(-0.075, FigureRig.ANKLE_HEIGHT, 0.058)
	# Les mâchoires restent sur le câble ; plus il est haut, plus la pince se redresse.
	var lean: float = clampf(remap(height, CUT_LEANS[0].x, CUT_LEANS[1].x, CUT_LEANS[0].y, CUT_LEANS[1].y), CUT_LEANS[1].y, CUT_LEANS[0].y)
	# Le plan des lames reste d'équerre avec le câble, même en pente.
	var frame: Basis = Basis(Vector3.RIGHT, -slope) * FigureRig.turn(lean)
	var pivot: Vector3 = Vector3(CUT_REACH, height + strain, 0.0) - frame.y * CUTTER_JAW
	_open_cutter(pose, pivot - frame.y * back, frame, lerpf(JAW_TOUCH, JAW_BITE, bite) + wide)
	_hold_cutter(pose)
	pose.elbows_out = 0.8
	pose.elbows_back = 0.2
	return pose


## Point touché par la face de la masse, depuis les pieds et à l'échelle 1.
static func get_hit_contact(height: float, lean: float) -> Vector3:
	return Vector3(HIT_GRIP.x + (FigureRig.turn(lean) * HAMMER_FACE).x, height, HIT_GRIP.z)


## Poing du haut à l'impact.
static func get_hit_grip(height: float, lean: float) -> Vector3:
	return get_hit_contact(height, lean) - FigureRig.turn(lean) * HAMMER_FACE


## Coup de masse sur un point à cette hauteur ; `lean` : inclinaison du manche à l'impact. L'impact tombe sur la phase 0, avec les
## étincelles de MachineEffects.
static func pose_hit(phase: float, height: float, lean: float) -> FigurePose:
	var pose: FigurePose = FigurePose.new()
	# 1 : la masse touche la tôle, -1.1 : armée derrière l'épaule. Elle rebondit, remonte, puis tombe.
	var swing: float = _key(phase, [[0.0, 1.0], [0.1, 0.72], [0.5, -0.8], [0.72, -1.1]], 0.0)
	var weight: float = _key(phase, [[0.0, 1.0], [0.12, 0.9], [0.55, -0.35], [0.8, -0.5]])
	var grip: Vector3 = get_hit_grip(height, lean)
	# Pour un point bas, il plie les genoux et se penche avec la masse : les poings gardent le manche.
	var stoop: float = maxf(HIT_EASY_GRIP - grip.y, 0.0) * maxf(weight, 0.0)
	pose.hips = Vector3(0.022 * weight - 0.2 * stoop, -0.035 - 0.02 * maxf(weight, 0.0) - 0.5 * stoop, 0.0)
	pose.hips_turn = FigureRig.turn(0.0, 0.2 * weight)
	pose.torso = FigureRig.turn(0.06 + 0.3 * weight + 2.0 * stoop, 0.24 * weight)
	pose.head = FigureRig.turn(-0.06 - 0.16 * weight, -0.34 * weight)
	pose.foot_l = Vector3(0.075, FigureRig.ANKLE_HEIGHT, -0.055)
	pose.foot_r = Vector3(-0.115, FigureRig.ANKLE_HEIGHT, 0.058)
	var lift: float = clampf(inverse_lerp(1.0, -1.1, swing), 0.0, 1.0)
	pose.tool_b = grip.lerp(Vector3(0.055, 0.585, 0.055), lift) + Vector3(0.05, 0.02, 0.0) * _bump(lift)
	pose.tool_b_turn = FigureRig.turn(lerpf(lean, HAMMER_BACK, lift))
	pose.tool_b_scale = 1.0
	_hold_hammer(pose)
	return pose


static func _hold_hammer(pose: FigurePose) -> void:
	pose.hands_follow_torso = false
	pose.hand_l = pose.tool_b - pose.tool_b_turn.y * HAMMER_GRIP
	pose.hand_r = pose.tool_b
	pose.thumb_l = pose.tool_b_turn.y
	pose.thumb_r = pose.tool_b_turn.y
	pose.grip_l = 1.0
	pose.grip_r = 1.0
	pose.elbows_out = 0.9


# Pose la pince par son pivot. `frame` : son axe Y va du pivot vers les lames. Les deux moitiés s'écartent autant.
static func _open_cutter(pose: FigurePose, pivot: Vector3, frame: Basis, half_opening: float) -> void:
	pose.tool_a_turn = frame * Basis(Vector3.UP, CUTTER_ROLL) * Basis(Vector3.RIGHT, half_opening)
	pose.tool_a = pivot - pose.tool_a_turn * CUTTER_PIVOT
	pose.tool_a_scale = 1.0
	pose.tool_c_close = -2.0 * half_opening


# Une main par manche de la pince, pouces vers les lames.
static func _hold_cutter(pose: FigurePose) -> void:
	var lower: Transform3D = pose.get_tool_c()
	pose.hands_follow_torso = false
	pose.hand_l = pose.tool_a + pose.tool_a_turn * Vector3(HANDLE.x, HANDLE.y, -HANDLE.z)
	pose.hand_r = lower * (HANDLE - CUTTER_PIVOT)
	pose.thumb_l = pose.tool_a_turn * Vector3(HANDLE_WAY.x, HANDLE_WAY.y, -HANDLE_WAY.z)
	pose.thumb_r = lower.basis * HANDLE_WAY
	pose.grip_l = 1.0
	pose.grip_r = 1.0


# Un genou à terre devant le noyau, il dévisse, s'arrête, écoute.
static func _repair(phase: float) -> FigurePose:
	var pose: FigurePose = FigurePose.new()
	var twist: float = _key(phase, [[0.0, 0.0], [0.14, 1.0], [0.18, 1.0], [0.24, 0.0], [0.38, 1.0], [0.42, 1.0], [0.48, 0.0], [0.62, 1.0]])
	var listen: float = _key(phase, [[0.0, 0.0], [0.66, 0.0], [0.74, 1.0], [0.9, 1.0]])
	pose.hips = Vector3(-0.02, -0.135, 0.0)
	pose.torso = FigureRig.turn(0.6 - 0.04 * listen, 0.1 * twist)
	pose.head = FigureRig.turn(0.0, 0.9 * listen)
	pose.foot_l = Vector3(0.095, FigureRig.ANKLE_HEIGHT, -0.05)
	pose.foot_r = Vector3(-0.15, 0.079, 0.042)
	pose.toe_r = 1.0
	pose.hands_follow_torso = false
	# Coude haut sur le côté : le tournevis est droit dans la vis, et tourne avec le poing : la main ne glisse pas dessus.
	var roll: float = lerpf(0.795, 1.495, twist)
	pose.tool_b = SCREW_TIP - Vector3(SCREWDRIVER, 0.0, 0.0)
	pose.tool_b_turn = FigureRig.turn(PI / 2.0) * Basis(Vector3.UP, roll)
	pose.tool_b_scale = 1.0
	pose.hand_r = pose.tool_b
	pose.thumb_r = pose.tool_b_turn.y
	pose.point_r = pose.tool_b_turn.x
	pose.grip_r = 1.0
	# L'autre main posée sur le genou.
	pose.hand_l = Vector3(0.108, 0.192, -0.038)
	pose.thumb_l = Vector3(0.1, 0.0, 1.0)
	pose.point_l = Vector3(0.93, -0.3, 0.0)
	pose.grip_l = 0.5
	pose.elbows_out = 1.89
	pose.elbows_back = 1.45
	# La sacoche posée à côté de lui.
	pose.tool_a = Vector3(0.03, 0.121, 0.15)
	pose.tool_a_scale = 1.0
	return pose


# --- Marches ---

static func _walk(clip: Clip, phase: float) -> FigurePose:
	var pose: FigurePose = FigurePose.new()
	var gait: Array = GAITS[clip]
	var duty: float = gait[2]
	var left: Vector3 = _step(phase, gait)
	var right: Vector3 = _step(phase + 0.5, gait)
	pose.foot_l = Vector3(left.x, left.y, -0.032)
	pose.foot_r = Vector3(right.x, right.y, 0.032)
	pose.toe_l = left.z
	pose.toe_r = right.z
	# Le bassin est au plus bas juste après chaque pose de pied, et passe au-dessus du pied d'appui.
	var beat: float = cos((phase - duty * 0.5) * TAU * 2.0)
	var cross: float = cos((phase - duty * 0.5) * TAU)
	var swing: float = cos((phase + 0.03) * TAU)
	pose.hips = Vector3(0.0, -gait[6] + gait[5] * beat * (1.0 if duty > 0.45 else -1.0), -0.009 * cross)
	pose.hips_turn = FigureRig.turn(0.25 * gait[4], -0.13 * swing, 0.035 * cross)
	pose.torso = FigureRig.turn(0.75 * gait[4], 0.28 * swing, -0.035 * cross)
	pose.head = FigureRig.turn(-0.8 * gait[4], -0.15 * swing)
	var reach: float = 0.085 * swing
	pose.hand_l = Vector3(0.026 - reach, 0.264 + 3.0 * reach * reach, -0.088)
	pose.hand_r = Vector3(0.026 + reach, 0.264 + 3.0 * reach * reach, 0.088)
	match clip:
		Clip.TRUDGE:
			# Remplacé : tête basse, bras ballants.
			pose.head = FigureRig.turn(0.3, -0.05 * swing)
			pose.hand_l.x = 0.035 - 0.4 * reach
			pose.hand_r.x = 0.035 + 0.4 * reach
		Clip.STRIDE:
			pose.hand_r = Vector3(0.008 + 0.25 * reach, 0.264, 0.108)
			_carry(pose, pose.hand_r)
		Clip.PULL:
			# Penché en avant, il tire des deux bras : les poings ne quittent pas les brancards.
			pose.hands_follow_torso = false
			pose.hand_r = CART_GRIP
			pose.hand_l = CART_GRIP * Vector3(1.0, 1.0, -1.0)
			pose.thumb_r = Vector3.RIGHT
			pose.thumb_l = Vector3.RIGHT
			pose.grip_r = 1.0
			pose.grip_l = 1.0
		Clip.SNEAK:
			# Pince à deux mains devant le ventre, mâchoires en avant, prête à mordre.
			var frame: Basis = pose.get_torso().basis * FigureRig.turn(0.75 + 0.03 * beat, 0.0, 0.12 * swing)
			_open_cutter(pose, pose.get_torso() * Vector3(0.125, 0.03, 0.0) + frame.y * CUTTER_PIVOT.y, frame, 0.1)
			_hold_cutter(pose)
			pose.elbows_out = 0.9
		Clip.SNEAK_HAMMER:
			# Masse sur l'épaule droite : la silhouette la plus menaçante.
			pose.tool_b = Vector3(0.09, 0.475 + pose.hips.y, 0.092)
			pose.tool_b_turn = FigureRig.turn(-0.95 + 0.05 * beat)
			pose.tool_b_scale = 1.0
			pose.hand_r = pose.tool_b - pose.tool_b_turn.y * HAMMER_GRIP * 0.6
			pose.thumb_r = pose.tool_b_turn.y
			pose.grip_r = 1.0
			var torso: Transform3D = pose.get_torso()
			pose.hands_follow_torso = false
			pose.hand_l = torso * (Vector3(0.05 - reach, 0.278 + 3.0 * reach * reach, -0.092) - FigureRig.JOINTS[FigureRig.Part.TORSO])
			pose.thumb_l = torso.basis * pose.thumb_l
			pose.grip_l = 0.25
		Clip.FLEE:
			pose.hand_l = Vector3(0.05 - 1.25 * reach, 0.36 - 0.6 * reach, -0.092)
			pose.hand_r = Vector3(0.05 + 1.25 * reach, 0.36 + 0.6 * reach, 0.092)
			pose.thumb_l = Vector3(0.6, 0.8, 0.15)
			pose.thumb_r = Vector3(0.6, 0.8, -0.15)
			pose.grip_l = 0.7
			pose.grip_r = 0.7
			# Il se retourne à chaque foulée.
			pose.head = FigureRig.turn(-0.2, 0.7 * maxf(sin(phase * TAU), 0.0))
	return pose


# Cheville et bascule du pied (z) pendant un cycle. Posé, il recule à vitesse constante en roulant du talon à la pointe ;
# levé, il revient en arc.
static func _step(phase: float, gait: Array) -> Vector3:
	var p: float = fposmod(phase, 1.0)
	var duty: float = gait[2]
	if p < duty:
		return _plant(p / duty, gait)
	var t: float = (p - duty) / (1.0 - duty)
	var start: Vector3 = _plant(1.0, gait)
	var end: Vector3 = _plant(0.0, gait)
	# Le pied part et arrive à la vitesse du sol : il ne freine pas dans le vide.
	var speed: float = (gait[1] - gait[0]) / duty * (1.0 - duty)
	var x: float = _hermite(start.x, end.x, speed, speed, t)
	var y: float = lerpf(start.y, end.y, smoothstep(0.0, 1.0, t)) + gait[3] * pow(sin(PI * pow(t, 0.8)), 1.5)
	var toe: float = lerpf(start.z, end.z, smoothstep(0.1, 0.85, t))
	return Vector3(x, y, toe)


static func _plant(progress: float, gait: Array) -> Vector3:
	var strike: float = -0.32 * (1.0 - smoothstep(0.0, 0.22, progress))
	var push_off: float = 0.7 * smoothstep(0.55, 1.05, progress)
	var toe: float = strike + push_off
	var pivot: Vector2 = HEEL if toe < 0.0 else BALL
	# turn(toe) baisse la pointe : dans le plan, une rotation de -toe.
	var ankle: Vector2 = pivot - pivot.rotated(-toe)
	return Vector3(lerpf(gait[0], gait[1], progress) + ankle.x, FigureRig.ANKLE_HEIGHT + ankle.y, toe)


static func _hermite(from: float, to: float, leave: float, arrive: float, t: float) -> float:
	var t2: float = t * t
	var t3: float = t2 * t
	return (2.0 * t3 - 3.0 * t2 + 1.0) * from + (t3 - 2.0 * t2 + t) * leave + (3.0 * t2 - 2.0 * t3) * to + (t3 - t2) * arrive


static func _carry(pose: FigurePose, hand: Vector3) -> void:
	var torso: Transform3D = pose.get_torso()
	pose.hands_follow_torso = false
	pose.hand_l = torso * (pose.hand_l - FigureRig.JOINTS[FigureRig.Part.TORSO])
	pose.thumb_l = torso.basis * pose.thumb_l
	pose.tool_a = hand + Vector3(0.0, pose.hips.y, 0.0)
	pose.hand_r = pose.tool_a
	pose.thumb_r = Vector3.RIGHT
	pose.grip_r = 1.0
	pose.tool_a_scale = 1.0


# --- Courbes ---

# 0 aux deux bouts, 1 au milieu : le détour d'une main.
static func _bump(t: float) -> float:
	return 4.0 * t * (1.0 - t)


# Valeur entre des clés [phase, valeur], en boucle. `hardness` : 2 = départ et arrivée doux, plus = mouvement plus sec,
# 0 = accélération continue jusqu'à la clé suivante (chute).
static func _key(phase: float, keys: Array, hardness: float = 2.0) -> Variant:
	var p: float = fposmod(phase, 1.0)
	var index: int = keys.size() - 1
	while index > 0 and keys[index][0] > p:
		index -= 1
	var next: int = (index + 1) % keys.size()
	var start: float = keys[index][0]
	var end: float = keys[next][0] if next > 0 else 1.0 + keys[0][0]
	var t: float = clampf((p - start) / (end - start), 0.0, 1.0)
	if hardness > 0.0:
		var rise: float = pow(t, hardness)
		t = rise / (rise + pow(1.0 - t, hardness))
	elif next == 0:
		t = t * t * t
	else:
		t = smoothstep(0.0, 1.0, t)
	return lerpf(keys[index][1], keys[next][1], t)
