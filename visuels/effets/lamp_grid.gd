class_name LampGrid
extends RefCounted
## Extinction d'un quartier, lampe par lampe. Le quartier est découpé en parcelles ; chacune a sa lampe et son retard.
## Que des calculs : à un même temps correspond toujours le même éclairage.

const FLICKERS_PER_SECOND: float = 11.0
## Pendant l'alerte, part des vacillements où une lampe baisse vraiment, au début puis à la fin.
const FIRST_DIPS: float = 0.08
const LAST_DIPS: float = 0.4

var size: Vector2i
var area: Rect2

var _feel: EffectsFeel
# Retard de chaque parcelle, de 0 (première éteinte) à 1 (dernière).
var _delays: PackedFloat32Array = []


func _init(feel: EffectsFeel, cells: Rect2i, random_seed: int) -> void:
	_feel = feel
	area = Rect2(Vector2(cells.position) - Vector2.ONE / 2.0, cells.size)
	size = Vector2i((area.size / feel.patch_cells).ceil()).max(Vector2i.ONE)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = random_seed
	# La panne entre par un coin et traverse le quartier.
	var corner: Vector2 = Vector2(random.randi_range(0, 1), random.randi_range(0, 1)) * Vector2(size - Vector2i.ONE)
	var reach: float = maxf(Vector2(size - Vector2i.ONE).length(), 1.0)
	for y: int in size.y:
		for x: int in size.x:
			_delays.append(lerpf(Vector2(x, y).distance_to(corner) / reach, random.randf(), feel.disorder))


func count() -> int:
	return _delays.size()


func find_patch(cell: Vector2i) -> int:
	var patch: Vector2i = Vector2i(((Vector2(cell) - area.position) / area.size * Vector2(size)).floor())
	patch = patch.clamp(Vector2i.ZERO, size - Vector2i.ONE)
	return patch.y * size.x + patch.x


## Obscurité d'une parcelle `time` secondes après la coupure : 0 = allumée, 1 = éteinte.
func get_fall(patch: int, time: float) -> float:
	return _switch_off(patch, time - _delays[patch] * _feel.fall_seconds)


## Obscurité d'une parcelle `time` secondes après le retour du courant.
func get_return(patch: int, time: float) -> float:
	return 1.0 - _switch_off(patch, time - _delays[patch] * _feel.return_seconds)


## Obscurité pendant l'alerte. `progress` va de 0 (annonce) à 1 (coupure).
func get_warning(patch: int, time: float, progress: float) -> float:
	var chance: float = _hash(patch, floorf(time * FLICKERS_PER_SECOND / 2.0))
	if chance > lerpf(FIRST_DIPS, LAST_DIPS, progress * progress):
		return 0.0
	return _feel.warning_dip * lerpf(0.4, 1.0, progress)


func get_fall_duration() -> float:
	return _feel.fall_seconds + _feel.stutter_seconds


func get_return_duration() -> float:
	return _feel.return_seconds + _feel.stutter_seconds


# La lampe se débat de moins en moins souvent, puis lâche.
func _switch_off(patch: int, since: float) -> float:
	if since <= 0.0:
		return 0.0
	if since >= _feel.stutter_seconds:
		return 1.0
	var progress: float = since / _feel.stutter_seconds
	return 1.0 if _hash(patch, floorf(since * FLICKERS_PER_SECOND)) < 0.3 + progress * 0.7 else 0.35 * progress


func _hash(patch: int, step: float) -> float:
	return fposmod(sin(patch * 127.1 + step * 311.7) * 43758.5453, 1.0)
