class_name RailView
extends Node3D
## Voie ferrée et trains dans les lieux. La voie est à l'abandon jusqu'à la première ligne ; chaque gare ajoute sa voie
## d'évitement. Lit la simulation, sans la modifier.

const GRAVEL: Shader = preload("res://visuels/region/region_ground.gdshader")
const BED_COLOR: Color = Color(0.36, 0.34, 0.32)
const RAIL_SIZE: Vector2 = Vector2(0.035, 0.045)
const TIE_SIZE: Vector3 = Vector3(0.12, 0.03, 0.68)
const TIE_STEP: float = 0.32
## Dessus des traverses, et ballast sous elles.
const TIE_TOP: float = 0.045
const BED_DEPTH: float = 0.027
const BED_WIDTH: float = 0.98
const STEP: float = 0.25
const MAIN_STEP: float = 2.0
## La voie continue bien au-delà de la carte.
const OVERHANG: float = 45.0
const LOADING_SECONDS: float = 6.0
## Un item montré pour tant d'items à bord.
const ITEMS_PER_PIECE: int = 2
const RESTORED: float = 0.8
const DECK: Vector3 = Vector3(0.0, 0.32, 0.0)

var _factory: FactorySystem
var _transport: TransportSystem
var _material: ShaderMaterial
var _track_material: ShaderMaterial
var _bed_material: ShaderMaterial = ShaderMaterial.new()
var _track: Node3D = Node3D.new()
var _trains: Dictionary[int, TrainView] = {}


class TrainView extends RefCounted:
	var model: TrainModel
	var route: TrainRoute
	var motion: TruckMotion
	var shown: float = 0.0


func setup(factory: FactorySystem, transport: TransportSystem, material: ShaderMaterial) -> void:
	_factory = factory
	_transport = transport
	_material = material
	_bed_material.shader = GRAVEL
	_bed_material.set_shader_parameter("wear_noise", FactoryMaterials.NOISE)
	_bed_material.set_shader_parameter("gravel_color", BED_COLOR)
	add_child(_track)
	Events.building_placed.connect(func(_id: int, type: StringName, _cell: Vector2i, _steps: int) -> void:
		if type == TransportSystem.STATION:
			_lay_track())
	Events.building_removed.connect(func(_id: int, _cause: StringName) -> void: _lay_track())
	Events.rail_restored.connect(_lay_track)
	_lay_track()


## À appeler à chaque image. `pending` reçoit les items en vol, à montrer dans la gare que sert chaque train.
func refresh(share: float, delta: float, pending: Dictionary[int, Array]) -> void:
	var seen: Dictionary[int, bool] = {}
	for line: TransportLine in _transport.lines:
		if not line.is_rail:
			continue
		for train: Truck in line.trucks:
			if train.state != Truck.WAITING:
				seen[train.id] = true
				_show_train(line, train, share, delta, pending)
	for id: int in _trains.keys():
		if not seen.has(id):
			_trains[id].model.queue_free()
			_trains.erase(id)


## Place d'un train à l'écran, sur sa voie. Avant sa première image, celle de la simulation.
func get_train_transform(line: TransportLine, train: Truck) -> Transform3D:
	var route: TrainRoute = _trains[train.id].route if _trains.has(train.id) else TrainRoute.new(line)
	var place: float = _trains[train.id].motion.place if _trains.has(train.id) else train.position
	return Transform3D(Basis.IDENTITY, _lift(route.get_point(route.get_reach(place)), TIE_TOP))


