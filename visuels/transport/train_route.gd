class_name TrainRoute
extends RefCounted
## Trajet d'un train dans les lieux : la voie principale, et devant chaque gare sa voie d'évitement avec deux aiguillages.
## Le train ne tourne pas : il va et revient, toujours dans le même sens.

## Moitié de voie droite devant une gare : un train entier y tient. Puis longueur d'un aiguillage.
const STRAIGHT: float = 3.7
const SWITCH: float = 3.2

var length: float

var _start: Vector2
var _along: Vector2
var _out: Vector2


func _init(line: TransportLine) -> void:
	length = line.get_length()
	_out = line.from.get_direction()
	_start = Vector2(line.from.cell) + _out
	_along = Vector2(line.to.cell - line.from.cell).normalized()


## Distance à la gare de départ pour une position de train (Truck.position), qui compte l'aller puis le retour.
func get_reach(position: float) -> float:
	var place: float = fposmod(position, 2.0 * length)
	return minf(place, 2.0 * length - place)


## Point de la voie à cette distance de la gare de départ ; elle se prolonge derrière les deux gares.
func get_point(reach: float) -> Vector2:
	return _start + _along * reach + _out * minf(get_shift(absf(reach)), get_shift(absf(reach - length)))


## Écart avec la voie d'évitement, de 0 devant la gare à 1 sur la voie principale.
static func get_shift(distance: float, straight: float = STRAIGHT, switch: float = SWITCH) -> float:
	return smoothstep(straight, straight + switch, distance)
