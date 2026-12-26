class_name OpenLand
extends Node3D
## Campagne autour des lieux d'une région : collines, arbres nus et ruines hors de la carte, herbes et pierres basses
## entre les sites. Rien de haut là où un câble peut passer, et ce qui pousse sur une cellule part dès qu'on y construit.

const TREE: StringName = &"bare_tree"
const RUIN: StringName = &"ruined_house"
const TUFT: StringName = &"grass_tuft"
const BUSH: StringName = &"dry_bush"
const STONE: StringName = &"field_stone"
const PICK_SEED: int = 31

## Le relief va jusqu'à cette distance de la carte, au bord du sol plat ; un point tous les STEP mètres.
const REACH: float = 58.0
const STEP: float = 1.0
## Hauteur des collines au nord et au sud : la caméra regarde d'ordinaire vers le nord, rien ne doit la gêner au sud.
const NORTH_HEIGHT: float = 11.0
const SOUTH_HEIGHT: float = 6.0
## Distance sur laquelle une colline prend sa hauteur : assez longue pour que la caméra basse reste au-dessus.
const RISE: float = 34.0
const HILL_FREQUENCY: float = 0.035
const HILL_FLOOR: float = 0.3
## Terrain laissé plat autour de la carte, puis autour d'un site selon son décor (gradins d'une carrière, abords d'un village).
const MAP_MARGIN: float = 1.0
const SITE_MARGINS: Dictionary[StringName, float] = {Zone.QUARRY_KIND: 11.0, Zone.VILLAGE_KIND: 9.5}
const SITE_MARGIN: float = 2.0
## Distance à une route ou une voie, qui se prolongent hors de la carte : plat, puis à toute sa hauteur.
const WAY_FLAT: Vector2 = Vector2(1.5, 12.0)
## Le terrain plat se cache sous le sol au lieu de clignoter avec lui.
const SUNK: float = -0.06
const LOWEST: float = 0.03
## Largeur d'un morceau : la caméra ne dessine que ceux qu'elle voit.
const TILE: float = 30.0

## Essais par morceau de terrain, et part gardée là où poussent les bosquets.
const TREE_TRIES: int = 40
const GROVE_FREQUENCY: float = 0.05
const GROVE_THRESHOLD: float = -0.05
const TREE_ROOM: float = 1.9
const TREE_SIZES: Vector2 = Vector2(0.85, 1.6)
const RUIN_SHARE: float = 0.3
const RUIN_ROOM: float = 3.0
const RUIN_SIZE: float = 0.8
## Hors de la carte, distance au bord où commencent les arbres.
const TREE_EDGE: float = 1.6
## Herbes et pierres : essais par morceau, dans la carte et autour d'elle.
const LOW_TRIES: int = 330
const LOW_EDGE: float = 13.0
const TUFT_SIZES: Vector2 = Vector2(0.8, 1.5)
const BUSH_SIZES: Vector2 = Vector2(0.7, 1.2)
const STONE_SIZES: Vector2 = Vector2(0.35, 1.15)
const BUSH_SHARE: float = 0.14
const STONE_SHARE: float = 0.07
## Les plantes basses ne se dessinent pas de plus loin, en mètres.
const LOW_RANGE: float = 62.0
const WAY_ROOM: float = 0.45

var _factory: FactorySystem
var _ways: Dictionary[Vector2i, bool]
var _map: Rect2
## Routes et voies hors de la carte, en rectangles.
var _outer_ways: Array[Rect2] = []
var _hills: FastNoiseLite = FastNoiseLite.new()
var _groves: FastNoiseLite = FastNoiseLite.new()
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _tall_places: PackedVector2Array = []
## Cellule -> plantes basses qui s'y trouvent, sous la forme [MultiMesh, rang].
var _low_places: Dictionary[Vector2i, Array] = {}


## `ways` : cellules de route, y compris celles qui dépassent de la carte. `soil` : matière du sol.
func setup(factory: FactorySystem, ways: Dictionary[Vector2i, bool], material: Material, soil: Material) -> void:
	_factory = factory
	_ways = ways.merged(factory.zone.rails)
	_map = Rect2(-Vector2.ONE * 0.5, factory.zone.size)
	_find_outer_ways(ways)
	_hills.seed = PICK_SEED
	_hills.frequency = HILL_FREQUENCY
	_hills.fractal_octaves = 3
	_groves.seed = PICK_SEED + 1
	_groves.frequency = GROVE_FREQUENCY
	_random.seed = PICK_SEED
	var land: Rect2 = _map.grow(REACH)
	var tiles: Vector2i = Vector2i((land.size / TILE).ceil())
	for x: int in tiles.x:
		for y: int in tiles.y:
			var tile: Rect2 = Rect2(land.position + Vector2(x, y) * TILE, Vector2.ONE * TILE)
			_build_hills(tile, soil)
			_plant_tall(tile, material)
			_plant_low(tile, material)
	Events.building_placed.connect(func(_id: int, _type: StringName, cell: Vector2i, _steps: int) -> void: clear_cell(cell))


