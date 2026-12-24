class_name Truck
extends RefCounted
## Un camion d'une ligne. `position` fait le tour de la ligne en cellules : 0 au quai de départ, la longueur de la
## route au quai d'arrivée, le double de retour au départ.

const WAITING: StringName = &"waiting"
const LOADING: StringName = &"loading"
const LOADED: StringName = &"loaded"
const UNLOADING: StringName = &"unloading"
const RETURNING: StringName = &"returning"
const STATES: Array[StringName] = [WAITING, LOADING, LOADED, UNLOADING, RETURNING]

var id: int
## WAITING : acheté, pas encore sur la route.
var state: StringName = WAITING
var position: float = 0.0
## Conduit par l'IA : ni salaire ni grève, mais un conducteur remplacé.
var is_self_driven: bool = false
## Saboté : il reste sur place avec son chargement, et bloque ceux qui le suivent.
var is_broken: bool = false
## Temps passé immobile sur la route, hors des quais.
var still_seconds: float = 0.0
## Position au tick d'avant, pour que le rendu interpole.
var last_position: float = 0.0
## Temps passé au quai.
var docked_seconds: float = 0.0
## Ressource -> quantité.
var cargo: Dictionary[StringName, int] = {}


func count_cargo() -> int:
	var total: int = 0
	for amount: int in cargo.values():
		total += amount
	return total


func is_docked() -> bool:
	return state == LOADING or state == UNLOADING


func is_on_road() -> bool:
	return state == LOADED or state == RETURNING


func save_state() -> Dictionary:
	return {"id": id, "state": state, "position": position, "docked_seconds": docked_seconds, "cargo": cargo,
			"is_self_driven": is_self_driven, "is_broken": is_broken, "still_seconds": still_seconds}
