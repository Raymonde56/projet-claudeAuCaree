class_name TransportView
extends Node3D
## Routes, bords des sites, camions et marchandises d'une carte à routes. Lit la simulation, sans la modifier.

const TRAIL_SHADER: Shader = preload("res://visuels/transport/ligne.gdshader")
## Quai : premier item, écarts, colonnes. Un item montré pour plusieurs en stock.
const DOCK_CORNER: Vector3 = Vector3(-0.29, 0.202, -0.27)
const DOCK_GAP: Vector3 = Vector3(0.17, 0.085, 0.18)
const DOCK_COLUMNS: Vector2i = Vector2i(4, 4)
const DOCK_SHOWN: int = 32
## Milieu du plateau d'un quai, d'où partent les items chargés.
const DECK: Vector3 = Vector3(0.0, 0.3, 0.0)
## Cadre du quai choisi.
const MARKER_HALF: float = 0.56
const MARKER_BEATS: float = 1.2
const MARKER_SHOWN: float = 0.7
## Chevrons du trajet, du vert pâle des câbles actifs de la vue réseau.
const ACTIVE_COLOR: Color = Color("a9d9b4")
const TRAIL_HALF_WIDTH: float = 0.1
## Écart entre deux chevrons, en mètres, et leur vitesse en mètres par seconde de jeu.
const TRAIL_PERIOD: float = 1.5
const TRAIL_SPEED: float = 0.9
const GUIDE_HEIGHT: float = 0.04
## Durée d'un chargement complet à l'écran, en secondes de jeu. Plus court que l'arrêt au quai de data/transport.json.
const LOADING_SECONDS: float = 1.4
## En dessous, un camion touche son quai : part de sa vitesse d'horaire.
const PARKED_SPEED: float = 0.25

var _factory: FactorySystem
var _transport: TransportSystem
var _cargo_material: ShaderMaterial
var _trail_material: ShaderMaterial = ShaderMaterial.new()
var _marker: MeshInstance3D
var _lines: Dictionary[int, LineView] = {}
## Null sur une carte sans voie ferrée.
var _rails: RailView = null
var _dock_piles: Dictionary[int, CargoPile] = {}
var _last_time: float = -1.0


## Ce qui est montré d'une ligne.
class LineView extends RefCounted:
	var route: LineRoute
	var trail: MeshInstance3D
	var trucks: Dictionary[int, TruckView] = {}


class TruckView extends RefCounted:
	var model: TruckModel
	var motion: TruckMotion
	## Secondes de jeu passées à quai. La simulation ne les compte pas pendant une grève : le camion y finit pourtant sa manœuvre.
	var docked: float = 0.0
	## Items montrés à bord : ils passent un à un, alors que la simulation les déplace d'un coup.
	var shown: float = 0.0


func setup(factory: FactorySystem, transport: TransportSystem, control_map: ControlMap, soil: Material) -> void:
	_factory = factory
	_transport = transport
	if factory.zone.roads.is_empty():
		return
	var ground: ShaderMaterial = FactoryMaterials.make_tiled_material()
	control_map.apply_to(ground)
	_cargo_material = FactoryMaterials.make_object_material()
	_cargo_material.set_shader_parameter("is_vehicle", true)
	control_map.apply_to(_cargo_material)
	var cells: Dictionary[Vector2i, bool] = get_drawn_cells(factory.zone)
	_add_mesh(RoadMesh.build(cells), ground)
	if not factory.zone.region.is_empty():
		_paint_bays(ground)
	if not factory.zone.rails.is_empty():
		_rails = RailView.new()
		add_child(_rails)
		_rails.setup(factory, transport, _cargo_material)
	var borders: SiteBorders = SiteBorders.new()
	add_child(borders)
	var objects: ShaderMaterial = FactoryMaterials.make_object_material()
	control_map.apply_to(objects)
	borders.setup(factory, cells, ground, objects, soil)
	if not factory.zone.region.is_empty():
		var land: OpenLand = OpenLand.new()
		add_child(land)
		land.setup(factory, cells, objects, soil)
	var marker_material: StandardMaterial3D = StandardMaterial3D.new()
	marker_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker_material.albedo_color = FactoryMaterials.AI_SIGNAL
	_marker = _add_mesh(RoadMesh.build_frame(MARKER_HALF), marker_material)
	_marker.hide()
	_trail_material.shader = TRAIL_SHADER
	_trail_material.set_shader_parameter("color", ACTIVE_COLOR)
	_trail_material.set_shader_parameter("period", TRAIL_PERIOD)
	Events.transport_line_changed.connect(_update_line)
	for line: TransportLine in transport.lines:
		_update_line(line.id)


