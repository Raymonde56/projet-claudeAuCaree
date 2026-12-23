class_name FigureClips
extends RefCounted
## Tous les mouvements des personnages, écrits en poses clés. `phase` va de 0 à 1 et boucle.

enum Clip {
	WORK, WAIT, WORRY, TRUDGE,
	SNEAK, SNEAK_HAMMER, CUT, HIT, FLEE,
	STRIDE, REPAIR,
	ROBOT_WORK, ROBOT_WAIT, ROBOT_OFF,
}

## Durée d'une boucle, en secondes de jeu, à vitesse normale. Les marches n'y sont pas : elles suivent la distance.
const SECONDS: Dictionary[Clip, float] = {
	Clip.WORK: 5.6, Clip.WAIT: 9.0, Clip.WORRY: 6.0, Clip.CUT: 1.5, Clip.HIT: 0.8, Clip.REPAIR: 3.0,
	Clip.ROBOT_WORK: 4.0, Clip.ROBOT_WAIT: 8.0, Clip.ROBOT_OFF: 8.0,
}
## Marche -> [demi-pas, part du cycle où un pied touche le sol, hauteur du pied, inclinaison du dos, rebond].
const GAITS: Dictionary[Clip, Array] = {
	Clip.TRUDGE: [0.07, 0.62, 0.03, 0.2, 0.006],
	Clip.STRIDE: [0.1, 0.44, 0.055, 0.1, 0.014],
	Clip.SNEAK: [0.115, 0.36, 0.06, 0.55, 0.012],
	Clip.SNEAK_HAMMER: [0.115, 0.36, 0.06, 0.45, 0.014],
	Clip.FLEE: [0.12, 0.24, 0.1, 0.42, 0.024],
}
const HAMMER_GRIP: float = 0.09
const LEVER_LENGTH: float = 0.225


## Distance parcourue en une boucle de marche, à l'échelle 1 : le pied posé ne glisse pas.
static func get_stride(clip: Clip) -> float:
	return 2.0 * GAITS[clip][0] / GAITS[clip][1]


static func is_robot(clip: Clip) -> bool:
	return clip >= Clip.ROBOT_WORK


static func is_gait(clip: Clip) -> bool:
	return GAITS.has(clip)


static func pose_robot(clip: Clip, phase: float, parts: Array[Transform3D]) -> void:
	match clip:
		Clip.ROBOT_WORK:
			# Prend devant lui, pivote, dépose dans la machine. Départs et arrêts nets, puis immobilité parfaite.
			var yaw: float = _key(phase, [[0.0, 0.0], [0.1, 0.0], [0.24, 1.75], [0.52, 1.75], [0.66, 0.0]], 4.0)
			var dip: float = _key(phase, [[0.0, 1.0], [0.1, 0.0], [0.26, 0.0], [0.36, 1.0], [0.42, 1.0], [0.51, 0.0], [0.68, 0.0], [0.78, 1.0],
					[0.82, 0.82], [0.86, 1.0], [0.9, 0.82], [0.94, 1.0]], 3.0)
			FigureRig.solve_robot(yaw, 0.1 + 0.55 * dip, -0.2 + 0.2 * dip, 0.1 - 0.75 * dip, parts)
		Clip.ROBOT_WAIT:
			# Replié. Un seul geste par boucle : il vérifie, puis se fige.
			var look: float = _key(phase, [[0.0, 0.0], [0.6, 0.0], [0.65, 0.5], [0.78, 0.5], [0.83, 0.0]], 4.0)
			FigureRig.solve_robot(look, -0.25, 0.75 - 0.2 * absf(look), 0.5, parts)
		_:
			var sway: float = 0.015 * sin(phase * TAU)
			FigureRig.solve_robot(0.35, 0.75, 0.95 + sway, -1.45 + 2.0 * sway, parts)


static func pose_human(clip: Clip, phase: float) -> FigurePose:
	match clip:
		Clip.WORK:
			return _work(phase)
		Clip.WAIT:
			return _wait(phase)
		Clip.WORRY:
			return _worry(phase)
		Clip.CUT:
			return _cut(phase)
		Clip.HIT:
			return _hit(phase)
		Clip.REPAIR:
			return _repair(phase)
	return _walk(clip, phase)


# --- Ouvrier ---

