class_name SiteBorders
extends Node3D
## Bords des sites d'une carte à routes : un muret autour de l'usine, ouvert devant chaque quai, et des rochers autour
## des sites d'extraction. Le champ `kind` d'un site ajoute son décor : la charpente d'une halle, ou le terrain creusé
## d'une carrière avec sa vieille grue,
## ou les abords d'un village.

const YARD_WALL: StringName = &"yard_wall"
const ROCK: StringName = &"deposit"
## Le premier site de la carte est l'usine.
const WALLED_SITE: int = 0
const WALL_OFFSET: float = 0.555
## Rochers tirés au hasard d'une graine fixe.
const CRANE: StringName = &"quarry_crane"
## Distance de la grue au coin du site, en mètres, et hauteur de terrain qu'il lui faut.
## Recul de la grue depuis le bord du site : son socle tient en entier sur le gradin du haut.
const CRANE_OFFSET: float = 3.85
const CRANE_GROUND: float = 1.5
## Où dresser la grue, par ordre de préférence, depuis le milieu du site : ses coins, puis le milieu de ses côtés.
const CRANE_PLACES: PackedVector2Array = [
	Vector2(1, -1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(0, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1),
]
const ROCK_SEED: int = 7
const ROCK_SIZES: Vector2 = Vector2(1.1, 2.3)
const ROCK_STEP: float = 1.15
const ROCK_OFFSET: Vector2 = Vector2(0.9, 2.2)

var _factory: FactorySystem
var _walls: MultiMesh
var _halls: Array[HallFrame] = []


## `road_cells` : cellules de route, y compris celles qui dépassent de la carte. `material` : pièces répétées, `soil` : sol.
func setup(factory: FactorySystem, road_cells: Dictionary[Vector2i, bool], material: Material, object_material: Material, soil: Material) -> void:
	_factory = factory
	_walls = add_copies(self, YARD_WALL, material)
	var ways: Dictionary[Vector2i, bool] = road_cells.merged(factory.zone.rails)
	set_places(add_copies(self, ROCK, material), _find_rocks(ways))
	for index: int in factory.zone.sites.size():
		match factory.zone.site_kinds[index]:
			Zone.FACTORY_KIND:
				var hall: HallFrame = HallFrame.new()
				add_child(hall)
				hall.setup(factory, factory.zone.sites[index], material)
				_halls.append(hall)
			Zone.QUARRY_KIND:
				_dig(factory.zone.sites[index], ways, material, object_material, soil)
			Zone.VILLAGE_KIND:
				var village: VillageSurroundings = VillageSurroundings.new()
				add_child(village)
				village.setup(factory, index, ways, object_material)
	Events.building_placed.connect(_on_building_placed)
	Events.building_removed.connect(_on_building_removed)
	_open_walls()


func _on_building_placed(_id: int, type: StringName, _cell: Vector2i, _rotation: int) -> void:
	if type in [TransportSystem.DOCK, TransportSystem.STATION]:
		_open_walls()


func _on_building_removed(_id: int, _cause: StringName) -> void:
	_open_walls()


# Terrain creusé autour d'une carrière, et sa grue sur le premier endroit assez haut.
func _dig(site: Rect2i, road_cells: Dictionary[Vector2i, bool], rock: Material, object_material: Material, soil: Material) -> void:
	var pit: PitMesh = PitMesh.new(site, _factory.zone.size, road_cells)
	var mesh: ArrayMesh = pit.build(soil, rock)
	if mesh == null:
		return
	var land: MeshInstance3D = MeshInstance3D.new()
	land.mesh = mesh
	add_child(land)
	var middle: Vector2 = Rect2(site).get_center() - Vector2.ONE * 0.5
	for corner: Vector2 in CRANE_PLACES:
		var place: Vector2 = middle + corner * Vector2(site.size) / 2.0 + corner.normalized() * CRANE_OFFSET
		var height: float = pit.get_height(place)
		if height < CRANE_GROUND:
			continue
		var crane: MeshInstance3D = MeshInstance3D.new()
		crane.mesh = ModelLibrary.get_mesh(CRANE)
		crane.material_override = object_material
		crane.set_instance_shader_parameter("old_lamp", 1.0)
		crane.position = Vector3(place.x, height, place.y)
		crane.rotation.y = -(middle - place).angle()
		add_child(crane)
		return


# Une plaque de muret par bord de cellule, sauf devant un quai.
func _open_walls() -> void:
	var area: Rect2i = _factory.zone.sites[WALLED_SITE]
	var places: Array[Transform3D] = []
	for side: int in Building.DIRECTIONS.size():
		var out: Vector2i = Building.DIRECTIONS[side]
		var turn: Basis = Basis(Vector3.UP, PI / 2.0 if out.y == 0 else 0.0)
		for x: int in range(area.position.x, area.end.x):
			for y: int in range(area.position.y, area.end.y):
				var cell: Vector2i = Vector2i(x, y)
				if area.has_point(cell + out):
					continue
				var building: Building = _factory.get_building_at(cell)
				if not _factory.zone.region.is_empty() and _factory.zone.roads.has(cell + out):
					continue
				if building == null or not building.is_dock() or building.rotation_steps != side:
					places.append(Transform3D(turn, Vector3(x + out.x * WALL_OFFSET, 0.0, y + out.y * WALL_OFFSET)))
	set_places(_walls, places)
	for hall: HallFrame in _halls:
		hall.refresh()


func _find_rocks(road_cells: Dictionary[Vector2i, bool]) -> Array[Transform3D]:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = ROCK_SEED
	var places: Array[Transform3D] = []
	for index: int in _factory.zone.sites.size():
		if index == WALLED_SITE or _factory.zone.site_kinds[index] == Zone.VILLAGE_KIND:
			continue
		var area: Rect2 = Rect2(_factory.zone.sites[index])
		area.position -= Vector2.ONE * 0.5
		var corners: PackedVector2Array = [area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)]
		for i: int in corners.size():
			var from: Vector2 = corners[i]
			var to: Vector2 = corners[(i + 1) % corners.size()]
			var way: Vector2 = (to - from).normalized()
			var outward: Vector2 = Vector2(way.y, -way.x)
			for step: int in int(from.distance_to(to) / ROCK_STEP):
				var place: Vector2 = from + way * (step + 0.5) * ROCK_STEP + outward * random.randf_range(ROCK_OFFSET.x, ROCK_OFFSET.y)
				var size: float = random.randf_range(ROCK_SIZES.x, ROCK_SIZES.y)
				var turn: Basis = Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * size)
				if not _is_near_road(road_cells, place, size) and not _is_near_other_site(index, place, size):
					places.append(Transform3D(turn, Vector3(place.x, 0.0, place.y)))
	return places


# Deux sites voisins : pas de rochers sur le terrain de l'autre, on y construit.
func _is_near_other_site(index: int, place: Vector2, reach: float) -> bool:
	for other: int in _factory.zone.sites.size():
		if other != index and Rect2(_factory.zone.sites[other]).grow(reach / 2.0).has_point(place + Vector2.ONE * 0.5):
			return true
	return false


func _is_near_road(road_cells: Dictionary[Vector2i, bool], place: Vector2, reach: float) -> bool:
	for x: int in range(floori(place.x - reach), ceili(place.x + reach) + 1):
		for y: int in range(floori(place.y - reach), ceili(place.y + reach) + 1):
			if road_cells.has(Vector2i(x, y)):
				return true
	return false


static func add_copies(parent: Node3D, model_id: StringName, material: Material) -> MultiMesh:
	var copies: MultiMesh = MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.mesh = ModelLibrary.get_mesh(model_id)
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	instance.multimesh = copies
	instance.material_override = material
	parent.add_child(instance)
	return copies


static func set_places(copies: MultiMesh, places: Array[Transform3D]) -> void:
	copies.instance_count = places.size()
	for i: int in places.size():
		copies.set_instance_transform(i, places[i])
