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
## Axe de ce que tient chaque main, ou creux de la paume si elle est libre.
var hand_l: Vector3 = Vector3(0.022, 0.252, -0.088)
var hand_r: Vector3 = Vector3(0.022, 0.252, 0.088)
## Côté du pouce. Pour un poing fermé, c'est la direction du manche.
var thumb_l: Vector3 = Vector3(0.94, 0.0, 0.34)
var thumb_r: Vector3 = Vector3(0.94, 0.0, -0.34)
## Direction des doigts. Nulle : dans le prolongement de l'avant-bras.
var point_l: Vector3 = Vector3.ZERO
var point_r: Vector3 = Vector3.ZERO
## 0 : main plate, 0,35 : au repos, 1 : fermée sur un manche.
var grip_l: float = 0.35
var grip_r: float = 0.35
## Vrai : les mains suivent le dos. Faux : elles visent un point fixe, par exemple une poignée.
var hands_follow_torso: bool = true
## Côté où sortent les coudes : sur les côtés, et en arrière (négatif : en avant).
var elbows_out: float = 0.4
var elbows_back: float = 1.0
## Outils, tenus par leur articulation. Échelle nulle : rangé.
var tool_a: Vector3 = FigureRig.JOINTS[FigureRig.Part.TOOL_A]
var tool_a_turn: Basis = Basis.IDENTITY
var tool_a_scale: float = 0.0
var tool_b: Vector3 = FigureRig.JOINTS[FigureRig.Part.TOOL_B]
var tool_b_turn: Basis = Basis.IDENTITY
var tool_b_scale: float = 0.0
## Fermeture du second manche de la pince, autour de sa charnière.
var tool_c_close: float = 0.0


func get_torso() -> Transform3D:
	return Transform3D(hips_turn, FigureRig.JOINTS[FigureRig.Part.PELVIS] + hips) \
			* Transform3D(torso, FigureRig.JOINTS[FigureRig.Part.TORSO] - FigureRig.JOINTS[FigureRig.Part.PELVIS])


func get_head() -> Transform3D:
	return get_torso() * Transform3D(head, FigureRig.JOINTS[FigureRig.Part.HEAD] - FigureRig.JOINTS[FigureRig.Part.TORSO])


## Second manche de la pince, qui se referme sur le premier.
func get_tool_c() -> Transform3D:
	return Transform3D(tool_a_turn, tool_a) * Transform3D(Basis(Vector3.RIGHT, tool_c_close),
			FigureRig.JOINTS[FigureRig.Part.TOOL_C] - FigureRig.JOINTS[FigureRig.Part.TOOL_A])