# Deux tractions du levier de tout le poids du corps, puis le front essuyé du revers de la main.
static func _work(phase: float) -> FigurePose:
	var pose: FigurePose = FigurePose.new()
	# 1 : levier poussé contre la machine, 0 : tiré à soi. Il résiste, puis cède.
	var push: float = _key(phase, [[0.0, 1.0], [0.05, 1.0], [0.19, 0.0], [0.24, 0.0], [0.34, 1.0], [0.39, 1.0], [0.53, 0.0], [0.58, 0.0], [0.68, 1.0]])
	var lag: float = _key(phase, [[0.0, 1.0], [0.03, 1.08], [0.14, 0.0], [0.22, -0.1], [0.32, 1.0], [0.37, 1.08], [0.48, 0.0], [0.56, -0.1], [0.66, 1.0]])
	var wipe: float = _key(phase, [[0.0, 0.0], [0.7, 0.0], [0.77, 1.0], [0.9, 1.0], [0.97, 0.0]])
	var rub: float = wipe * sin(phase * TAU * 9.0)
	var angle: float = lerpf(-0.75, 0.3, push)
	pose.tool_a_turn = FigureRig.turn(angle)
	pose.tool_a_scale = 1.0
	pose.tool_b_scale = 1.0
	var grip: Vector3 = pose.tool_a + pose.tool_a_turn.y * LEVER_LENGTH
	pose.hips = Vector3(lerpf(-0.075, -0.015, lag), lerpf(-0.035, -0.012, lag), 0.0)
	pose.hips_turn = FigureRig.turn(0.0, 0.12 * (1.0 - wipe))
	pose.torso = FigureRig.turn(lerpf(-0.22, 0.42, lag) * (1.0 - wipe) - 0.12 * wipe, -0.2 * wipe)
	pose.head = FigureRig.turn(lerpf(0.25, -0.2, lag) * (1.0 - wipe) - 0.25 * wipe, 0.25 * wipe)
	pose.foot_l = Vector3(0.055, FigureRig.ANKLE_HEIGHT, -0.05)
	pose.foot_r = Vector3(-0.085, FigureRig.ANKLE_HEIGHT, 0.055)
	pose.hands_follow_torso = false
	pose.hand_l = grip + Vector3(0.0, 0.0, -0.032)
	pose.hand_r = (grip + Vector3(0.0, 0.0, 0.032)).lerp(Vector3(0.055, 0.475, 0.02 + 0.018 * rub), wipe) + Vector3(0.05, 0.0, 0.06) * _bump(wipe)
	pose.elbows_out = lerpf(0.5, 1.0, wipe)
	return pose


# Une main sur le levier, le poids passe d'une jambe à l'autre, il regarde ailleurs.
static func _wait(phase: float) -> FigurePose:
	var pose: FigurePose = FigurePose.new()
	var sway: float = _key(phase, [[0.0, -1.0], [0.38, -1.0], [0.5, 1.0], [0.88, 1.0]])
	var look: float = _key(phase, [[0.0, 0.0], [0.1, 0.0], [0.17, 0.85], [0.34, 0.85], [0.42, 0.0], [0.56, -0.7], [0.72, -0.7], [0.8, 0.0]])
	var breath: float = sin(phase * TAU * 3.0)
	pose.tool_a_turn = FigureRig.turn(0.1)
	pose.tool_a_scale = 1.0
	pose.tool_b_scale = 1.0
	pose.hips = Vector3(-0.015, -0.006, 0.022 * sway)
	pose.hips_turn = FigureRig.turn(0.0, -0.1, -0.05 * sway)
	pose.torso = FigureRig.turn(0.04 + 0.012 * breath, 0.18 * look, 0.09 * sway)
	pose.head = FigureRig.turn(0.06, 0.8 * look, -0.05 * sway)
	pose.foot_l = Vector3(0.02, FigureRig.ANKLE_HEIGHT, -0.055)
	pose.foot_r = Vector3(-0.02, FigureRig.ANKLE_HEIGHT, 0.055)
	pose.hands_follow_torso = false
	pose.hand_l = pose.tool_a + pose.tool_a_turn.y * LEVER_LENGTH + Vector3(0.0, 0.0, -0.02)
	# L'autre poing sur la hanche : la silhouette de l'attente.
	pose.hand_r = Vector3(-0.005, 0.292 + 0.002 * breath, 0.078 + 0.022 * sway)
	pose.elbows_out = 1.6
	return pose


