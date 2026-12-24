class_name Saboteur
extends Visitor
## Un habitant venu couper un câble, détruire une machine ou mettre un camion en panne.

const CUTTING: StringName = &"cutting"
const BREAKING: StringName = &"breaking"
const FLEEING: StringName = &"fleeing"
const STATES: Array[StringName] = [APPROACHING, CUTTING, BREAKING, FLEEING]

## Câble visé, ou null.
var link: NetworkLink
## Machine ou générateur visé, ou null.
var building: Building
## Camion visé, ou null.
var truck: Truck
## Secondes de travail avant que sa cible cède.
var work_left: float = 0.0


## Vrai s'il vient avec une masse, et non avec une pince.
func is_breaker() -> bool:
	return building != null or truck != null
