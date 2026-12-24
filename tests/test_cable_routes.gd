extends TestCase
## Câbles accrochés à une vraie borne, et qui ne traversent aucun modèle. Vérifié sur les vrais maillages, dans des
## usines tirées au hasard.

const ZONE: Vector2i = Vector2i(14, 12)
const FACTORIES: int = 12
const BUILDINGS: int = 45
const LINKS: int = 60
const LONGEST: float = 6.5
const STEPS: int = 60
const CABLE_RADIUS: float = 0.032
## Autour d'une prise, le câble touche forcément l'isolateur qui le tient.
const GRIP: float = 0.1
## Le dessus des socles se trouve entre ces deux hauteurs.
const PLINTH: Vector2 = Vector2(0.02, 0.2)
const TYPES: Array[StringName] = [&"relay", &"generator", &"floodlight", &"pylon", &"counter", &"timer", &"extractor",
		&"smelter", &"drill", &"assembler", &"workshop", &"hall", &"house", &"market", &"delivery", &"barracks", &"core",
	&"mast", &"dam", &"office",
]
const CABLED: Array[StringName] = [&"relay", &"generator", &"floodlight", &"pylon", &"counter", &"timer", &"extractor",
		&"smelter", &"drill", &"assembler", &"workshop", &"hall", &"house", &"core",
	&"mast", &"dam",
]

var _catalog: FactoryCatalog = FactoryCatalog.load_from_file()
## Type -> maillages du modèle et leur place.
var _shapes: Dictionary[StringName, Array] = {}
var _raised: int = 0


func test_random_factories_have_clean_cables() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 73
	var cables: int = 0
	var crossings: PackedStringArray = []
	var loose: PackedStringArray = []
	for i: int in FACTORIES:
		var factory: FactorySystem = _make_factory(random)
		var routes: CableRoutes = CableRoutes.new(factory)
		for link: NetworkLink in _draw_links(factory, random):
			var path: CablePath = routes.get_path(link)
			cables += 1
			_raised += 1 if path.is_raised() else 0
			for end: Array in [[link.from, 0.0], [link.to, 1.0]]:
				if not _is_attached(end[0], path.get_point(end[1])):
					loose.append("%s %s" % [end[0].type.id, end[0].cell])
			var hit: String = _find_crossing(factory, link, path)
			if hit != "":
				crossings.append(hit)
	check(cables > FACTORIES * LINKS / 2, "assez de câbles essayés : %d" % cables)
	check(_raised > 0, "des câbles enjambent une machine : %d" % _raised)
	check_equal(loose.size(), 0, "bouts de câble sans borne : %s" % ", ".join(loose.slice(0, 8)))
	check_equal(crossings.size(), 0, "traversées sur %d câbles : %s" % [cables, ", ".join(crossings.slice(0, 8))])


## Chaque bâtiment qui reçoit un câble a une place prévue pour sa borne, ou ses propres bras.
func test_every_cabled_building_has_a_place_for_a_terminal() -> void:
	for type_id: StringName in CABLED:
		check(CableRoutes.CORNERS.has(type_id) or CableRoutes.ARMS.has(type_id), "%s : place de la borne" % type_id)
		var top: float = 0.0
		for shape: Array in _get_shapes(type_id):
			top = maxf(top, (shape[1] * (shape[2] as AABB)).end.y)
		check(CableRoutes.get_top(type_id) >= top - 0.011, "%s : hauteur du modèle %.2f" % [type_id, top])


func test_reversed_path_is_the_same_cable() -> void:
	var path: CablePath = CablePath.new(Vector3(1.0, 0.75, 2.0), Vector3(6.0, 0.75, 4.0))
	path.shape = Vector3(0.3, 0.5, 1.4)
	for u: float in [0.0, 0.1, 0.25, 0.4, 0.75, 0.9, 1.0]:
		check(path.get_point(u).is_equal_approx(path.reversed().get_point(1.0 - u)), "même point à %.2f" % u)


## Le tracé suit ce que le joueur construit, tourne et démonte autour du câble.
func test_path_follows_the_buildings_around() -> void:
	var zone: Zone = Zone.new()
	zone.size = ZONE
	zone.start_credits = 10000
	zone.buildings = [{"type": &"smelter", "cell": Vector2i(1, 1), "rotation": 0}, {"type": &"smelter", "cell": Vector2i(7, 1), "rotation": 0}]
	var factory: FactorySystem = FactorySystem.new(_catalog, zone)
	var routes: CableRoutes = CableRoutes.new(factory)
	var link: NetworkLink = NetworkLink.new()
	link.from = factory.get_building_at(Vector2i(1, 1))
	link.to = factory.get_building_at(Vector2i(7, 1))
	check(not routes.get_path(link).is_raised(), "rien sur le chemin")
	var smelter: Building = factory.place(&"smelter", Vector2i(4, 1), 0)
	check(not routes.get_path(link).is_raised(), "une fonderie se contourne en changeant de prises")
	factory.remove(smelter.id)
	var workshop: Building = factory.place(&"workshop", Vector2i(4, 1), 0)
	check(routes.get_path(link).is_raised(), "un atelier prend toute la case : il est enjambé")
	factory.remove(workshop.id)
	check(not routes.get_path(link).is_raised(), "atelier démonté : le câble redescend")


