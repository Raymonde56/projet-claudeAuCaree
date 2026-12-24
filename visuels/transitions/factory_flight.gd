class_name FactoryFlight
extends Camera3D
## Vol de caméra à l'entrée et à la sortie de l'usine, calé sur le voile de SceneTransition.
## À l'arrivée, elle glisse vers l'usine et se pose exactement sur la caméra du jeu. Au départ, elle recule dans la brume.

const ARRIVAL_PITCH: float = 27.0
const ARRIVAL_DISTANCE: float = 2.3
const LEAVING_PITCH: float = 62.0
const LEAVING_DISTANCE: float = 1.7
## L'arrivée commence avec le champ large de la plongée dans le couloir.
const WIDE_FOV: float = 66.0

var _game_camera: Camera3D
var _is_leaving: bool = false
var _near: Transform3D
var _far: Transform3D


func setup(game_camera: Camera3D, is_leaving: bool) -> void:
	_game_camera = game_camera
	_is_leaving = is_leaving
	_near = game_camera.global_transform
	_far = get_far_place(_near, LEAVING_PITCH if is_leaving else ARRIVAL_PITCH, LEAVING_DISTANCE if is_leaving else ARRIVAL_DISTANCE)
	show_at(SceneTransition.level)
	make_current()


## `level` : 0 à la place de la caméra du jeu, 1 au plus loin.
func show_at(level: float) -> void:
	var away: float = level * level
	global_transform = _near.interpolate_with(_far, away)
	fov = _game_camera.fov if _is_leaving else lerpf(_game_camera.fov, WIDE_FOV, away)


## Rend la main à la caméra du jeu, qui est exactement au même endroit.
func finish() -> void:
	_game_camera.make_current()
	queue_free()


## Même point visé au sol, vu d'une autre inclinaison (en degrés) et de plus loin.
static func get_far_place(near: Transform3D, pitch: float, distance_ratio: float) -> Transform3D:
	var distance: float = near.origin.y / near.basis.z.y
	var target: Vector3 = near.origin - near.basis.z * distance
	var basis: Basis = Basis.from_euler(Vector3(-deg_to_rad(pitch), near.basis.get_euler().y, 0.0))
	return Transform3D(basis, target + basis.z * distance * distance_ratio)
