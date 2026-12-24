class_name RoadMap
extends RefCounted
## Routes d'une zone : voies à sens unique, places de quai et dalles où l'on construit.
## Une voie va d'un croisement à un autre ; deux bouts au même endroit sont le même croisement.

## Place de quai : le bâtiment, et le bout de voie qui passe devant lui.
class Bay extends RefCounted:
	var dock: Vector2i
	## Rotation d'un quai posé ici : son arrière touche la voie.
	var rotation_steps: int
	## Voie d'accès, du croisement d'avant au croisement d'après.
	var points: PackedVector2Array
	## Milieu du camion quand il est à quai.
	var stop: Vector2


## Terrain bétonné où l'on construit. Tout le reste n'est que terre et routes.
class Slab extends RefCounted:
	var title: String
	var area: Rect2i


const SCHEMA: Dictionary = {
	"entry": JsonFile.CELL,
	"exit": JsonFile.CELL,
	"slabs": {JsonFile.ANY: {"title": TYPE_STRING, "cell": JsonFile.CELL, "size": JsonFile.CELL}},
	"yards": {JsonFile.ANY: {"place": JsonFile.CELL, "size": JsonFile.CELL}},
	"lanes": {JsonFile.ANY: {JsonFile.ANY: JsonFile.CELL}},
	"bays": {JsonFile.ANY: {"dock": JsonFile.CELL, "rotation": TYPE_FLOAT, "stop": JsonFile.CELL, "points": {JsonFile.ANY: JsonFile.CELL}}},
}
const ON_ROAD: StringName = &"on_road"
const OFF_SLAB: StringName = &"off_slab"
const NEEDS_BAY: StringName = &"needs_bay"
const VALID: StringName = &"valid"
## Demi-largeur d'une voie, en cellules.
const HALF_WIDTH: float = 0.5
## Une cellule est prise par la route si son milieu est plus près que cela de l'axe d'une voie.
const BLOCKED_DISTANCE: float = 0.95
## Deux points plus proches que cela sont le même croisement.
const SNAP: float = 0.01

var entry: Vector2
var exit: Vector2
var slabs: Array[Slab] = []
## Cours goudronnées devant les quais : elles réunissent la voie et les places.
var yards: Array[Rect2] = []
var lanes: Array[PackedVector2Array] = []
var bays: Array[Bay] = []

var _road_cells: Dictionary[Vector2i, bool] = {}
var _bay_by_cell: Dictionary[Vector2i, Bay] = {}


static func read(values: Dictionary, size: Vector2i, errors: Array[String]) -> RoadMap:
	var count: int = errors.size()
	JsonFile.check(values, SCHEMA, "roads", errors)
	if errors.size() > count:
		return null
	var roads: RoadMap = RoadMap.new()
	roads.entry = _to_point(values["entry"])
	roads.exit = _to_point(values["exit"])
	for entry_values: Dictionary in values["slabs"]:
		var slab: Slab = Slab.new()
		slab.title = entry_values["title"]
		slab.area = Rect2i(JsonFile.to_cell(entry_values["cell"]), JsonFile.to_cell(entry_values["size"]))
		roads.slabs.append(slab)
	for yard: Dictionary in values["yards"]:
		roads.yards.append(Rect2(_to_point(yard["place"]), _to_point(yard["size"])))
	for lane: Array in values["lanes"]:
		roads.lanes.append(_to_points(lane))
	for bay_values: Dictionary in values["bays"]:
		var bay: Bay = Bay.new()
		bay.dock = JsonFile.to_cell(bay_values["dock"])
		bay.rotation_steps = int(bay_values["rotation"])
		bay.stop = _to_point(bay_values["stop"])
		bay.points = _to_points(bay_values["points"])
		roads.bays.append(bay)
		roads._bay_by_cell[bay.dock] = bay
	roads._mark_road_cells(size)
	roads._check(errors)
	return roads


func get_bay(cell: Vector2i) -> Bay:
	return _bay_by_cell.get(cell)


