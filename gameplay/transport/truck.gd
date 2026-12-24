class_name Truck
extends RefCounted
## Un camion et sa cargaison. Lecture seule en dehors de TransportSystem.

## Sans ligne : il attend sur place.
const PARKED: StringName = &"parked"
## En route à vide vers le quai de chargement.
const RETURNING: StringName = &"returning"
const LOADING: StringName = &"loading"
const HAULING: StringName = &"hauling"
const UNLOADING: StringName = &"unloading"
const LEAVING: StringName = &"leaving"

var state: StringName = PARKED
## Ressources à bord, dans l'ordre du chargement.
var cargo: Array[StringName] = []
var path: TruckPath
## Place du milieu du camion sur son trajet, et la même au tick d'avant : le rendu passe de l'une à l'autre.
var distance: float = 0.0
var previous_distance: float = 0.0
var speed: float = 0.0
## Place de quai où il est arrêté, ou vers laquelle il roule.
var bay: RoadMap.Bay
## Secondes passées à l'arrêt sans rien charger ni décharger.
var idle_seconds: float = 0.0
## Avance vers le prochain item chargé ou déchargé, en secondes.
var handling: float = 0.0


func is_moving() -> bool:
	return state in [RETURNING, HAULING, LEAVING]


## Milieu du camion entre deux ticks, `share` de 0 à 1.
func get_distance(share: float) -> float:
	return lerpf(previous_distance, distance, share)
