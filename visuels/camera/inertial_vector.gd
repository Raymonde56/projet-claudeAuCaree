class_name InertialVector
extends RefCounted
## Valeur 2D poussée par une commande, qui accélère puis glisse.
##
## La solution exacte de l'accélération est utilisée : le trajet est le même à 30 ou à 144 images par seconde.

## Mémoire de la vitesse du geste de souris, par seconde. Une souris immobile avant de lâcher annule l'élan.
const DRAG_MEMORY: float = 18.0

var value: Vector2
var velocity: Vector2 = Vector2.ZERO

var _dragged: Vector2 = Vector2.ZERO


## Déplacement direct à la souris, appliqué tel quel au prochain `advance_drag`.
func drag(offset: Vector2) -> void:
	_dragged += offset


## La valeur suit la souris ; la vitesse du geste est retenue pour l'élan.
func advance_drag(delta: float) -> void:
	value += _dragged
	velocity = velocity.lerp(_dragged / delta, 1.0 - exp(-DRAG_MEMORY * delta))
	_dragged = Vector2.ZERO


## Rejoint la vitesse voulue. `rate` : accélération s'il y a une commande, friction sinon.
func advance(delta: float, wanted: Vector2, rate: float) -> void:
	_dragged = Vector2.ZERO
	var decay: float = exp(-rate * delta)
	value += wanted * delta + (velocity - wanted) * (1.0 - decay) / rate
	velocity = wanted + (velocity - wanted) * decay


## Rejoint une valeur et s'y arrête, sans la dépasser depuis l'arrêt (ressort à amortissement critique).
func advance_toward(delta: float, target: Vector2, stiffness: float) -> void:
	_dragged = Vector2.ZERO
	var decay: float = exp(-stiffness * delta)
	var offset: Vector2 = value - target
	var push: Vector2 = velocity + stiffness * offset
	value = target + (offset + push * delta) * decay
	velocity = (velocity - stiffness * push * delta) * decay