# Il lâche le levier, recule, les mains sur la tête, et cherche d'où vient le danger.
static func _worry(phase: float) -> FigurePose:
	var pose: FigurePose = FigurePose.new()
	var look: float = _key(phase, [[0.0, -1.0], [0.16, -1.0], [0.24, 1.0], [0.44, 1.0], [0.5, 0.15], [0.62, 0.15], [0.68, -1.0]], 3.0)
	var shift: float = _key(phase, [[0.0, -1.0], [0.18, -1.0], [0.27, 1.0], [0.6, 1.0], [0.72, -1.0]])
	var clutch: float = _key(phase, [[0.0, 1.0], [0.42, 1.0], [0.52, 0.0], [0.86, 0.0], [0.95, 1.0]])
	var shake: float = sin(phase * TAU * 24.0) * 0.003
	pose.tool_a_scale = 1.0
	pose.tool_a_turn = FigureRig.turn(0.3)
	pose.tool_b_scale = 1.0
	pose.hips = Vector3(-0.05, -0.03, 0.02 * shift)
	pose.hips_turn = FigureRig.turn(0.0, 0.35 * look)
	pose.torso = FigureRig.turn(0.2, 0.45 * look, 0.06 * shift)
	pose.head = FigureRig.turn(-0.1, 0.55 * look)
	pose.foot_l = Vector3(-0.03, FigureRig.ANKLE_HEIGHT, -0.06)
	pose.foot_r = Vector3(-0.07, FigureRig.ANKLE_HEIGHT, 0.06)
	# Mains sur le casque, puis serrées contre la poitrine. Elles passent au large du visage.
	var around: float = _bump(clutch)
	pose.hand_l = Vector3(0.075, 0.36, -0.025).lerp(Vector3(0.0, 0.525, -0.066), clutch) + Vector3(shake + 0.05 * around, 0.0, -0.09 * around)
	pose.hand_r = Vector3(0.078, 0.345, 0.02).lerp(Vector3(0.0, 0.525, 0.066), clutch) + Vector3(0.05 * around - shake, 0.0, 0.09 * around)
	pose.elbows_out = lerpf(0.5, 2.2, clutch)
	return pose


# --- Habitants ---

# Debout sous le câble, pince levée : deux morsures par boucle, de plus en plus fortes.
static func _cut(phase: float) -> FigurePose:
	var pose: FigurePose = FigurePose.new()
	var bite: float = _key(phase, [[0.0, 0.0], [0.12, 0.0], [0.3, 1.0], [0.42, 1.0], [0.5, 0.0], [0.58, 0.0], [0.72, 1.0], [0.9, 1.0]])
	var strain: float = bite * sin(phase * TAU * 14.0) * 0.004
	pose.hips = Vector3(-0.01, -0.01 - 0.03 * bite, 0.0)
	pose.torso = FigureRig.turn(-0.14 + 0.14 * bite)
	pose.head = FigureRig.turn(-0.55)
	pose.foot_l = Vector3(0.05, FigureRig.ANKLE_HEIGHT, -0.06)
	pose.foot_r = Vector3(-0.06, FigureRig.ANKLE_HEIGHT, 0.06)
	pose.tool_a = Vector3(0.085 + strain, 0.385 - 0.035 * bite, 0.0)
	pose.tool_a_turn = FigureRig.turn(-0.08 + 0.12 * bite)
	pose.tool_a_scale = 1.0
	pose.hands_follow_torso = false
	var spread: float = lerpf(0.06, 0.035, bite)
	pose.hand_l = pose.tool_a + Vector3(-0.01, 0.0, -spread)
	pose.hand_r = pose.tool_a + Vector3(-0.01, 0.0, spread)
	pose.elbows_out = 1.5
	return pose