## Hauteur du sol, 0 sur la carte et près des sites, des routes et des voies.
func get_height(point: Vector2) -> float:
	var free: float = _get_distance(_map, point) - MAP_MARGIN
	for index: int in _factory.zone.sites.size():
		var site: Rect2 = Rect2(_factory.zone.sites[index])
		site.position -= Vector2.ONE * 0.5
		free = minf(free, _get_distance(site, point) - SITE_MARGINS.get(_factory.zone.site_kinds[index], SITE_MARGIN))
	if free <= 0.0:
		return 0.0
	var top: float = NORTH_HEIGHT if point.y < _map.get_center().y else SOUTH_HEIGHT
	var hill: float = HILL_FLOOR + (1.0 - HILL_FLOOR) * clampf(_hills.get_noise_2dv(point) + 0.5, 0.0, 1.0)
	return top * hill * smoothstep(0.0, RISE, free) * smoothstep(WAY_FLAT.x, WAY_FLAT.y, _get_way_distance(point))


## Arbres et ruines, tous hors de la carte.
func get_tall_places() -> PackedVector2Array:
	return _tall_places


## Cellules où il reste une plante ou une pierre.
func get_low_cells() -> Array[Vector2i]:
	return _low_places.keys()


## La cellule vient d'être construite.
func clear_cell(cell: Vector2i) -> void:
	for place: Array in _low_places.get(cell, []):
		(place[0] as MultiMesh).set_instance_transform(place[1], Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	_low_places.erase(cell)


# --- Relief ---

func _build_hills(tile: Rect2, soil: Material) -> void:
	var count: int = int(TILE / STEP) + 1
	var heights: PackedFloat32Array = []
	for y: int in count + 1:
		for x: int in count + 1:
			heights.append(get_height(tile.position + Vector2(x, y) * STEP))
	var points: PackedVector3Array = []
	var normals: PackedVector3Array = []
	var highest: float = 0.0
	for y: int in count:
		for x: int in count:
			var corner: int = y * (count + 1) + x
			var height: float = heights[corner]
			highest = maxf(highest, height)
			points.append(Vector3(tile.position.x + x * STEP, height if height > LOWEST else SUNK, tile.position.y + y * STEP))
			normals.append(Vector3(height - heights[corner + 1], STEP, height - heights[corner + count + 1]).normalized())
	if highest <= LOWEST:
		return
	var indices: PackedInt32Array = []
	for y: int in count - 1:
		for x: int in count - 1:
			var corner: int = y * count + x
			indices.append_array([corner, corner + 1, corner + count + 1, corner, corner + count + 1, corner + count])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, soil)
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


# --- Plantes ---

func _plant_tall(tile: Rect2, material: Material) -> void:
	var trees: Array[Transform3D] = []
	var ruins: Array[Transform3D] = []
	if _random.randf() < RUIN_SHARE:
		var ruin: Vector2 = _pick(tile)
		if _is_wild(ruin, RUIN_ROOM):
			ruins.append(_place(ruin, RUIN_SIZE))
			_tall_places.append(ruin)
	for i: int in TREE_TRIES:
		var tree: Vector2 = _pick(tile)
		if _groves.get_noise_2dv(tree) > GROVE_THRESHOLD and _is_wild(tree, TREE_ROOM):
			trees.append(_place(tree, _random.randf_range(TREE_SIZES.x, TREE_SIZES.y)))
			_tall_places.append(tree)
	_add(TREE, trees, material)
	_add(RUIN, ruins, material)


