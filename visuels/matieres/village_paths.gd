class_name VillagePaths
extends RefCounted
## Dessine les sentiers d'un village dans une image que lit sol.gdshader : de chaque maison au marché, et du marché à
## la route la plus proche. Les pas passent où ils veulent : les sentiers ondulent, sans suivre la grille.

const PIXELS_PER_CELL: int = 6
## Demi-largeur du sentier, en mètres, puis largeur de son bord.
const HALF_WIDTH: float = 0.16
const EDGE: float = 0.34
const BEND: float = 0.55
const STEPS: int = 10
const HOUSE: StringName = &"house"
const MARKET: StringName = &"market"
## La porte d'une maison donne vers son avant (+X), un peu devant ses murs.
const DOOR: float = 0.7


## Image de toute la zone, noire hors des sentiers de `site`.
static func draw(zone: Zone, site: Rect2i) -> ImageTexture:
	var size: Vector2i = zone.size * PIXELS_PER_CELL
	var image: Image = Image.create_empty(size.x, size.y, false, Image.FORMAT_R8)
	for path: PackedVector2Array in find_paths(zone, site):
		for i: int in path.size() - 1:
			_draw_segment(image, path[i], path[i + 1])
	return ImageTexture.create_from_image(image)


## Lignes brisées, en cellules : le centre de la cellule (3, 2) est en (3, 2).
static func find_paths(zone: Zone, site: Rect2i) -> Array[PackedVector2Array]:
	var paths: Array[PackedVector2Array] = []
	var houses: PackedVector2Array = []
	var center: Vector2 = Rect2(site).get_center()
	for entry: Dictionary in zone.buildings:
		if not site.has_point(entry["cell"]):
			continue
		if entry["type"] == HOUSE:
			houses.append(Vector2(entry["cell"]) + Vector2(DOOR, 0.0).rotated(entry["rotation"] * PI / 2.0))
		elif entry["type"] == MARKET:
			center = Vector2(entry["cell"]) + Vector2(DOOR, 0.0).rotated(entry["rotation"] * PI / 2.0)
	for i: int in houses.size():
		paths.append(_bend(houses[i], center, BEND if i % 2 == 0 else -BEND))
	var gate: Vector2 = center
	for cell: Vector2i in zone.roads:
		if gate == center or center.distance_squared_to(cell) < center.distance_squared_to(gate):
			gate = cell
	if gate != center:
		paths.append(_bend(center, gate, BEND))
	return paths


static func _bend(from: Vector2, to: Vector2, bend: float) -> PackedVector2Array:
	var side: Vector2 = (to - from).orthogonal().normalized() * bend
	var path: PackedVector2Array = []
	for i: int in STEPS + 1:
		var share: float = float(i) / STEPS
		path.append(from.lerp(to, share) + side * sin(share * TAU) * minf(from.distance_to(to) / 5.0, 1.0))
	return path


static func _draw_segment(image: Image, from: Vector2, to: Vector2) -> void:
	var reach: Vector2 = Vector2.ONE * (HALF_WIDTH + EDGE)
	var first: Vector2i = Vector2i(((from.min(to) - reach + Vector2.ONE * 0.5) * PIXELS_PER_CELL).floor()).max(Vector2i.ZERO)
	var last: Vector2i = Vector2i(((from.max(to) + reach + Vector2.ONE * 0.5) * PIXELS_PER_CELL).ceil()).min(image.get_size() - Vector2i.ONE)
	for y: int in range(first.y, last.y + 1):
		for x: int in range(first.x, last.x + 1):
			var point: Vector2 = (Vector2(x, y) + Vector2.ONE * 0.5) / PIXELS_PER_CELL - Vector2.ONE * 0.5
			var away: float = Geometry2D.get_closest_point_to_segment(point, from, to).distance_to(point)
			var worn: float = 1.0 - smoothstep(HALF_WIDTH, HALF_WIDTH + EDGE, away)
			if worn > image.get_pixel(x, y).r:
				image.set_pixel(x, y, Color(worn, 0.0, 0.0))
