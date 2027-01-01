class_name TruckMotion
extends RefCounted
## Adoucit la marche d'un camion : la simulation part et s'arrête d'un coup, l'écran montre la moyenne de la dernière
## seconde. Le camion accélère et freine donc régulièrement, et deux camions gardent toujours leur écart.

## Durée d'une accélération ou d'un freinage, en secondes de jeu.
const EASE: float = 1.1
## En dessous, un véhicule est arrêté.
const STILL: float = 0.05

## Position montrée, sans retour à zéro après un tour. Pour un train, celle de `Truck.position` ; pour un camion, une place de LineRoute, en secondes.
var place: float
## Dans l'unité de `place`, par seconde de jeu.
var speed: float = 0.0

var _lap: float
var _clock: float = 0.0
var _target: float
# Aire sous la position depuis le début, et ses valeurs passées : (heure, aire).
var _area: float = 0.0
var _past: Array[Vector2] = [Vector2.ZERO]


func _init(position: float, lap: float) -> void:
	place = position
	_target = position
	_lap = lap
	# Avant sa naissance, le camion était déjà là.
	_past = [Vector2(-EASE, -EASE * position), Vector2.ZERO]


## `position` : celle de la simulation, ou la place qui en découle. `delta` : secondes de jeu depuis l'image d'avant.
func advance(position: float, delta: float) -> void:
	if delta <= 0.0:
		return
	var step: float = fposmod(position - _target + _lap / 2.0, _lap) - _lap / 2.0
	_area += (_target + step / 2.0) * delta
	_target += step
	_clock += delta
	_past.append(Vector2(_clock, _area))
	while _past.size() > 2 and _past[1].x <= _clock - EASE:
		_past.pop_front()
	var share: float = inverse_lerp(_past[0].x, _past[1].x, _clock - EASE)
	var shown: float = (_area - lerpf(_past[0].y, _past[1].y, share)) / EASE
	speed = (shown - place) / delta
	place = shown


func is_still() -> bool:
	return absf(speed) < STILL
