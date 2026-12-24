class_name SceneQuality
extends Node
## Applique la qualité d'image à une scène vue de haut, et règle la portée des ombres du soleil sur ce que voit la caméra.

## Portées possibles, en mètres. Par paliers : une portée qui glisse ferait trembler le bord des ombres.
const SHADOW_DISTANCES: Array[float] = [16.0, 22.0, 30.0, 40.0, 54.0, 72.0, 100.0]
## Marge au-delà du point le plus lointain de l'image.
const DISTANCE_MARGIN: float = 1.08
## La portée ne diminue que si la plus petite suffit largement.
const SHRINK_MARGIN: float = 1.05
## Flou des ombres. Une seule carte les étale plus que quatre : sans ce réglage, l'ombre des câbles s'efface.
const SHADOW_BLUR: float = 0.4

var _sun: DirectionalLight3D
var _world: WorldEnvironment


func setup(sun: DirectionalLight3D, world: WorldEnvironment) -> void:
	_sun = sun
	_world = world
	# Vu de haut, tout est à peu près à la même distance : une seule carte d'ombres suffit, et chaque objet n'y est dessiné qu'une fois.
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.shadow_blur = SHADOW_BLUR
	GraphicsQuality.level_changed.connect(_apply)
	_apply()


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null and _sun != null:
		_sun.directional_shadow_max_distance = choose_distance(get_far_ground(camera.global_transform, camera.fov), _sun.directional_shadow_max_distance)


## Distance du sol le plus lointain visible au milieu du haut de l'image, ou INF si l'horizon est visible.
static func get_far_ground(eye: Transform3D, fov_degrees: float) -> float:
	var top: Vector3 = eye.basis * Vector3(0.0, tan(deg_to_rad(fov_degrees) / 2.0), -1.0)
	# La carte des ombres compte la profondeur le long du regard, pas le long du rayon.
	return -eye.origin.y / top.y if top.y < 0.0 else INF


static func choose_distance(needed: float, current: float) -> float:
	needed *= DISTANCE_MARGIN
	if needed > current:
		return _find_distance(needed)
	return minf(current, _find_distance(needed * SHRINK_MARGIN))


static func _find_distance(needed: float) -> float:
	for distance: float in SHADOW_DISTANCES:
		if distance >= needed:
			return distance
	return SHADOW_DISTANCES.back()


# L'environnement est relu à chaque fois : la cinématique le remplace par une copie.
func _apply() -> void:
	var level: QualityLevel = GraphicsQuality.level
	_world.environment.ssao_enabled = level.ssao
	_world.environment.glow_enabled = level.glow
