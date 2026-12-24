class_name NetworkView
extends Node3D
## Câbles du réseau de contrôle : le cuivre dans le monde, et la vue réseau qui montre états et débit.
##
## Tous les câbles tiennent dans trois lots. Entre deux changements du réseau, seuls quelques réglages de
## shader bougent. Les couleurs et les formes viennent de la direction artistique (CLAUDE.md §2).

const COPPER_SHADER: Shader = preload("res://visuels/reseau/cable_copper.gdshader")
const FLOW_SHADER: Shader = preload("res://visuels/reseau/cable_flow.gdshader")
const CUT_SHADER: Shader = preload("res://visuels/reseau/cut_mark.gdshader")
const BACKDROP_SHADER: Shader = preload("res://visuels/reseau/network_backdrop.gdshader")

const VIEW_HEIGHT: float = 3.0
## Numéros des états dans cable_flow.gdshader.
const STATE_CODES: Dictionary[StringName, int] = {
	NetworkLink.ACTIVE: 0,
	NetworkLink.SLOWED: 1,
	NetworkLink.ISOLATED: 2,
	NetworkLink.CUT: 3,
}
## Énergie portée à partir de laquelle un repère de plus s'allume, sur les quatre d'un train.
const LOAD_STEPS: Array[int] = [1, 2, 4, 7]
## Les repères vont par quatre : l'avancée se répète à ce rythme.
const TRAIN: float = 4.0
## Repères par seconde à pleine énergie.
const ACTIVE_SPEED: float = 5.0
const SLOWED_SPEED: float = 1.2
const REVEAL_SECONDS: float = 0.7
const HIDE_SECONDS: float = 0.3
## Rangs que l'onde d'ouverture parcourt en plus, pour dépasser le dernier câble.
const REVEAL_MARGIN: float = 2.2
const CUT_SECONDS: float = 0.45
const BACKDROP_PRIORITY: int = -128
const BACKDROP_MARGIN: float = 16384.0
const FLOW_PRIORITY: int = 10
const CUT_PRIORITY: int = 11
const PICK_DISTANCE: float = 0.5
const PICK_RANGE: float = 500.0
## Morceaux droits d'un câble, pour la visée et le tracé de l'aperçu.
const PATH_STEPS: int = 20
const RING_POINTS: int = 64
const GUIDE_HEIGHT: float = 0.03
const GUIDE_COLOR: Color = Color("e8f1ea")

## Vrai quand la vue réseau est affichée.
var enabled: bool = false

## Vrai tracé de chaque câble, le même pour tout ce qui s'y accroche.
var routes: CableRoutes

var _network: NetworkSystem
var _copper: CableBatch
var _flow: CableBatch
var _marks: CableBatch
var _terminals: CableTerminals = CableTerminals.new()
var _flow_material: ShaderMaterial = _make_material(FLOW_SHADER, FLOW_PRIORITY)
var _backdrop_material: ShaderMaterial = _make_material(BACKDROP_SHADER, BACKDROP_PRIORITY)
var _backdrop: MeshInstance3D = MeshInstance3D.new()
var _guide: MeshInstance3D = MeshInstance3D.new()
var _changed: bool = true
var _depth: int = 0
## Câble coupé -> ouverture, de 0 à 1.
var _openings: Dictionary[int, float] = {}
## Câble -> numéro de sa copie dans les lots de câbles, et dans le lot des croix s'il est coupé.
var _slots: Dictionary[int, Vector2i] = {}
var _reveal: float = 0.0
var _active_phase: float = 0.0
var _slowed_phase: float = 0.0


