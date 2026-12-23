class_name ParticleLayer
extends GPUParticles3D
## Une matière (étincelles, débris ou poussière) pour toute l'usine : chaque effet y lance ses particules.
## Un seul nœud et un seul appel de dessin, quel que soit le nombre d'effets en cours.

const MOTION: Shader = preload("res://visuels/effets/particle_motion.gdshader")
const EMIT_ALL: int = EMIT_FLAG_POSITION | EMIT_FLAG_ROTATION_SCALE | EMIT_FLAG_VELOCITY | EMIT_FLAG_COLOR | EMIT_FLAG_CUSTOM

## Particules lancées depuis le début (pour les tests et les mesures).
var launched: int = 0

var _random: RandomNumberGenerator = RandomNumberGenerator.new()


## `motion` : réglages de particle_motion.gdshader. `longest_life` : aucune particule ne vit plus longtemps.
func _init(mesh: Mesh, capacity: int, longest_life: float, area: AABB, motion: Dictionary[StringName, float]) -> void:
	var movement: ShaderMaterial = ShaderMaterial.new()
	movement.shader = MOTION
	for key: StringName in motion:
		movement.set_shader_parameter(key, motion[key])
	process_material = movement
	draw_pass_1 = mesh
	amount = capacity
	lifetime = longest_life
	emitting = false
	fixed_fps = 0
	interpolate = false
	visibility_aabb = area
	cast_shadow = SHADOW_CASTING_SETTING_OFF


## Lance `count` particules autour de `origin`. Chaque plage (x, y) va du minimum au maximum.
## `flatness` écrase le départ vers le sol : 0 = dans toutes les directions du haut, 1 = au ras du sol.
func burst(origin: Vector3, count: int, speed: Vector2, size: Vector2, life: Vector2, color: Color,
		flatness: float = 0.3, radius: float = 0.1) -> void:
	launched += count
	for i: int in count:
		var angle: float = _random.randf() * TAU
		var rise: float = lerpf(_random.randf_range(0.25, 1.0), _random.randf_range(0.0, 0.2), flatness)
		var side: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
		var direction: Vector3 = (side * sqrt(maxf(1.0 - rise * rise, 0.0)) + Vector3.UP * rise).normalized()
		# Au carré : beaucoup de particules lentes, quelques-unes qui filent loin.
		var pace: float = _random.randf()
		var start: Vector3 = origin + side * radius * _random.randf()
		var tint: Color = color.lightened(_random.randf_range(0.0, 0.12)) if pace > 0.5 else color.darkened(_random.randf_range(0.0, 0.18))
		tint.a = color.a
		var custom: Color = Color(_pick(size), 0.0, _random.randf(), _pick(life))
		emit_particle(Transform3D(Basis.IDENTITY, start), direction * lerpf(speed.x, speed.y, pace * pace), tint, custom, EMIT_ALL)


func _pick(limits: Vector2) -> float:
	return _random.randf_range(limits.x, limits.y)