func _show_train(line: TransportLine, train: Truck, share: float, delta: float, pending: Dictionary[int, Array]) -> void:
	var place: float = lerpf(train.last_position, train.position, share)
	if not _trains.has(train.id):
		var added: TrainView = TrainView.new()
		added.model = TrainModel.new(_material)
		add_child(added.model)
		added.route = TrainRoute.new(line)
		added.motion = TruckMotion.new(place, 2.0 * line.get_length())
		added.shown = 0.0 if train.is_docked() else float(train.count_cargo())
		_trains[train.id] = added
	var view: TrainView = _trains[train.id]
	view.motion.advance(place, delta)
	view.model.show_at(func(reach: float) -> Vector3: return _lift(view.route.get_point(reach), TIE_TOP + RAIL_SIZE.y), view.route.get_reach(view.motion.place))
	var target: float = train.count_cargo()
	if train.state == Truck.UNLOADING and train.docked_seconds < line.spec.dock_seconds:
		target = 0.0
	if view.motion.is_still() or not train.is_docked():
		view.shown = move_toward(view.shown, target, delta * line.spec.capacity / LOADING_SECONDS)
	var cargo: Array[StringName] = []
	for item: StringName in train.cargo:
		for i: int in ceili(float(train.cargo[item]) / ITEMS_PER_PIECE):
			cargo.append(item)
	var aboard: int = clampi(roundi(view.shown / ITEMS_PER_PIECE), 0, cargo.size())
	var station: Building = line.to if train.state == Truck.UNLOADING else line.from
	var per_wagon: int = ceili(float(line.spec.capacity) / ITEMS_PER_PIECE / view.model.piles.size())
	for i: int in view.model.piles.size():
		var pile: CargoPile = view.model.piles[i]
		var hop: Vector3 = pile.to_local(Vector3(station.cell.x, DECK.y, station.cell.y))
		pile.show_items(cargo.slice(mini(i * per_wagon, aboard), mini((i + 1) * per_wagon, aboard)), hop, train.is_docked() or view.motion.is_still())
		pile.advance(delta)
	if train.is_docked() and aboard < cargo.size():
		pending[station.id] = pending.get(station.id, []) + cargo.slice(aboard)


# --- Voie ---

func _lay_track() -> void:
	for piece: Node in _track.get_children():
		piece.queue_free()
	# Remise en état : l'IA la tient, propre d'un bout à l'autre.
	_track_material = FactoryMaterials.make_fixed_material(RESTORED if _transport.is_rail_restored else 0.0)
	_track_material.set_shader_parameter("whole_object", false)
	var rows: Rect2 = _get_rows()
	var main: PackedVector3Array = []
	var y: float = rows.end.y - 1.0
	var x: float = rows.position.x - OVERHANG
	while x <= rows.end.x + OVERHANG:
		main.append(_lift(Vector2(x, y), TIE_TOP))
		x += MAIN_STEP
	_add_track(main)
	for station: Building in _factory.buildings.values():
		if station.type.id == TransportSystem.STATION:
			_add_track(find_siding(station))


## Voie d'évitement devant une gare, d'un aiguillage à l'autre.
static func find_siding(station: Building) -> PackedVector3Array:
	var out: Vector2 = station.get_direction()
	var along: Vector2 = Vector2(-out.y, out.x)
	var half: float = TrainRoute.STRAIGHT + TrainRoute.SWITCH
	var points: PackedVector3Array = []
	for i: int in range(-ceili(half / STEP), ceili(half / STEP) + 1):
		var beside: float = clampf(i * STEP, -half, half)
		points.append(_lift(Vector2(station.cell) + out * (1.0 + TrainRoute.get_shift(absf(beside))) + along * beside, TIE_TOP))
	return points


func _add_track(points: PackedVector3Array) -> void:
	_add_mesh(RailMesh.build_bed(points, BED_WIDTH, BED_DEPTH), _bed_material)
	_add_mesh(RailMesh.build_rails(points, TrainModel.GAUGE, RAIL_SIZE), _track_material)
	var ties: MultiMeshInstance3D = MultiMeshInstance3D.new()
	ties.multimesh = RailMesh.build_ties(points, TIE_STEP, TIE_SIZE, _transport.is_rail_restored)
	ties.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_track.add_child(ties)


func _add_mesh(mesh: Mesh, material: Material) -> void:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_track.add_child(instance)


func _get_rows() -> Rect2:
	var rows: Rect2 = Rect2(_factory.zone.rails.keys()[0], Vector2.ONE)
	for cell: Vector2i in _factory.zone.rails:
		rows = rows.merge(Rect2(cell, Vector2.ONE))
	return rows


static func _lift(point: Vector2, height: float) -> Vector3:
	return Vector3(point.x, height, point.y)
