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


## Distance d'un camion au quai le plus proche, le long de la route.
func get_dock_distance(truck: Truck) -> float:
	var place: float = fposmod(truck.position, get_length())
	return minf(place, get_length() - place)


## Milieu de la route là où se trouve le camion, en cellules.
func get_truck_point(truck: Truck) -> Vector2:
	var place: float = clampf(get_length() - absf(truck.position - get_length()), 0.0, get_length())
	var index: int = mini(int(place), road.size() - 2)
	return Vector2(road[index]).lerp(road[index + 1], place - index)


func count_self_driven() -> int:
	return trucks.filter(func(truck: Truck) -> bool: return truck.is_self_driven).size()


func count_broken() -> int:
	return trucks.filter(func(truck: Truck) -> bool: return truck.is_broken).size()


## Vrai si aucun camion de la ligne n'est à moins de `margin` cellules de celle-ci, à l'aller comme au retour.
func is_clear(cell: Vector2i, margin: float) -> bool:
	var index: int = road.find(cell)
	if index < 0:
		return true
	return trucks.all(func(truck: Truck) -> bool:
		return absf(truck.position - index) >= margin and absf(2.0 * get_length() - truck.position - index) >= margin)