# --- Usines au hasard ---

func _make_factory(random: RandomNumberGenerator) -> FactorySystem:
	var zone: Zone = Zone.new()
	zone.size = ZONE
	for i: int in BUILDINGS:
		var cell: Vector2i = Vector2i(random.randi_range(0, ZONE.x - 1), random.randi_range(0, ZONE.y - 1))
		if zone.buildings.any(func(entry: Dictionary) -> bool: return entry["cell"] == cell):
			continue
		zone.buildings.append({"type": TYPES[random.randi_range(0, TYPES.size() - 1)], "cell": cell, "rotation": random.randi_range(0, 3)})
	return FactorySystem.new(_catalog, zone)


func _draw_links(factory: FactorySystem, random: RandomNumberGenerator) -> Array[NetworkLink]:
	var nodes: Array = factory.buildings.values().filter(func(building: Building) -> bool: return building.type.id in CABLED)
	var links: Array[NetworkLink] = []
	for i: int in LINKS:
		var from: Building = nodes[random.randi_range(0, nodes.size() - 1)]
		var to: Building = nodes[random.randi_range(0, nodes.size() - 1)]
		if from == to or Vector2(from.cell).distance_to(to.cell) > LONGEST:
			continue
		var link: NetworkLink = NetworkLink.new()
		link.id = i + 1
		link.from = from
		link.to = to
		links.append(link)
	return links


# --- Vérifications sur les maillages ---

# Une borne posée au-dessus du socle, ou le bout d'un bras du modèle.
func _is_attached(building: Building, point: Vector3) -> bool:
	var down: Vector3 = Vector3(point.x, 0.0, point.z)
	if CableRoutes.has_arms(building.type.id):
		var center: Vector3 = Vector3(building.cell.x, point.y, building.cell.y)
		return _hits(building, center.lerp(point, 1.2), center.lerp(point, 0.8))
	return _hits(building, down + Vector3.UP * PLINTH.y, down + Vector3.UP * PLINTH.x)


func _find_crossing(factory: FactorySystem, link: NetworkLink, path: CablePath) -> String:
	var start: Vector2 = Vector2(path.start.x, path.start.z)
	var end: Vector2 = start + Vector2(path.span.x, path.span.z)
	for building: Building in factory.buildings.values():
		if Geometry2D.get_closest_point_to_segment(building.cell, start, end).distance_to(building.cell) > 0.8:
			continue
		var is_end: bool = building == link.from or building == link.to
		for i: int in STEPS:
			var a: Vector3 = path.get_point(float(i) / STEPS)
			var b: Vector3 = path.get_point(float(i + 1) / STEPS)
			if is_end and minf(a.distance_to(path.start), b.distance_to(path.start + path.span)) < GRIP:
				continue
			for offset: Vector3 in [Vector3.ZERO, Vector3.UP * CABLE_RADIUS, Vector3.DOWN * CABLE_RADIUS]:
				if _hits(building, a + offset, b + offset):
					return "%s %s > %s %s dans %s %s à %.2f" % [link.from.type.id, link.from.cell, link.to.type.id, link.to.cell,
							building.type.id, building.cell, float(i) / STEPS]
	return ""


func _hits(building: Building, from: Vector3, to: Vector3) -> bool:
	var frame: Transform3D = Transform3D(Basis(Vector3.UP, -building.rotation_steps * PI / 2.0), Vector3(building.cell.x, 0.0, building.cell.y))
	for shape: Array in _get_shapes(building.type.id):
		var inverse: Transform3D = (frame * (shape[1] as Transform3D)).affine_inverse()
		var a: Vector3 = inverse * from
		var b: Vector3 = inverse * to
		if (shape[2] as AABB).intersects_segment(a, b) and not (shape[0] as TriangleMesh).intersect_segment(a, b).is_empty():
			return true
	return false


func _get_shapes(type_id: StringName) -> Array:
	if not _shapes.has(type_id):
		_shapes[type_id] = []
		var model: Node3D = ModelLibrary.instantiate(type_id)
		for node: Node in model.find_children("*", "MeshInstance3D", true, false):
			var mesh: Mesh = (node as MeshInstance3D).mesh
			_shapes[type_id].append([mesh.generate_triangle_mesh(), (node as MeshInstance3D).transform, mesh.get_aabb().grow(0.01)])
		model.free()
	return _shapes[type_id]
