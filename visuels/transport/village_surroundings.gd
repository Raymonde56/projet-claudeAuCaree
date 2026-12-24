class_name VillageSurroundings
extends Node3D
## Abords d'un village : clôture de piquets, arbres nus et maisons en ruine au-delà de la carte, potagers près des
## maisons. Un potager disparaît dès que sa cellule est construite : il ne gêne jamais la pose.

const TREE: StringName = &"bare_tree"
const FENCE: StringName = &"picket_fence"
const GARDEN: StringName = &"garden_plot"
const RUIN: StringName = &"ruined_house"
const HOUSE: StringName = &"house"
const PICK_SEED: int = 23
const FENCE_OFFSET: float = 0.75
const FENCE_SHARE: float = 0.72
## Arbres : un essai tous les tant de mètres de bord, distance au bord, taille.
const TREE_STEP: float = 1.3
const TREE_SHARE: float = 0.75
const TREE_DISTANCE: Vector2 = Vector2(1.6, 8.5)
const TREE_SIZES: Vector2 = Vector2(0.85, 1.45)
## Une ruine tous les tant de mètres, assez loin pour ne pas passer pour une maison habitée.
const RUIN_STEP: float = 6.5
const RUIN_DISTANCE: Vector2 = Vector2(3.2, 5.6)
const RUIN_ROOM: float = 1.9
const RUIN_SIZE: float = 0.72
## Place laissée libre autour des autres sites et des routes.
const SITE_ROOM: float = 3.5
const ROAD_ROOM: float = 0.9

var _factory: FactorySystem
var _gardens: MultiMesh
var _outer_places: PackedVector2Array = []
var _garden_places: Dictionary[Vector2i, Transform3D] = {}


## `site` : numéro du village dans `factory.zone.sites`.
func setup(factory: FactorySystem, site: int, road_cells: Dictionary[Vector2i, bool], material: Material) -> void:
	_factory = factory
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = PICK_SEED
	var fences: Array[Transform3D] = []
	var trees: Array[Transform3D] = []
	var ruins: Array[Transform3D] = []
	var area: Rect2i = factory.zone.sites[site]
	for side: int in Building.DIRECTIONS.size():
		var out: Vector2 = Building.DIRECTIONS[side]
		if factory.zone.contains(HallFrame.get_cell(area, side, 0) + Building.DIRECTIONS[side]):
			continue
		var start: Vector2 = HallFrame.get_cell(area, side, 0)
		var way: Vector2 = Vector2(-out.y, out.x)
		var length: int = area.size.y if out.x != 0.0 else area.size.x
		for step: int in length:
			if random.randf() < FENCE_SHARE:
				fences.append(_place(start + way * step + out * FENCE_OFFSET, -way.angle() + PI, 1.0))
		for step: int in int(length / RUIN_STEP):
			var ruin: Vector2 = start + way * (step + random.randf_range(0.3, 0.7)) * RUIN_STEP + out * random.randf_range(RUIN_DISTANCE.x, RUIN_DISTANCE.y)
			if _is_free(site, road_cells, ruin):
				ruins.append(_place(ruin, random.randf() * TAU, RUIN_SIZE))
		for step: int in int(length / TREE_STEP):
			var tree: Vector2 = start + way * (step + random.randf()) * TREE_STEP + out * random.randf_range(TREE_DISTANCE.x, TREE_DISTANCE.y)
			var is_clear: bool = ruins.all(func(place: Transform3D) -> bool: return Vector2(place.origin.x, place.origin.z).distance_to(tree) > RUIN_ROOM)
			if random.randf() < TREE_SHARE and is_clear and _is_free(site, road_cells, tree):
				trees.append(_place(tree, random.randf() * TAU, random.randf_range(TREE_SIZES.x, TREE_SIZES.y)))
	SiteBorders.set_places(SiteBorders.add_copies(self, FENCE, material), fences)
	SiteBorders.set_places(SiteBorders.add_copies(self, TREE, material), trees)
	SiteBorders.set_places(SiteBorders.add_copies(self, RUIN, material), ruins)
	for place: Transform3D in fences + trees + ruins:
		_outer_places.append(Vector2(place.origin.x, place.origin.z))
	_gardens = SiteBorders.add_copies(self, GARDEN, material)
	_find_gardens(area)
	Events.building_placed.connect(func(_id: int, _type: StringName, cell: Vector2i, _steps: int) -> void: clear_garden(cell))
	_show_gardens()


## Cellules encore cultivées.
func get_gardens() -> Array[Vector2i]:
	return _garden_places.keys()


## Clôtures, arbres et ruines, tous hors de la carte.
func get_outer_places() -> PackedVector2Array:
	return _outer_places


# Un potager derrière chaque maison ou à côté, jamais devant sa porte ni sur un gisement.
func _find_gardens(area: Rect2i) -> void:
	for entry: Dictionary in _factory.zone.buildings:
		var cell: Vector2i = entry["cell"]
		if entry["type"] != HOUSE or not area.has_point(cell):
			continue
		for turn: int in [2, 1, 3]:
			var plot: Vector2i = cell + Building.DIRECTIONS[(entry["rotation"] + turn) % Building.DIRECTIONS.size()]
			if area.has_point(plot) and _factory.get_building_at(plot) == null and _factory.zone.get_deposit(plot) == &"" and not _garden_places.has(plot):
				_garden_places[plot] = _place(plot, turn * PI / 2.0, 1.0)
				break


## La cellule vient d'être construite.
func clear_garden(cell: Vector2i) -> void:
	if _garden_places.erase(cell):
		_show_gardens()


func _show_gardens() -> void:
	SiteBorders.set_places(_gardens, _garden_places.values())


func _is_free(site: int, road_cells: Dictionary[Vector2i, bool], place: Vector2) -> bool:
	for other: int in _factory.zone.sites.size():
		if other != site and Rect2(_factory.zone.sites[other]).grow(SITE_ROOM).has_point(place + Vector2.ONE * 0.5):
			return false
	for x: int in range(floori(place.x - ROAD_ROOM), ceili(place.x + ROAD_ROOM) + 1):
		for y: int in range(floori(place.y - ROAD_ROOM), ceili(place.y + ROAD_ROOM) + 1):
			if road_cells.has(Vector2i(x, y)):
				return false
	return true


static func _place(point: Vector2, angle: float, size: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, angle).scaled(Vector3.ONE * size), Vector3(point.x, 0.0, point.y))