func _plant_low(tile: Rect2, material: Material) -> void:
	var places: Dictionary[StringName, Array] = {TUFT: [], BUSH: [], STONE: []}
	for i: int in LOW_TRIES:
		var point: Vector2 = _pick(tile)
		if _get_distance(_map, point) > LOW_EDGE or not _is_open(point):
			continue
		var draw: float = _random.randf()
		if draw < STONE_SHARE:
			places[STONE].append(_place(point, _random.randf_range(STONE_SIZES.x, STONE_SIZES.y)))
		elif draw < STONE_SHARE + BUSH_SHARE:
			places[BUSH].append(_place(point, _random.randf_range(BUSH_SIZES.x, BUSH_SIZES.y)))
		elif _groves.get_noise_2dv(point * 3.0) > GROVE_THRESHOLD:
			places[TUFT].append(_place(point, _random.randf_range(TUFT_SIZES.x, TUFT_SIZES.y)))
	for model: StringName in places:
		var typed: Array[Transform3D] = []
		typed.assign(places[model])
		var copies: MultiMeshInstance3D = _add(model, typed, material)
		if copies == null:
			continue
		copies.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		copies.visibility_range_end = LOW_RANGE
		for rank: int in typed.size():
			var cell: Vector2i = Vector2i(Vector2(typed[rank].origin.x, typed[rank].origin.z).round())
			if _factory.zone.contains(cell):
				_low_places.get_or_add(cell, []).append([copies.multimesh, rank])


func _add(model: StringName, places: Array[Transform3D], material: Material) -> MultiMeshInstance3D:
	if places.is_empty():
		return null
	var copies: MultiMesh = SiteBorders.add_copies(self, model, material)
	SiteBorders.set_places(copies, places)
	return get_child(-1)


func _pick(tile: Rect2) -> Vector2:
	return tile.position + Vector2(_random.randf(), _random.randf()) * tile.size


# Place d'un arbre ou d'une ruine : hors de la carte, loin des sites, des voies et de ses voisins.
func _is_wild(point: Vector2, room: float) -> bool:
	if _get_distance(_map, point) < maxf(TREE_EDGE, room * 0.5) or not _map.grow(REACH).has_point(point) or _get_way_distance(point) < room:
		return false
	for index: int in _factory.zone.sites.size():
		var margin: float = SITE_MARGINS.get(_factory.zone.site_kinds[index], SITE_MARGIN) + room * 0.5
		if _get_distance(Rect2(_factory.zone.sites[index]), point + Vector2.ONE * 0.5) < margin:
			return false
	for other: Vector2 in _tall_places:
		if other.distance_squared_to(point) < room * room:
			return false
	return true


# Place d'une plante basse : ni sur un site, ni sur une voie, ni sous un bâtiment.
func _is_open(point: Vector2) -> bool:
	for index: int in _factory.zone.sites.size():
		var kind: StringName = _factory.zone.site_kinds[index]
		var margin: float = SITE_MARGINS[kind] if kind == Zone.QUARRY_KIND and not _factory.zone.contains(Vector2i(point.round())) else 0.8
		if _get_distance(Rect2(_factory.zone.sites[index]), point + Vector2.ONE * 0.5) < margin:
			return false
	return not _is_near_way(point) and _factory.get_building_at(Vector2i(point.round())) == null


func _place(point: Vector2, size: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * size), Vector3(point.x, get_height(point), point.y))


# Ce qui sort de la carte : la voie ferrée, sans fin à l'est et à l'ouest, et les cours où les camions font demi-tour.
func _find_outer_ways(roads: Dictionary[Vector2i, bool]) -> void:
	var rails: Array[Vector2i] = _factory.zone.rails.keys()
	if not rails.is_empty():
		_outer_ways.append(_bound(rails).grow_side(SIDE_LEFT, REACH).grow_side(SIDE_RIGHT, REACH))
	var pending: Array[Vector2i] = roads.keys().filter(func(cell: Vector2i) -> bool: return not _factory.zone.contains(cell))
	while not pending.is_empty():
		var yard: Array[Vector2i] = [pending.pop_back()]
		var index: int = 0
		while index < yard.size():
			for direction: Vector2i in Building.DIRECTIONS:
				if pending.has(yard[index] + direction):
					pending.erase(yard[index] + direction)
					yard.append(yard[index] + direction)
			index += 1
		_outer_ways.append(_bound(yard))


static func _bound(cells: Array[Vector2i]) -> Rect2:
	var bounds: Rect2 = Rect2(Vector2(cells[0]) - Vector2.ONE * 0.5, Vector2.ONE)
	for cell: Vector2i in cells:
		bounds = bounds.merge(Rect2(Vector2(cell) - Vector2.ONE * 0.5, Vector2.ONE))
	return bounds


func _get_way_distance(point: Vector2) -> float:
	var nearest: float = INF
	for way: Rect2 in _outer_ways:
		nearest = minf(nearest, _get_distance(way, point))
	return nearest


func _is_near_way(point: Vector2) -> bool:
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		if _ways.has(Vector2i((point + corner * WAY_ROOM).round())):
			return true
	return _get_way_distance(point) < WAY_ROOM


static func _get_distance(area: Rect2, point: Vector2) -> float:
	return (area.position - point).max(point - area.end).max(Vector2.ZERO).length()