## Quai choisi pour ouvrir une ligne, ou null.
func show_selection(dock: Building) -> void:
	if _marker == null:
		return
	_marker.visible = dock != null and fposmod(Time.get_ticks_msec() / 1000.0 * MARKER_BEATS, 1.0) < MARKER_SHOWN
	if dock != null:
		_marker.position = Vector3(dock.cell.x, GUIDE_HEIGHT, dock.cell.y)


## À appeler à chaque image, après la simulation. `share` : part du tick en cours déjà passée. `game_time` : secondes de jeu.
func refresh(share: float, game_time: float) -> void:
	if _marker == null:
		return
	var delta: float = maxf(game_time - _last_time, 0.0) if _last_time >= 0.0 else 0.0
	_last_time = game_time
	_trail_material.set_shader_parameter("shift", fposmod(game_time * TRAIL_SPEED, TRAIL_PERIOD))
	# Items en vol, à montrer sur le quai que sert chaque camion.
	var pending: Dictionary[int, Array] = {}
	if _rails != null:
		_rails.refresh(share, delta, pending)
	for line: TransportLine in _transport.lines:
		if line.is_rail:
			continue
		var view: LineView = _lines[line.id]
		for truck: Truck in line.trucks:
			if truck.state != Truck.WAITING:
				_show_truck(line, view, truck, share, delta, pending)
	_show_docks(delta, pending)


## Place d'un camion à l'écran, l'avant vers x. Avant sa première image, le milieu de sa route.
func get_truck_transform(truck: Truck) -> Transform3D:
	var line: TransportLine = _transport.get_line_of_truck(truck)
	if line == null:
		return Transform3D.IDENTITY
	if line.is_rail:
		return _rails.get_train_transform(line, truck)
	if _lines.has(line.id) and _lines[line.id].trucks.has(truck.id):
		return _lines[line.id].trucks[truck.id].model.transform.orthonormalized()
	var point: Vector2 = line.get_truck_point(truck)
	return Transform3D(Basis.IDENTITY, Vector3(point.x, 0.0, point.y))


## Camion en panne sous ce point du sol, ou null.
func find_broken_truck(point: Vector3, reach: float) -> Truck:
	for line: TransportLine in _transport.lines:
		for truck: Truck in line.trucks:
			if truck.is_broken and point.is_finite() and get_truck_transform(truck).origin.distance_to(point) <= reach:
				return truck
	return null


func _show_truck(line: TransportLine, view: LineView, truck: Truck, share: float, delta: float, pending: Dictionary[int, Array]) -> void:
	var driven: float = lerpf(truck.last_position, truck.position, share)
	if not view.trucks.has(truck.id):
		view.trucks[truck.id] = _add_truck(view.route, truck, driven)
	var shown: TruckView = view.trucks[truck.id]
	shown.docked = shown.docked + delta if truck.is_docked() else 0.0
	shown.motion.advance(view.route.get_place(truck.state, driven, shown.docked), delta)
	shown.model.show_at(view.route, shown.motion.place, delta)
	shown.model.show_self_driven(truck.is_self_driven and not truck.is_broken)
	shown.model.show_broken(truck.is_broken)
	var count: int = truck.count_cargo()
	var target: float = count
	if truck.state == Truck.UNLOADING and truck.docked_seconds < line.spec.dock_seconds:
		target = 0.0
	# Rien ne passe à bord tant que l'arrière n'est pas contre le quai.
	var is_parked: bool = truck.is_docked() and shown.docked >= view.route.get_backing(truck.state) and shown.motion.speed < PARKED_SPEED
	if is_parked or not truck.is_docked():
		shown.shown = move_toward(shown.shown, target, delta * line.spec.capacity / LOADING_SECONDS)
	var cargo: Array[StringName] = _list_items([truck.cargo])
	var aboard: int = clampi(roundi(shown.shown), 0, cargo.size())
	var dock: Building = line.to if truck.state == Truck.UNLOADING else line.from
	var hop: Vector3 = shown.model.to_local(Vector3(dock.cell.x, DECK.y, dock.cell.y))
	shown.model.pile.show_items(cargo.slice(0, aboard), hop, truck.is_docked() or shown.motion.is_still())
	shown.model.pile.advance(delta)
	if truck.is_docked() and aboard < cargo.size():
		pending[dock.id] = pending.get(dock.id, []) + cargo.slice(aboard)


