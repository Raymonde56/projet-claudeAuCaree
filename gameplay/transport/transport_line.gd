class_name TransportLine
extends RefCounted
## Une ligne de camions entre deux quais, ou un train entre deux gares, et le chemin qu'elle suit.

var id: int
var from: Building
var to: Building
## Réglages de ses véhicules.
var spec: VehicleSpec
var is_rail: bool = false
## Cellules de route ou de voie, du quai de départ au quai d'arrivée.
var road: Array[Vector2i] = []
var trucks: Array[Truck] = []


## Longueur du trajet, en cellules.
func get_length() -> float:
	return road.size() - 1.0