# Coup de masse. L'impact tombe sur la phase 0, avec les étincelles de MachineEffects.
static func _hit(phase: float) -> FigurePose:
	var pose: FigurePose = FigurePose.new()
	# Angle du manche : 1.75 = tête basse devant, -1.0 = armée derrière l'épaule. Montée lourde, chute brutale.
	var swing: float = _key(phase, [[0.0, 1.75], [0.1, 1.62], [0.5, -0.75], [0.74, -1.05]], 0.0)
	var weight: float = _key(phase, [[0.0, 1.0], [0.12, 0.95], [0.55, -0.3], [0.82, -0.5]])
	pose.hips = Vector3(0.03 * weight, -0.03 - 0.025 * maxf(weight, 0.0), 0.0)
	pose.hips_turn = FigureRig.turn(0.0, 0.25 * weight)
	pose.torso = FigureRig.turn(0.12 + 0.5 * weight, 0.3 * weight)
	pose.head = FigureRig.turn(-0.1 - 0.3 * weight, -0.4 * weight)
	pose.foot_l = Vector3(0.07, FigureRig.ANKLE_HEIGHT, -0.055)
	pose.foot_r = Vector3(-0.09, FigureRig.ANKLE_HEIGHT, 0.06)
	var lift: float = inverse_lerp(1.75, -1.05, swing)
	pose.tool_b = Vector3(lerpf(0.15, 0.0, lift), lerpf(0.26, 0.5, sin(lift * PI / 2.0)), 0.02)
	pose.tool_b_turn = FigureRig.turn(swing)
	pose.tool_b_scale = 1.0
	_hold_hammer(pose)
	return pose


static func _hold_hammer(pose: FigurePose) -> void:
	pose.hands_follow_torso = false
	pose.hand_l = pose.tool_b - pose.tool_b_turn.y * HAMMER_GRIP
	pose.hand_r = pose.tool_b + pose.tool_b_turn.y * 0.02
	pose.elbows_out = 0.8


# Un genou à terre devant le noyau, il dévisse, s'arrête, écoute.
static func _repair(phase: float) -> FigurePose:
	var pose: FigurePose = FigurePose.new()
	var twist: float = _key(phase, [[0.0, 0.0], [0.14, 1.0], [0.18, 1.0], [0.24, 0.0], [0.38, 1.0], [0.42, 1.0], [0.48, 0.0], [0.62, 1.0]])
	var listen: float = _key(phase, [[0.0, 0.0], [0.66, 0.0], [0.74, 1.0], [0.9, 1.0]])
	pose.hips = Vector3(-0.03, -0.12, 0.0)
	pose.torso = FigureRig.turn(0.42 - 0.2 * listen, -0.1 + 0.15 * twist)
	pose.head = FigureRig.turn(-0.12, 0.9 * listen)
	pose.foot_l = Vector3(0.075, FigureRig.ANKLE_HEIGHT, -0.05)
	pose.foot_r = Vector3(-0.12, 0.04, 0.045)
	pose.toe_r = 0.9
	pose.hands_follow_torso = false
	pose.tool_b = Vector3(0.115, 0.235, 0.025)
	pose.tool_b_turn = FigureRig.turn(1.45) * Basis(Vector3.UP, 2.4 * twist)
	pose.tool_b_scale = 1.0
	pose.hand_r = pose.tool_b + Vector3(-0.012, 0.0, 0.008 * twist)
	pose.hand_l = Vector3(0.12, 0.28, -0.06)
	pose.elbows_out = 0.9
	# La sacoche posée à côté de lui.
	pose.tool_a = Vector3(0.02, 0.127, 0.14)
	pose.tool_a_scale = 1.0
	return pose


# --- Marches ---