func _add_truck(route: LineRoute, truck: Truck, driven: float) -> TruckView:
	var view: TruckView = TruckView.new()
	view.model = TruckModel.new(_cargo_material)
	add_child(view.model)
	# Partie reprise : un camion à quai y est déjà.
	view.docked = route.get_backing(truck.state) if truck.docked_seconds > 0.0 else 0.0
	view.motion = TruckMotion.new(route.get_place(truck.state, driven, view.docked), route.lap)
	view.shown = 0.0 if truck.is_docked() else float(truck.count_cargo())
	return view


func _show_docks(delta: float, pending: Dictionary[int, Array]) -> void:
	for dock: Building in _factory.buildings.values():
		if not dock.is_dock():
			continue
		if not _dock_piles.has(dock.id):
			var pile: CargoPile = CargoPile.new(DOCK_CORNER, DOCK_GAP, DOCK_COLUMNS, TruckModel.ITEM_SIZE, _cargo_material)
			pile.position = Vector3(dock.cell.x, 0.0, dock.cell.y)
			pile.rotation.y = -dock.rotation_steps * PI / 2.0
			add_child(pile)
			_dock_piles[dock.id] = pile
		var stock: Array[StringName] = _list_items([dock.stock_in, dock.stock_out])
		stock.append_array(pending.get(dock.id, []))
		_dock_piles[dock.id].show_items(_thin_out(stock, dock.type.capacity), DECK, false)
		_dock_piles[dock.id].advance(delta)
	for id: int in _dock_piles.keys():
		if not _factory.buildings.has(id):
			_dock_piles[id].queue_free()
			_dock_piles.erase(id)


func _list_items(stocks: Array[Dictionary]) -> Array[StringName]:
	var items: Array[StringName] = []
	for stock: Dictionary in stocks:
		for item: StringName in stock:
			for i: int in stock[item]:
				items.append(item)
	return items


# Les items d'un quai, ramenés à ce que son plateau peut montrer.
func _thin_out(items: Array[StringName], capacity: int) -> Array[StringName]:
	var shown: Array[StringName] = []
	var count: int = mini(ceili(float(items.size()) * DOCK_SHOWN / capacity), DOCK_SHOWN)
	for i: int in count:
		shown.append(items[i * items.size() / count])
	return shown


# Ligne ouverte, fermée, ou nombre de camions changé.
func _update_line(id: int) -> void:
	for line: TransportLine in _transport.lines:
		if line.id == id:
			if line.is_rail:
				return
			if not _lines.has(id):
				_lines[id] = LineView.new()
				_lines[id].route = LineRoute.new(line, _factory.zone)
				_lines[id].trail = _add_mesh(RoadMesh.build_trail(_lines[id].route, TRAIL_HALF_WIDTH, GUIDE_HEIGHT, TRAIL_PERIOD), _trail_material)
			return
	if _lines.has(id):
		_lines[id].trail.queue_free()
		for truck: TruckView in _lines[id].trucks.values():
			truck.model.queue_free()
		_lines.erase(id)


# Une cour qui touche le bord de la carte se prolonge au-delà : les camions y font demi-tour. Au coin de la carte, elle
# se prolonge des deux côtés et entre les deux, sans encoche.
static func get_drawn_cells(zone: Zone) -> Dictionary[Vector2i, bool]:
	var cells: Dictionary[Vector2i, bool] = zone.roads.duplicate()
	for cell: Vector2i in zone.roads:
		var reach: Vector2i = Vector2i.ZERO
		for out: Vector2i in Building.DIRECTIONS:
			var side: Vector2i = Vector2i(out.y, out.x)
			var is_wide: bool = zone.roads.has(cell + side) or zone.roads.has(cell - side)
			if is_wide and not zone.contains(cell + out):
				reach += out * LineRoute.YARD_OVERHANG
		for x: int in range(mini(reach.x, 0), maxi(reach.x, 0) + 1):
			for y: int in range(mini(reach.y, 0), maxi(reach.y, 0) + 1):
				cells[cell + Vector2i(x, y)] = true
	return cells


func _paint_bays(material: Material) -> void:
	var area: Rect2i = _factory.zone.sites[SiteBorders.WALLED_SITE]
	for side: int in Building.DIRECTIONS.size():
		var length: int = area.size.y if Building.DIRECTIONS[side].x != 0 else area.size.x
		if _factory.zone.roads.has(HallFrame.get_cell(area, side, 0) + Building.DIRECTIONS[side]):
			_add_mesh(RoadMesh.build_bays(area, side, 0, length - 1), material)


func _add_mesh(mesh: Mesh, material: Material) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance
