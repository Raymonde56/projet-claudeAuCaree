extends Node3D
## Barrage de la milice sur une route : deux panneaux de grille, un bidon en feu et deux miliciens de garde.
## Affichage provisoire, avec des modèles existants. La version définitive est au rôle B.

const PANEL: StringName = &"fence_panel"
const BRAZIER: StringName = &"brazier"
const FLAME: Shader = preload("res://visuels/cinematique/flame.gdshader")
## Places dans le barrage, en mètres : x en travers de la route, y le long de la route.
const PANEL_PLACES: Array[float] = [-0.5, 0.5]
const BRAZIER_PLACE: Vector2 = Vector2(0.72, 0.42)
const GUARD_PLACES: Array[Vector2] = [Vector2(-0.45, 0.42), Vector2(0.25, -0.45)]
const GUARD_TINT: float = 0.9
const FLAME_SIZE: Vector2 = Vector2(0.42, 0.6)
const FLAME_HEIGHT: float = 0.33
const LIGHT_HEIGHT: float = 0.8
const LIGHT_RANGE: float = 3.0
const LIGHT_ENERGY: float = 1.2
const HEIGHT: float = 3.0

var _roadblocks: RoadblockSystem
var _factory: FactorySystem
var _props: Node3D = Node3D.new()
var _crowd: FigureCrowd
var _slots: Array[int] = []


func setup(roadblocks: RoadblockSystem, factory: FactorySystem, control_map: ControlMap) -> void:
	_roadblocks = roadblocks
	_factory = factory
	var material: ShaderMaterial = FactoryMaterials.make_object_material()
	control_map.apply_to(material)
	for place: float in PANEL_PLACES:
		_add_prop(PANEL, Vector3(place, 0.0, 0.0), material)
	var fire: Vector3 = Vector3(BRAZIER_PLACE.x, 0.0, BRAZIER_PLACE.y)
	_add_prop(BRAZIER, fire, material)
	_add_flame(fire)
	add_child(_props)
	var size: Vector2 = Vector2(factory.zone.size)
	_crowd = FigureCrowd.new(&"militiaman", FigureRig.get_rest_joints(), AABB(Vector3(-1.0, -1.0, -1.0), Vector3(size.x + 1.0, HEIGHT, size.y + 1.0)))
	add_child(_crowd)
	Events.road_blocked_changed.connect(func(_cell: Vector2i, _is_blocked: bool) -> void: _show())
	_show()


## `game_time` : secondes de jeu.
func refresh(game_time: float) -> void:
	_crowd.clock = game_time
	_crowd.commit(game_time)


func _show() -> void:
	for slot: int in _slots:
		_crowd.remove(slot)
	_slots.clear()
	_props.visible = _roadblocks.is_blocked()
	if not _props.visible:
		return
	var cell: Vector2i = _roadblocks.cell
	# Les panneaux sont en travers : tournés d'un quart quand la route va de gauche à droite.
	var turn: float = PI / 2.0 if _factory.zone.roads.has(cell + Vector2i.RIGHT) or _factory.zone.roads.has(cell + Vector2i.LEFT) else 0.0
	_props.transform = Transform3D(Basis(Vector3.UP, turn), Vector3(cell.x, 0.0, cell.y))
	for place: Vector2 in GUARD_PLACES:
		var spot: Vector3 = _props.transform * Vector3(place.x, 0.0, place.y)
		var outward: Vector3 = _props.basis * Vector3(0.0, 0.0, signf(place.y))
		var slot: int = _crowd.add(FigureClips.Clip.WAIT, place.x, 1.0 / FigureClips.SECONDS[FigureClips.Clip.WAIT], GUARD_TINT)
		var heading: float = FigureWalker.get_heading(Vector2(outward.x, outward.z))
		_crowd.place(slot, Transform3D(Basis(Vector3.UP, heading).scaled(Vector3.ONE * VisitorsView.SIZE), spot))
		_slots.append(slot)


func _add_prop(model_id: StringName, place: Vector3, material: Material) -> void:
	var prop: MeshInstance3D = MeshInstance3D.new()
	prop.mesh = ModelLibrary.get_mesh(model_id)
	prop.material_override = material
	prop.position = place
	_props.add_child(prop)


func _add_flame(place: Vector3) -> void:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = FLAME
	material.set_shader_parameter("noise", FactoryMaterials.NOISE)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = FLAME_SIZE
	quad.center_offset = Vector3(0.0, FLAME_SIZE.y / 2.0, 0.0)
	var flame: MeshInstance3D = MeshInstance3D.new()
	flame.mesh = quad
	flame.material_override = material
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.position = place + Vector3.UP * FLAME_HEIGHT
	flame.set_instance_shader_parameter(&"strength", 1.0)
	_props.add_child(flame)
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = FactoryMaterials.SODIUM_LAMP
	light.light_energy = LIGHT_ENERGY
	light.omni_range = LIGHT_RANGE
	light.position = place + Vector3.UP * LIGHT_HEIGHT
	_props.add_child(light)
