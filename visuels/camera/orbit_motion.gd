class_name OrbitMotion
extends RefCounted
## Mouvement de la caméra orbitale, sans aucun nœud : il se teste sans affichage.
##
## Le pivot est un point du sol (x, z). L'orbite est (lacet, inclinaison) en radians ;
## une inclinaison de 90° regarde le sol à la verticale.

const FOCUS_REACHED: float = 0.02

var dragging_pan: bool = false
var dragging_orbit: bool = false

var _feel: CameraFeel
var _bounds: Rect2
var _pivot: InertialVector = InertialVector.new()
var _orbit: InertialVector = InertialVector.new()
# Le zoom vit en logarithme : chaque cran a le même effet de près et de loin.
var _zoom: InertialVector = InertialVector.new()
var _zoom_target: float
var _zoom_anchor: Vector2
var _focus: Vector2
var _has_focus: bool = false


func _init(feel: CameraFeel, start: Vector2, bounds: Rect2) -> void:
	_feel = feel
	_bounds = bounds
	_pivot.value = start
	_orbit.value = Vector2(0.0, deg_to_rad(feel.start_pitch_degrees))
	_zoom_target = log(feel.start_distance)
	_zoom.value.x = _zoom_target
	_zoom_anchor = start


func get_pivot() -> Vector2:
	return _pivot.value


func get_yaw() -> float:
	return _orbit.value.x


func get_pitch() -> float:
	return _orbit.value.y


func get_distance() -> float:
	return exp(_zoom.value.x)


## Zoome de `steps` crans (positif = approcher). Le point `anchor` du sol reste sous le curseur.
func zoom(steps: float, anchor: Vector2) -> void:
	_has_focus = false
	_zoom_anchor = anchor
	_set_zoom_target(_zoom_target - steps * log(_feel.zoom_step))


## Va se placer devant un point du sol. Toute commande de déplacement ou de zoom l'interrompt.
func focus_on(point: Vector2) -> void:
	_has_focus = true
	_focus = _clamp_to_bounds(point)
	_set_zoom_target(log(_feel.focus_distance))


## Va se placer devant un point du sol à cette distance, avec la même règle.
func look_at_place(point: Vector2, distance: float) -> void:
	focus_on(point)
	_set_zoom_target(log(distance))


## Change de lieu d'un coup, derrière un voile : nouveau centre, nouvelles limites, sans élan.
func jump_to(point: Vector2, distance: float, bounds: Rect2) -> void:
	_bounds = bounds
	_has_focus = false
	_pivot.value = _clamp_to_bounds(point)
	_pivot.velocity = Vector2.ZERO
	_zoom_anchor = _pivot.value
	_set_zoom_target(log(distance))
	_zoom.value.x = _zoom_target
	_zoom.velocity = Vector2.ZERO


## Glisser le sol : `offset` est en mètres, dans le repère de l'écran (droite, bas).
func drag_pan(offset: Vector2) -> void:
	_pivot.drag(_to_ground(offset))


func drag_orbit(offset: Vector2) -> void:
	_orbit.drag(offset)


## `move` : (droite, arrière). `turn` : (lacet, inclinaison). Valeurs de -1 à 1.
func advance(delta: float, move: Vector2, turn: Vector2) -> void:
	if delta <= 0.0:
		return
	_advance_orbit(delta, turn)
	_advance_zoom(delta)
	_advance_pivot(delta, move)


func _advance_orbit(delta: float, turn: Vector2) -> void:
	if dragging_orbit:
		_orbit.advance_drag(delta)
	else:
		var wanted: Vector2 = turn * Vector2(_feel.turn_speed, _feel.tilt_speed)
		_orbit.advance(delta, wanted, _get_rate(turn, _feel.orbit_acceleration, _feel.orbit_friction))
	var pitch: float = clampf(_orbit.value.y, deg_to_rad(_feel.min_pitch_degrees), deg_to_rad(_feel.max_pitch_degrees))
	if pitch != _orbit.value.y:
		_orbit.value.y = pitch
		_orbit.velocity.y = 0.0


func _advance_zoom(delta: float) -> void:
	var before: float = get_distance()
	_zoom.advance_toward(delta, Vector2(_zoom_target, 0.0), _feel.zoom_stiffness)
	if not _has_focus:
		_pivot.value += (_zoom_anchor - _pivot.value) * (1.0 - get_distance() / before)


func _advance_pivot(delta: float, move: Vector2) -> void:
	if dragging_pan or not move.is_zero_approx():
		_has_focus = false
	if _has_focus:
		_pivot.advance_toward(delta, _focus, _feel.focus_stiffness)
		if _pivot.value.distance_to(_focus) < FOCUS_REACHED and absf(_zoom.value.x - _zoom_target) < FOCUS_REACHED:
			_zoom_anchor = _pivot.value
			_has_focus = false
		return
	if dragging_pan:
		_pivot.advance_drag(delta)
	else:
		var wanted: Vector2 = _to_ground(move) * _feel.move_speed * get_distance()
		_pivot.advance(delta, wanted, _get_rate(move, _feel.move_acceleration, _feel.move_friction))
	_return_to_bounds(delta)


# Hors de la zone, l'élan vers l'extérieur s'éteint et le pivot revient au bord en douceur.
func _return_to_bounds(delta: float) -> void:
	var inside: Vector2 = _clamp_to_bounds(_pivot.value)
	var decay: float = exp(-_feel.edge_stiffness * delta)
	for axis: int in 2:
		var outside: float = _pivot.value[axis] - inside[axis]
		if outside == 0.0:
			continue
		_pivot.value[axis] = inside[axis] + outside * decay
		if _pivot.velocity[axis] * outside > 0.0:
			_pivot.velocity[axis] *= decay


func _to_ground(offset: Vector2) -> Vector2:
	# Le lacet de Godot tourne dans le sens inverse de Vector2.rotated() sur le plan (x, z).
	return offset.rotated(-get_yaw())


func _clamp_to_bounds(point: Vector2) -> Vector2:
	return point.clamp(_bounds.position, _bounds.end)


func _set_zoom_target(value: float) -> void:
	_zoom_target = clampf(value, log(_feel.min_distance), log(_feel.max_distance))


func _get_rate(command: Vector2, acceleration: float, friction: float) -> float:
	return friction if command.is_zero_approx() else acceleration