static func _walk(clip: Clip, phase: float) -> FigurePose:
	var pose: FigurePose = FigurePose.new()
	var gait: Array = GAITS[clip]
	var duty: float = gait[1]
	pose.foot_l = _step(phase, gait) + Vector3(0.0, 0.0, -0.036)
	pose.foot_r = _step(phase + 0.5, gait) + Vector3(0.0, 0.0, 0.036)
	pose.toe_l = _roll(phase, duty)
	pose.toe_r = _roll(phase + 0.5, duty)
	# Le bassin est au plus bas juste après chaque pose de pied, et passe au-dessus du pied d'appui.
	var beat: float = cos((phase - duty * 0.5) * TAU * 2.0)
	var cross: float = cos((phase - duty * 0.5) * TAU)
	var swing: float = cos(phase * TAU)
	pose.hips = Vector3(0.0, -0.018 + gait[4] * beat * (1.0 if duty > 0.5 else -1.0), -0.01 * cross)
	pose.hips_turn = FigureRig.turn(0.0, -0.16 * swing, 0.04 * cross)
	pose.torso = FigureRig.turn(gait[3], 0.32 * swing, -0.04 * cross)
	pose.head = FigureRig.turn(-0.6 * gait[3], -0.16 * swing)
	var reach: float = 0.055 * swing
	pose.hand_l = Vector3(0.03 - reach, 0.235 + 0.25 * absf(reach), -0.105)
	pose.hand_r = Vector3(0.03 + reach, 0.235 + 0.25 * absf(reach), 0.105)
	match clip:
		Clip.TRUDGE:
			# Remplacé : tête basse, bras ballants.
			pose.head = FigureRig.turn(0.45, -0.06 * swing)
			pose.hand_l.x = 0.045 - 0.4 * reach
			pose.hand_r.x = 0.045 + 0.4 * reach
		Clip.STRIDE:
			pose.hand_r = Vector3(0.012 + 0.3 * reach, 0.228, 0.11)
			_carry(pose, pose.hand_r)
		Clip.SNEAK:
			pose.hips.y -= 0.035
			pose.hand_l = Vector3(0.085 - 0.3 * reach, 0.3, -0.04)
			pose.hand_r = Vector3(0.07 + 0.3 * reach, 0.285, 0.05)
			_hold_across(pose)
		Clip.SNEAK_HAMMER:
			pose.hips.y -= 0.025
			# Masse sur l'épaule droite : la silhouette la plus menaçante.
			pose.tool_b = Vector3(0.015, 0.425 + pose.hips.y, 0.085)
			pose.tool_b_turn = FigureRig.turn(-0.95 + 0.06 * beat, 0.25)
			pose.tool_b_scale = 1.0
			pose.hand_r = pose.tool_b - pose.tool_b_turn.y * HAMMER_GRIP
			pose.hands_follow_torso = false
			pose.hand_l = Vector3(0.05 - reach, 0.24, -0.11)
		Clip.FLEE:
			pose.hand_l = Vector3(0.05 - 1.7 * reach, 0.32 + 0.9 * absf(reach), -0.1)
			pose.hand_r = Vector3(0.05 + 1.7 * reach, 0.32 + 0.9 * absf(reach), 0.1)
			# Il se retourne à chaque foulée.
			pose.head = FigureRig.turn(-0.2, 0.75 * maxf(sin(phase * TAU), 0.0))
	return pose


# Cheville pendant un cycle : posée, elle recule à vitesse constante ; levée, elle revient en arc.
static func _step(phase: float, gait: Array) -> Vector3:
	var p: float = fposmod(phase, 1.0)
	var half: float = gait[0]
	var duty: float = gait[1]
	if p < duty:
		return Vector3(lerpf(half, -half, p / duty), FigureRig.ANKLE_HEIGHT, 0.0)
	var t: float = (p - duty) / (1.0 - duty)
	var lift: float = gait[2] * sin(PI * pow(t, 0.75))
	return Vector3(lerpf(-half, half, smoothstep(0.0, 1.0, t)), FigureRig.ANKLE_HEIGHT + lift, 0.0)


# Le talon se décolle avant le départ, la pointe se relève avant la pose.
static func _roll(phase: float, duty: float) -> float:
	var p: float = fposmod(phase, 1.0)
	return _key(p, [[0.0, -0.25], [duty * 0.2, 0.0], [duty * 0.7, 0.0], [minf(duty * 1.15, 0.9), 0.85], [0.92, -0.25]])


static func _carry(pose: FigurePose, hand: Vector3) -> void:
	pose.tool_a = hand + Vector3(0.0, pose.hips.y - 0.01, 0.0)
	pose.tool_a_scale = 1.0


# Pince portée en travers du ventre, les deux mains sur les manches.
static func _hold_across(pose: FigurePose) -> void:
	var torso: Transform3D = Transform3D(pose.hips_turn, FigureRig.JOINTS[0] + pose.hips) * Transform3D(pose.torso, Vector3(0.0, 0.025, 0.0))
	var middle: Vector3 = (pose.hand_l + pose.hand_r) / 2.0
	pose.tool_a = torso * (middle + Vector3(0.012, 0.0, 0.0) - FigureRig.JOINTS[FigureRig.Part.TORSO])
	pose.tool_a_turn = torso.basis * Basis(Vector3.RIGHT, -1.25)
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