func is_road(cell: Vector2i) -> bool:
	return _road_cells.has(cell)


func is_on_slab(cell: Vector2i) -> bool:
	return slabs.any(func(slab: Slab) -> bool: return slab.area.has_point(cell))


## Dit si le terrain accepte ce bâtiment. Le réseau de l'IA se pose partout, sauf sur la route.
func check_ground(type: BuildingType, cell: Vector2i) -> StringName:
	if type.kind == BuildingType.Kind.DOCK:
		return VALID if get_bay(cell) != null else NEEDS_BAY
	if is_road(cell):
		return ON_ROAD
	return VALID if type.kind == BuildingType.Kind.NETWORK or is_on_slab(cell) else OFF_SLAB


## Plus court chemin d'un croisement à l'autre, les deux bouts compris. Vide si aucune voie n'y mène.
func find_way(from: Vector2, to: Vector2) -> PackedVector2Array:
	var best: Dictionary[Vector2, float] = {_snap(from): 0.0}
	var ways: Dictionary[Vector2, PackedVector2Array] = {_snap(from): PackedVector2Array([from])}
	var open: Array[Vector2] = [_snap(from)]
	while not open.is_empty():
		open.sort_custom(func(a: Vector2, b: Vector2) -> bool: return best[a] > best[b])
		var here: Vector2 = open.pop_back()
		if here == _snap(to):
			return ways[here]
		for lane: PackedVector2Array in lanes:
			if _snap(lane[0]) != here:
				continue
			var end: Vector2 = _snap(lane[-1])
			var length: float = best[here] + _measure(lane)
			if length >= best.get(end, INF):
				continue
			best[end] = length
			ways[end] = ways[here] + lane.slice(1)
			if not end in open:
				open.append(end)
	return PackedVector2Array()


func _mark_road_cells(size: Vector2i) -> void:
	var axes: Array[PackedVector2Array] = lanes.duplicate()
	for bay: Bay in bays:
		axes.append(bay.points)
	for axis: PackedVector2Array in axes:
		for i: int in axis.size() - 1:
			var area: Rect2 = Rect2(axis[i], Vector2.ZERO).expand(axis[i + 1]).grow(BLOCKED_DISTANCE)
			for x: int in range(maxi(ceili(area.position.x), 0), mini(floori(area.end.x) + 1, size.x)):
				for y: int in range(maxi(ceili(area.position.y), 0), mini(floori(area.end.y) + 1, size.y)):
					var near: Vector2 = Geometry2D.get_closest_point_to_segment(Vector2(x, y), axis[i], axis[i + 1])
					if near.distance_to(Vector2(x, y)) < BLOCKED_DISTANCE:
						_road_cells[Vector2i(x, y)] = true


# Un camion doit pouvoir entrer, desservir chaque quai et repartir.
func _check(errors: Array[String]) -> void:
	for lane: PackedVector2Array in lanes:
		if lane.size() < 2:
			errors.append("roads > une voie a moins de deux points")
			return
	for bay: Bay in bays:
		if bay.points.size() < 2:
			errors.append("roads > la place de quai %s n'a pas de voie" % bay.dock)
		elif find_way(entry, bay.points[0]).is_empty() or find_way(bay.points[-1], exit).is_empty():
			errors.append("roads > aucun camion ne peut desservir la place %s" % bay.dock)
		if is_road(bay.dock) or not is_on_slab(bay.dock):
			errors.append("roads > la place %s doit être sur une dalle, à côté de la route" % bay.dock)


static func _measure(points: PackedVector2Array) -> float:
	var length: float = 0.0
	for i: int in points.size() - 1:
		length += points[i].distance_to(points[i + 1])
	return length


static func _snap(point: Vector2) -> Vector2:
	return point.snappedf(SNAP)


static func _to_point(value: Array) -> Vector2:
	return Vector2(value[0], value[1])


static func _to_points(values: Array) -> PackedVector2Array:
	var points: PackedVector2Array = []
	for value: Array in values:
		points.append(_to_point(value))
	return points
