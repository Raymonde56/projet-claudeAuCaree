class_name CameraTrack
extends RefCounted
## Trajet de caméra par étapes, dans les mêmes coordonnées que la caméra du jeu : point visé, lacet, inclinaison, distance.
## Que des calculs. Courbes d'Hermite monotones : départ et arrivée arrêtés, vitesse continue, jamais de dépassement.

## Point visé (x, y, z), lacet, inclinaison (radians), logarithme de la distance.
const SIZE: int = 6

var _times: PackedFloat32Array = []
var _values: Array[PackedFloat32Array] = []
var _slopes: Array[PackedFloat32Array] = []


## Les étapes s'ajoutent dans l'ordre du temps.
func add_key(time: float, target: Vector3, yaw: float, pitch: float, distance: float) -> void:
	_times.append(time)
	_values.append(PackedFloat32Array([target.x, target.y, target.z, yaw, pitch, log(distance)]))
	_slopes.clear()


func get_end() -> float:
	return _times[-1]


## Place de la caméra à cet instant.
func get_transform(time: float) -> Transform3D:
	var pose: PackedFloat32Array = _sample(time)
	var basis: Basis = Basis.from_euler(Vector3(-pose[4], pose[3], 0.0))
	return Transform3D(basis, Vector3(pose[0], pose[1], pose[2]) + basis * Vector3(0.0, 0.0, exp(pose[5])))


func _sample(time: float) -> PackedFloat32Array:
	if _slopes.is_empty():
		_compute_slopes()
	var step: int = 0
	while step < _times.size() - 2 and time > _times[step + 1]:
		step += 1
	var span: float = _times[step + 1] - _times[step]
	var t: float = clampf((time - _times[step]) / span, 0.0, 1.0)
	var pose: PackedFloat32Array = []
	for axis: int in SIZE:
		var from: float = _values[step][axis]
		var to: float = _values[step + 1][axis]
		var leave: float = from + _slopes[step][axis] * span / 3.0
		var arrive: float = to - _slopes[step + 1][axis] * span / 3.0
		pose.append(bezier_interpolate(from, leave, arrive, to, t))
	return pose


# Moyenne harmonique des pentes voisines, nulle aux bouts et là où le mouvement change de sens (Fritsch et Butland).
func _compute_slopes() -> void:
	for i: int in _times.size():
		var slopes: PackedFloat32Array = []
		for axis: int in SIZE:
			if i == 0 or i == _times.size() - 1:
				slopes.append(0.0)
				continue
			var before: float = (_values[i][axis] - _values[i - 1][axis]) / (_times[i] - _times[i - 1])
			var after: float = (_values[i + 1][axis] - _values[i][axis]) / (_times[i + 1] - _times[i])
			slopes.append(2.0 * before * after / (before + after) if before * after > 0.0 else 0.0)
		_slopes.append(slopes)
