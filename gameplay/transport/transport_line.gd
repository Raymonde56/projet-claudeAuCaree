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
