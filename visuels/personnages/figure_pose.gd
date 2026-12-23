class_name FigurePose
extends RefCounted
## Réglages d'une pose humaine, en mètres et en radians. FigureRig en déduit les bras et les jambes.

## Déplacement du bassin par rapport au repos.
var hips: Vector3 = Vector3.ZERO
var hips_turn: Basis = Basis.IDENTITY
var torso: Basis = Basis.IDENTITY
var head: Basis = Basis.IDENTITY
## Chevilles, et bascule des pieds vers l'avant.
var foot_l: Vector3 = Vector3(0.0, FigureRig.ANKLE_HEIGHT, -0.042)
var foot_r: Vector3 = Vector3(0.0, FigureRig.ANKLE_HEIGHT, 0.042)
var toe_l: float = 0.0
var toe_r: float = 0.0
## Creux des poings.
var hand_l: Vector3 = Vector3(0.025, 0.255, -0.1)
var hand_r: Vector3 = Vector3(0.025, 0.255, 0.1)
## Vrai : les mains suivent le dos. Faux : elles visent un point fixe, par exemple une poignée.
var hands_follow_torso: bool = true
var elbows_out: float = 0.4
## Outils, tenus par leur articulation. Échelle nulle : rangé.
var tool_a: Vector3 = FigureRig.JOINTS[FigureRig.Part.TOOL_A]
var tool_a_turn: Basis = Basis.IDENTITY
var tool_a_scale: float = 0.0
var tool_b: Vector3 = FigureRig.JOINTS[FigureRig.Part.TOOL_B]
var tool_b_turn: Basis = Basis.IDENTITY
var tool_b_scale: float = 0.0
## Fermeture du second manche de la pince, autour de sa charnière.
var tool_c_close: float = 0.0