## Sans `control_map`, les bornes restent usées.
func setup(factory: FactorySystem, network: NetworkSystem, control_map: ControlMap = null) -> void:
	_network = network
	routes = CableRoutes.new(factory)
	var zone_size: Vector2i = factory.zone.size
	var area: AABB = AABB(Vector3(-1.0, -1.0, -1.0), Vector3(zone_size.x + 1.0, VIEW_HEIGHT, zone_size.y + 1.0))
	_copper = _add_batch(CableMesh.build_tube(_make_material(COPPER_SHADER)), area)
	_flow = _add_batch(CableMesh.build_ribbon(_flow_material), area)
	_flow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marks = _add_batch(_make_quad(_make_material(CUT_SHADER, CUT_PRIORITY)), area)
	_marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_terminals)
	_terminals.setup(area, control_map)
	_backdrop.mesh = _make_quad(_backdrop_material)
	# Couvre tout l'écran, même quand la caméra ne regarde pas la zone.
	_backdrop.extra_cull_margin = BACKDROP_MARGIN
	_backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_backdrop)
	_build_guide()
	Events.network_link_added.connect(func(_id: int, _from: int, _to: int) -> void: _changed = true)
	Events.network_link_removed.connect(func(_id: int) -> void: _changed = true)
	Events.network_link_changed.connect(func(_id: int, _state: StringName) -> void: _changed = true)
	Events.network_energy_changed.connect(func(_produced: int, _used: int) -> void: _changed = true)
	Events.operator_changed.connect(func(_id: int, _operator: StringName) -> void: _changed = true)
	Events.building_placed.connect(func(id: int, _type: StringName, _cell: Vector2i, _steps: int) -> void: _on_building_placed(factory.buildings[id]))
	Events.building_removed.connect(func(_id: int, _cause: StringName) -> void: _changed = true)
	Events.building_rotated.connect(func(_id: int, _steps: int) -> void: _changed = true)
	# Un câble déjà coupé au chargement s'affiche ouvert, sans rejouer la rupture.
	for link: NetworkLink in network.links.values():
		if link.state == NetworkLink.CUT:
			_openings[link.id] = 1.0
	_show_reveal()


func toggle() -> void:
	enabled = not enabled


## À appeler à chaque image. `speed` est la vitesse de jeu : le flux s'arrête en pause, pas l'ouverture de la vue.
func refresh(delta: float, speed: float) -> void:
	_network.update_network()
	var opening: bool = _advance_openings(delta)
	if _changed:
		_changed = false
		_rebuild()
	elif opening:
		_update_openings()
	_advance_flow(delta * speed)
	_advance_reveal(delta)


## Câble visé par un rayon parti de `origin`, ou null.
func find_link_on_ray(origin: Vector3, direction: Vector3) -> NetworkLink:
	var best: NetworkLink = null
	var best_distance: float = PICK_DISTANCE
	for link: NetworkLink in _network.links.values():
		var distance: float = _get_distance_to_ray(routes.get_path(link), origin, direction)
		if distance < best_distance:
			best = link
			best_distance = distance
	return best


## Montre le câble qui serait tiré depuis un bâtiment, posé ou non, et la portée de ce bâtiment.
func show_guide(type_id: StringName, from: Vector2i, rotation_steps: int, target: Building, cable_range: float) -> void:
	hide_guide()
	if target == null and cable_range <= 0.0:
		return
	var lines: ImmediateMesh = _guide.mesh as ImmediateMesh
	lines.surface_begin(Mesh.PRIMITIVE_LINES)
	if target != null:
		var path: CablePath = CablePath.new(_get_center(from), _get_center(target.cell))
		# Le fil de signal d'une porte n'est pas un câble : il va d'un centre à l'autre.
		if _network.is_node(type_id) and _network.is_node(target.type.id):
			path = routes.find_path_between(type_id, from, rotation_steps, target)
		for i: int in PATH_STEPS:
			for step: int in 2:
				lines.surface_add_vertex(path.get_point(float(i + step) / PATH_STEPS))
	if cable_range > 0.0:
		var center: Vector3 = Vector3(from.x, GUIDE_HEIGHT, from.y)
		for i: int in RING_POINTS:
			for step: int in 2:
				var angle: float = TAU * (i + step) / RING_POINTS
				lines.surface_add_vertex(center + Vector3(cos(angle), 0.0, sin(angle)) * cable_range)
	lines.surface_end()


func hide_guide() -> void:
	(_guide.mesh as ImmediateMesh).clear_surfaces()


## Repères allumés dans un train de quatre, selon l'énergie portée. Aucun si le câble ne porte rien.
static func get_density(energy: int) -> int:
	var density: int = 0
	for step: int in LOAD_STEPS:
		if energy >= step:
			density += 1
	return density


# --- Câbles ---

