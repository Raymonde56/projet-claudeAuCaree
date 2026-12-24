class_name RegionPlan
extends RefCounted
## Où se trouve chaque chose sur la feuille de la région : lieux, routes, camions. Se teste sans affichage.
##
## La simulation reste une seule grille ; la feuille la replie. Une position de camion entre deux sites, mesurée d'ouest
## en est, devient une part de la route dessinée entre ces deux lieux.

const SHEET: Vector2 = Vector2(160, 90)
## Taille d'une cellule sur la feuille.
const CELL: float = 1.0
## Marge d'un site où le centre de la vue peut aller : sa cour comprise.
const PLACE_MARGIN: float = 3.0

var places: Array[Vector2] = []
var sites: PackedInt32Array = []
var roads: Array[PackedVector2Array] = []
var road_ends: Array[Vector2i] = []
var rails: Array[PackedVector2Array] = []

var _zone: Zone


func _init(zone: Zone) -> void:
	_zone = zone
	for entry: Dictionary in zone.region.get("places", []):
		sites.append(int(entry["site"]))
		places.append(Vector2(JsonFile.to_cell(entry["at"])))
	for entry: Dictionary in zone.region.get("roads", []):
		road_ends.append(Vector2i(int(entry["from"]), int(entry["to"])))
		roads.append(_soften(entry["points"]))
	for entry: Dictionary in zone.region.get("rails", []):
		rails.append(_soften(entry["points"]))


func get_site(place: int) -> Rect2i:
	return _zone.sites[sites[place]]


func get_title(place: int) -> String:
	return _zone.site_names[sites[place]]


func is_quarry(place: int) -> bool:
	return _zone.site_kinds[sites[place]] == Zone.QUARRY_KIND


func is_village(place: int) -> bool:
	return _zone.site_kinds[sites[place]] == Zone.VILLAGE_KIND


## Cadre du lieu sur la feuille.
func get_frame(place: int) -> Rect2:
	var size: Vector2 = Vector2(get_site(place).size) * CELL
	return Rect2(places[place] - size / 2.0, size)


## Une cellule d'un site, sur la feuille.
func get_spot(place: int, cell: Vector2i) -> Vector2:
	return get_frame(place).position + (Vector2(cell - get_site(place).position) + Vector2.ONE * 0.5) * CELL


## Lieu dont le cadre, un peu élargi, contient ce point de la feuille, ou -1.
func find_place(point: Vector2, margin: float = 1.5) -> int:
	for place: int in places.size():
		if get_frame(place).grow(margin).has_point(point):
			return place
	return -1


func find_place_of_site(site: int) -> int:
	return sites.find(site)


## Lieu le plus proche d'un point du sol.
func find_nearest(point: Vector2) -> int:
	var best: int = 0
	for place: int in places.size():
		if _get_gap(place, point) < _get_gap(best, point):
			best = place
	return best


## Là où le centre de la vue reste quand on est dans ce lieu, en mètres.
func get_view_bounds(place: int) -> Rect2:
	var site: Rect2 = Rect2(get_site(place))
	return Rect2(site.position, site.size - Vector2.ONE).grow(PLACE_MARGIN)


## Point de la feuille où montrer un camion qui roule en `cell`, et sa direction vers l'est de la route.
## Transform2D.IDENTITY hors des routes connues.
func find_road_place(cell: Vector2) -> Transform2D:
	for i: int in roads.size():
		var from: Rect2 = Rect2(get_site(road_ends[i].x))
		var to: Rect2 = Rect2(get_site(road_ends[i].y))
		var share: float = inverse_lerp(from.end.x, to.position.x, cell.x)
		if share >= 0.0 and share <= 1.0:
			return walk(_trim(i), share)
	return Transform2D.IDENTITY


## Où montrer un camion à cette position de sa ligne, tourné vers l'avant, ou IDENTITY tant qu'il est dans un lieu.
func find_truck_place(line: TransportLine, position: float) -> Transform2D:
	var length: float = line.get_length()
	var is_back: bool = position > length
	var at: float = 2.0 * length - position if is_back else position
	var index: int = clampi(int(at), 0, line.road.size() - 2)
	var from: Vector2i = line.road[index]
	var next: Vector2i = line.road[index + 1]
	var place: Transform2D = find_road_place(Vector2(from).lerp(Vector2(next), at - index))
	if place == Transform2D.IDENTITY:
		return place
	var goes_west: bool = (line.road.back().x < line.road.front().x) != is_back
	return Transform2D(place.get_rotation() + PI, place.origin) if goes_west else place


## Gisements d'un lieu, comptés par quatre cellules.
func count_deposits(place: int) -> int:
	var cells: int = 0
	for deposits: Dictionary[Vector2i, bool] in [_zone.deposits, _zone.silicon_deposits]:
		for cell: Vector2i in deposits:
			cells += 1 if get_site(place).has_point(cell) else 0
	return ceili(cells / 4.0)


## Point et direction à cette part de la longueur d'un tracé.
static func walk(path: PackedVector2Array, share: float) -> Transform2D:
	var left: float = get_length(path) * share
	for i: int in path.size() - 1:
		var step: Vector2 = path[i + 1] - path[i]
		if left <= step.length() or i == path.size() - 2:
			return Transform2D(step.angle(), path[i] + step.normalized() * left)
		left -= step.length()
	return Transform2D.IDENTITY


static func get_length(path: PackedVector2Array) -> float:
	var length: float = 0.0
	for i: int in path.size() - 1:
		length += path[i].distance_to(path[i + 1])
	return length


# La partie visible d'une route : elle sort de sous les cadres de ses deux lieux.
func _trim(road: int) -> PackedVector2Array:
	var path: PackedVector2Array = []
	for point: Vector2 in roads[road]:
		if not get_frame(road_ends[road].x).has_point(point) and not get_frame(road_ends[road].y).has_point(point):
			path.append(point)
	return path if path.size() > 1 else roads[road]


func _get_gap(place: int, point: Vector2) -> float:
	var site: Rect2 = Rect2(get_site(place))
	return (site.position - point).max(point - site.end).max(Vector2.ZERO).length()


static func _soften(source: Array) -> PackedVector2Array:
	var curve: Curve2D = Curve2D.new()
	curve.bake_interval = 1.0
	for i: int in source.size():
		var before: Vector2 = Vector2(JsonFile.to_cell(source[maxi(i - 1, 0)]))
		var after: Vector2 = Vector2(JsonFile.to_cell(source[mini(i + 1, source.size() - 1)]))
		var pull: Vector2 = (after - before) / 6.0
		curve.add_point(Vector2(JsonFile.to_cell(source[i])), -pull, pull)
	return curve.get_baked_points()
