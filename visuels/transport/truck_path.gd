class_name TruckPath
extends RefCounted
## Place d'un camion à l'écran d'après sa position sur la ligne : il tient sa droite, arrondit les virages et fait
## demi-tour en repartant d'un quai.

## Écart entre le milieu de la route et celui du camion, en mètres.
const LANE: float = 0.24
## Distance regardée devant et derrière : arrondit les virages.
const REACH: float = 0.55
## Distance sur laquelle un camion fait demi-tour en quittant le quai.
const TURN: float = 1.4


## `position` : en cellules, comme Truck.position, mais peut dépasser un tour ou être négative.
static func get_transform(road: Array[Vector2i], position: float) -> Transform3D:
	var length: float = road.size() - 1.0
	var place: float = fposmod(position, 2.0 * length)
	var is_back: bool = place >= length
	var along: float = 2.0 * length - place if is_back else place
	var behind: Vector2 = _sample(road, along - REACH)
	var ahead: Vector2 = _sample(road, along + REACH)
	var heading: float = (ahead - behind).angle()
	if is_back:
		heading += PI
	# Chaque sens commence par un demi-tour : le camion quitte le sens d'avant.
	var since_dock: float = place - length if is_back else place
	heading -= PI * (1.0 - smoothstep(0.0, TURN, since_dock))
	var center: Vector2 = (behind + ahead) / 2.0 + Vector2.from_angle(heading + PI / 2.0) * LANE
	return Transform3D(Basis(Vector3.UP, -heading), Vector3(center.x, 0.0, center.y))


# Point du milieu de la route. Au-delà des bouts, la route continue tout droit : le camion garde sa distance.
static func _sample(road: Array[Vector2i], along: float) -> Vector2:
	var index: int = clampi(floori(along), 0, road.size() - 2)
	return Vector2(road[index]).lerp(Vector2(road[index + 1]), along - index)