func _rebuild() -> void:
	var load: NetworkLoad = NetworkLoad.new(_network)
	_depth = load.depth
	_slots.clear()
	for batch: CableBatch in [_copper, _flow, _marks]:
		batch.clear()
	var places: Array[Vector3] = []
	for link: NetworkLink in _network.links.values():
		var near: Building = load.get_near_end(link)
		var source: Building = link.get_other(near) if load.flows_to_core(link) else near
		var path: CablePath = routes.get_path(link)
		places.append_array(CableTerminals.get_places(link, path))
		if source != link.from:
			path = path.reversed()
		var distance: int = _network.get_distance_to_core(near)
		# Ce qui n'est plus relié au noyau s'affiche en dernier.
		var rank: int = distance if distance >= 0 else _depth
		# Négatif quand le courant remonte : le shader ouvre alors la vue par l'autre bout du câble.
		if source != near:
			rank = -rank - 1
		var custom: Vector4 = Vector4(STATE_CODES[link.state], get_density(load.get_amount(link)), _get_opening(link), rank)
		_slots[link.id] = Vector2i(_flow.count, _marks.count)
		_copper.add(path.start, path.span, path.shape, custom)
		_flow.add(path.start, path.span, path.shape, custom)
		if link.state == NetworkLink.CUT:
			_marks.add(path.start, path.span, path.shape, custom)
	for batch: CableBatch in [_copper, _flow, _marks]:
		batch.commit()
	_terminals.rebuild(places)


# Pendant une rupture, seule l'ouverture des câbles coupés est réécrite : le réseau n'est pas relu.
func _update_openings() -> void:
	for id: int in _openings:
		var opening: float = _get_opening(_network.links[id])
		_copper.set_opening(_slots[id].x, opening)
		_flow.set_opening(_slots[id].x, opening)
		_marks.set_opening(_slots[id].y, opening)
	for batch: CableBatch in [_copper, _flow, _marks]:
		batch.commit()


# Un câble qui vient d'être coupé s'ouvre d'un coup sec. Renvoie true tant que l'un d'eux bouge.
func _advance_openings(delta: float) -> bool:
	if _changed:
		for id: int in _openings.keys():
			if not _network.links.has(id) or _network.links[id].state != NetworkLink.CUT:
				_openings.erase(id)
		for link: NetworkLink in _network.links.values():
			if link.state == NetworkLink.CUT and not _openings.has(link.id):
				_openings[link.id] = 0.0
	var moving: bool = false
	for id: int in _openings:
		if _openings[id] < 1.0:
			_openings[id] = minf(_openings[id] + delta / CUT_SECONDS, 1.0)
			moving = true
	return moving


func _get_opening(link: NetworkLink) -> float:
	return ease(_openings.get(link.id, 0.0), 0.3)


static func _get_center(cell: Vector2i) -> Vector3:
	return Vector3(cell.x, CableRoutes.HEIGHT, cell.y)


# Un tapis ne gêne aucun câble : en poser un ne redessine rien.
func _on_building_placed(building: Building) -> void:
	if not building.is_conveyor():
		_changed = true


static func _get_distance_to_ray(path: CablePath, origin: Vector3, direction: Vector3) -> float:
	var far: Vector3 = origin + direction * PICK_RANGE
	var best: float = INF
	for i: int in PATH_STEPS:
		var pair: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
				path.get_point(float(i) / PATH_STEPS), path.get_point(float(i + 1) / PATH_STEPS), origin, far)
		best = minf(best, pair[0].distance_to(pair[1]))
	return best


# --- Animation ---

func _advance_flow(delta: float) -> void:
	var ratio: float = _network.get_energy_ratio()
	_active_phase = fposmod(_active_phase + delta * ACTIVE_SPEED, TRAIN)
	_slowed_phase = fposmod(_slowed_phase + delta * SLOWED_SPEED * ratio, TRAIN)
	_flow_material.set_shader_parameter("active_phase", _active_phase)
	_flow_material.set_shader_parameter("slowed_phase", _slowed_phase)


func _advance_reveal(delta: float) -> void:
	var target: float = 1.0 if enabled else 0.0
	if _reveal != target:
		_reveal = move_toward(_reveal, target, delta / (REVEAL_SECONDS if enabled else HIDE_SECONDS))
	_show_reveal()


func _show_reveal() -> void:
	_flow.visible = _reveal > 0.0
	_backdrop.visible = _reveal > 0.0
	_backdrop_material.set_shader_parameter("strength", smoothstep(0.0, 0.6, _reveal))
	_flow_material.set_shader_parameter("reveal_front", _reveal * (_depth + REVEAL_MARGIN))


# --- Construction des nœuds ---

func _add_batch(mesh: Mesh, area: AABB) -> CableBatch:
	var batch: CableBatch = CableBatch.new(mesh, area)
	add_child(batch)
	return batch


func _build_guide() -> void:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = GUIDE_COLOR
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_guide.mesh = ImmediateMesh.new()
	_guide.material_override = material
	add_child(_guide)


func _make_quad(material: Material) -> QuadMesh:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	quad.material = material
	return quad


static func _make_material(shader: Shader, priority: int = 0) -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = shader
	material.render_priority = priority
	return material
