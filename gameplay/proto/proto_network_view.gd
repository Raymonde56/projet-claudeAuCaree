extends Node3D
## Câbles et vue réseau provisoires. La version définitive (shaders, impulsions) est au rôle B.
##
## L'état se lit à la forme autant qu'à la couleur : trait plein = actif, tirets = surchargé, points = isolé,
## câble interrompu par une croix = coupé.

const CABLE_HEIGHT: float = 0.75
const CABLE_WIDTH: float = 0.05
const CABLE_WIDTH_NETWORK: float = 0.11
const DASH_LENGTH: float = 0.35
const DOT_LENGTH: float = 0.12
const CUT_GAP: float = 0.7
const PULSES_PER_CELL: float = 0.5
const PULSE_CELLS_PER_SECOND: float = 2.0
const MAX_PULSES: int = 2048
const PICK_DISTANCE: float = 0.5
const RING_POINTS: int = 64
const DULL_COLOR: Color = Color(0.16, 0.16, 0.17)
const STATE_COLORS: Dictionary[StringName, Color] = {
	&"active": Color(0.42, 0.72, 0.42),
	&"slowed": Color(0.9, 0.58, 0.2),
	&"isolated": Color(0.55, 0.57, 0.6),
	&"cut": Color(0.8, 0.22, 0.16),
}
const PREVIEW_COLOR: Color = Color(0.91, 0.94, 0.92)

## Vrai quand la vue réseau est affichée.
var enabled: bool = false

var _network: NetworkSystem
var _cables: Dictionary[int, Node3D] = {}
var _pulses: MultiMesh = MultiMesh.new()
var _guide: MeshInstance3D = MeshInstance3D.new()
var _time: float = 0.0


func setup(network: NetworkSystem) -> void:
	_network = network
	Events.network_link_added.connect(func(id: int, _from: int, _to: int) -> void: _draw_cable(id))
	Events.network_link_changed.connect(func(id: int, _state: StringName) -> void: _draw_cable(id))
	Events.network_link_removed.connect(_erase_cable)
	_build_pulses()
	_guide.mesh = ImmediateMesh.new()
	_guide.material_override = _make_material(PREVIEW_COLOR)
	add_child(_guide)
	_redraw_all()


func toggle() -> void:
	enabled = not enabled
	_redraw_all()


## Met à jour l'affichage. `speed` est la vitesse de jeu : les impulsions s'arrêtent en pause.
func refresh(delta: float, speed: float) -> void:
	_network.update_network()
	_time += delta * speed
	_draw_pulses()


## Câble le plus proche d'un point du plan des câbles, ou null.
func find_link_near(point: Vector3) -> NetworkLink:
	var best: NetworkLink = null
	var best_distance: float = PICK_DISTANCE
	for link: NetworkLink in _network.links.values():
		var closest: Vector3 = Geometry3D.get_closest_point_to_segment(point, _get_end(link.from), _get_end(link.to))
		var distance: float = closest.distance_to(point)
		if distance < best_distance:
			best = link
			best_distance = distance
	return best


## Montre le câble qui serait tiré et la portée du futur bâtiment.
func show_guide(from: Vector2i, target: Building, cable_range: float) -> void:
	hide_guide()
	var lines: ImmediateMesh = _guide.mesh as ImmediateMesh
	var center: Vector3 = Vector3(from.x, 0.03, from.y)
	if target == null and cable_range <= 0.0:
		return
	lines.surface_begin(Mesh.PRIMITIVE_LINES)
	if target != null:
		lines.surface_add_vertex(Vector3(from.x, CABLE_HEIGHT, from.y))
		lines.surface_add_vertex(_get_end(target))
	if cable_range > 0.0:
		for i: int in RING_POINTS:
			for step: int in 2:
				var angle: float = TAU * (i + step) / RING_POINTS
				lines.surface_add_vertex(center + Vector3(cos(angle), 0.0, sin(angle)) * cable_range)
	lines.surface_end()


func hide_guide() -> void:
	(_guide.mesh as ImmediateMesh).clear_surfaces()


func _redraw_all() -> void:
	for id: int in _network.links:
		_draw_cable(id)


func _erase_cable(id: int) -> void:
	if _cables.has(id):
		_cables[id].queue_free()
		_cables.erase(id)


func _draw_cable(id: int) -> void:
	_erase_cable(id)
	var link: NetworkLink = _network.links[id]
	var cable: Node3D = Node3D.new()
	add_child(cable)
	_cables[id] = cable
	var start: Vector3 = _get_end(link.from)
	var end: Vector3 = _get_end(link.to)
	var length: float = start.distance_to(end)
	cable.look_at_from_position(start, end)
	# Une coupure se voit aussi hors de la vue réseau.
	var is_cut: bool = link.state == NetworkLink.CUT
	var color: Color = STATE_COLORS[link.state] if enabled or is_cut else DULL_COLOR
	var width: float = CABLE_WIDTH_NETWORK if enabled else CABLE_WIDTH
	if is_cut:
		var stub: float = (length - CUT_GAP) / 2.0
		_add_piece(cable, 0.0, stub, width, color)
		_add_piece(cable, length - stub, stub, width, color)
		_add_cross(cable, length / 2.0, color)
	elif enabled and link.state != NetworkLink.ACTIVE:
		var dash: float = DASH_LENGTH if link.state == NetworkLink.SLOWED else DOT_LENGTH
		var offset: float = 0.0
		while offset < length:
			_add_piece(cable, offset, minf(dash, length - offset), width, color)
			offset += dash * 2.0
	else:
		_add_piece(cable, 0.0, length, width, color)


func _add_piece(cable: Node3D, start: float, length: float, width: float, color: Color) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(width, width, length)
	var piece: MeshInstance3D = MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = _make_material(color)
	piece.position.z = -start - length / 2.0
	cable.add_child(piece)
	return piece


func _add_cross(cable: Node3D, offset: float, color: Color) -> void:
	for angle: float in [PI / 4.0, -PI / 4.0]:
		_add_piece(cable, offset - 0.2, 0.4, CABLE_WIDTH_NETWORK, color).rotation.y = angle


func _build_pulses() -> void:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3.ONE * 0.2
	mesh.material = _make_material(PREVIEW_COLOR)
	_pulses.transform_format = MultiMesh.TRANSFORM_3D
	_pulses.mesh = mesh
	_pulses.instance_count = MAX_PULSES
	_pulses.visible_instance_count = 0
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	instance.multimesh = _pulses
	add_child(instance)


# Des impulsions parcourent les câbles actifs ; elles ralentissent quand le réseau est surchargé.
func _draw_pulses() -> void:
	var index: int = 0
	if enabled:
		for link: NetworkLink in _network.links.values():
			if link.state == NetworkLink.CUT or not _network.is_online(link.from):
				continue
			var start: Vector3 = _get_end(link.from)
			var end: Vector3 = _get_end(link.to)
			var length: float = start.distance_to(end)
			var count: int = maxi(roundi(length * PULSES_PER_CELL), 1)
			for i: int in count:
				if index == MAX_PULSES:
					break
				var travelled: float = _time * PULSE_CELLS_PER_SECOND * _network.get_energy_ratio() / length
				_pulses.set_instance_transform(index, Transform3D(Basis.IDENTITY, start.lerp(end, fposmod(travelled + float(i) / count, 1.0))))
				index += 1
	_pulses.visible_instance_count = index


func _get_end(building: Building) -> Vector3:
	return Vector3(building.cell.x, CABLE_HEIGHT, building.cell.y)


func _make_material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material
