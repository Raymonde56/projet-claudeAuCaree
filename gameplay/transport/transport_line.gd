class_name TransportLine
extends RefCounted
## Une ligne de camions entre deux quais, et la route qu'elle suit.

var id: int
var from: Building
var to: Building
## Cellules de route, du quai de départ au quai d'arrivée.
var road: Array[Vector2i] = []
var trucks: Array[Truck] = []


## Longueur du trajet, en cellules.
func get_length() -> float:
	return road.size() - 1.0


func count_self_driven() -> int:
	return trucks.filter(func(truck: Truck) -> bool: return truck.is_self_driven).size()


## Vrai si aucun camion de la ligne n'est à moins de `margin` cellules de celle-ci, à l'aller comme au retour.
func is_clear(cell: Vector2i, margin: float) -> bool:
	var index: int = road.find(cell)
	if index < 0:
		return true
	return trucks.all(func(truck: Truck) -> bool:
		return absf(truck.position - index) >= margin and absf(2.0 * get_length() - truck.position - index) >= margin)
