class_name ChapterIntro
extends Node3D
## Cinématique d'ouverture d'un chapitre, jouée dans la vraie usine du joueur. Suit un ChapterPlan, ne modifie jamais la
## simulation. À la fin, ou si le joueur passe, tout est rendu comme avant et la caméra du jeu reprend au même endroit.

signal finished

const FADE_IN: float = 0.9
const SKIP_OUT: float = 0.18
const SKIP_IN: float = 0.35
## Une image très longue (chargement) ne fait pas sauter la cinématique.
const MAX_DELTA: float = 0.05
## Images gardées noires, le temps que les matières se compilent.
const WARM_FRAMES: int = 4
const NIGHT_SUN: float = 0.2
const NIGHT_AMBIENT: float = 0.17
const NIGHT_FOG: float = 0.03
const NIGHT_SUN_COLOR: Color = Color(0.6, 0.72, 0.76)
const HOLD_SECONDS: float = 1.0
const FLICKER_SECONDS: float = 0.55
const FLICKERS_PER_SECOND: float = 13.0
const HOUSE_LIGHT_HEIGHT: float = 0.4
const HOUSE_LIGHT_RANGE: float = 2.6
const HOUSE_LIGHT_ENERGY: float = 1.5
## Le bâtiment montré de près reçoit une lampe de plus, devant lui.
const HERO_LIGHT_PLACE: Vector3 = Vector3(1.0, 1.4, 1.3)
const HERO_LIGHT_RANGE: float = 4.0
const HERO_LIGHT_ENERGY: float = 1.6
## Largeur de la lisière du sol qui se découvre, en cellules.
const GROUND_EDGE: float = 5.0
const BRAZIER: StringName = &"brazier"
const FIRE_GROUP: int = 3
const FIRE_SCALE: float = 1.7
## Un camp n'a pas ses feux en triangle parfait : angle et écart de chacun.
const FIRE_SPOTS: Array[Vector2] = [Vector2(0.0, 0.4), Vector2(1.9, 2.3), Vector2(4.4, 3.4)]
const FIRE_LIGHT_RANGE: float = 9.0
const FIRE_LIGHT_ENERGY: float = 3.0
const FLAME: Shader = preload("res://visuels/cinematique/flame.gdshader")

var time: float = 0.0

var _plan: ChapterPlan
var _factory: FactorySystem
var _machines: MachinesView
var _camera: Camera3D = Camera3D.new()
var _game_camera: Camera3D
var _sun: DirectionalLight3D
var _environment: Environment
var _day: Dictionary[StringName, float] = {}
var _sun_color: Color
var _perimeter: Perimeter
# Bâtiment -> instant où il s'allume, et sa lumière au sol.
var _lamps: Dictionary[int, float] = {}
var _lights: Dictionary[int, OmniLight3D] = {}
var _flames: Array[MeshInstance3D] = []
var _fire_lights: Array[OmniLight3D] = []
var _hero_light: OmniLight3D
var _titles: ChapterTitle
var _warm: int = 0
var _skip_time: float = -1.0
var _is_over: bool = false


## `world` porte l'environnement ; il est copié, celui de la scène n'est jamais modifié.
func setup(plan: ChapterPlan, factory: FactorySystem, machines: MachinesView, game_camera: Camera3D, sun: DirectionalLight3D,
		world: WorldEnvironment, chapter: int, title: String) -> void:
	_plan = plan
	_factory = factory
	_machines = machines
	_game_camera = game_camera
	_sun = sun
	world.environment = world.environment.duplicate()
	_environment = world.environment
	_day = {&"sun": sun.light_energy, &"ambient": _environment.ambient_light_energy, &"fog": _environment.fog_light_energy}
	_sun_color = sun.light_color
	_camera.fov = game_camera.fov
	add_child(_camera)
	_camera.make_current()
	if plan.has_gate():
		_perimeter = Perimeter.new()
		add_child(_perimeter)
		var material: ShaderMaterial = FactoryMaterials.make_tiled_material()
		machines.control_map.apply_to(material)
		_perimeter.setup(plan.old_size, plan.gate, plan.outward, material)
	_prepare_lamps()
	for place: Vector2 in plan.fires:
		_add_fire(place)
	_titles = ChapterTitle.new()
	add_child(_titles)
	_titles.setup(chapter, title, plan.has_newcomers)
	show_at(0.0)


func skip() -> void:
	if _skip_time < 0.0 and time < _plan.track.get_end() - HOLD_SECONDS:
		_skip_time = 0.0


func _process(delta: float) -> void:
	if _warm < WARM_FRAMES:
		_warm += 1
		return
	var step: float = minf(delta, MAX_DELTA)
	if _is_over:
		# Le voile du passage se lève sur la vue du jeu.
		_skip_time += step
		_titles.show_veil(1.0 - (_skip_time - SKIP_OUT) / SKIP_IN)
		if _skip_time >= SKIP_OUT + SKIP_IN:
			queue_free()
		return
	time += step
	if _skip_time >= 0.0:
		_skip_time += step
	show_at(time)
	if _skip_time >= SKIP_OUT:
		_finish()
	elif _skip_time < 0.0 and time >= _plan.track.get_end():
		_finish()
		queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if _is_over:
		return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		skip()
	get_viewport().set_input_as_handled()


## Règle tout le décor pour cet instant. Le même instant donne toujours la même image.
func show_at(moment: float) -> void:
	_camera.global_transform = _plan.track.get_transform(moment)
	_show_night(1.0 - smoothstep(ChapterPlan.DAWN_START, _plan.track.get_end() - 0.6, moment))
	_show_lamps(moment)
	_show_fires(moment)
	if _perimeter != null:
		_perimeter.set_held(smoothstep(ChapterPlan.HOLD_START, ChapterPlan.OPEN_START, moment))
		_perimeter.set_open(ease((moment - ChapterPlan.OPEN_START) / (ChapterPlan.OPEN_END - ChapterPlan.OPEN_START), -1.9))
		_perimeter.set_sunk(moment - ChapterPlan.SINK_START)
		var found: float = smoothstep(ChapterPlan.OPEN_START, ChapterPlan.LAMPS_END, moment)
		var hidden: Vector2 = Vector2(_plan.old_size)
		_machines.show_ground(hidden.lerp(Vector2(_plan.new_size) + Vector2(_plan.outward) * GROUND_EDGE, found), GROUND_EDGE * (1.0 - found))
	_titles.show_at(moment, _plan.track.get_end())
	if _skip_time >= 0.0:
		_titles.show_veil(_skip_time / SKIP_OUT)
	else:
		_titles.show_veil(1.0 - moment / FADE_IN)


func _finish() -> void:
	_is_over = true
	_show_night(0.0)
	for id: int in _lamps:
		_machines.set_lamp_level(id, 1.0)
	_machines.show_whole_ground()
	_game_camera.make_current()
	for child: Node in get_children():
		if child != _titles:
			child.queue_free()
	finished.emit()


func _show_night(night: float) -> void:
	_sun.light_energy = lerpf(_day[&"sun"], NIGHT_SUN, night)
	_sun.light_color = _sun_color.lerp(NIGHT_SUN_COLOR, night)
	_environment.ambient_light_energy = lerpf(_day[&"ambient"], NIGHT_AMBIENT, night)
	_environment.fog_light_energy = lerpf(_day[&"fog"], NIGHT_FOG, night)
	for id: int in _lights:
		_lights[id].light_energy = HOUSE_LIGHT_ENERGY * night
	for light: OmniLight3D in _fire_lights:
		light.light_energy = FIRE_LIGHT_ENERGY * night
	if _hero_light != null:
		_hero_light.light_energy = HERO_LIGHT_ENERGY * night


func _prepare_lamps() -> void:
	for building: Building in _factory.buildings.values():
		# Au dernier chapitre, les machines du joueur s'allument aussi. Avant, seul le nouveau quartier attend sa lumière.
		if _machines.get_model(building.id) == null or (_plan.has_newcomers and not _plan.lamp_times.has(building.cell)):
			continue
		_lamps[building.id] = _plan.get_wave_time(building.cell)
		if building.type.id != VillageSystem.HOUSE:
			continue
		_lights[building.id] = _add_light(Vector3(building.cell.x, HOUSE_LIGHT_HEIGHT, building.cell.y), HOUSE_LIGHT_RANGE)
	if _plan.has_newcomers:
		_hero_light = _add_light(Vector3(_plan.hero.x, 0.0, _plan.hero.y) + HERO_LIGHT_PLACE, HERO_LIGHT_RANGE)


func _add_light(place: Vector3, light_range: float) -> OmniLight3D:
	var light: OmniLight3D = OmniLight3D.new()
	light.position = place
	light.omni_range = light_range
	light.light_color = FactoryMaterials.SODIUM_LAMP
	add_child(light)
	return light


func _show_lamps(moment: float) -> void:
	for id: int in _lamps:
		var level: float = get_lamp(moment - _lamps[id], id)
		_machines.set_lamp_level(id, level)
		if _lights.has(id):
			_lights[id].light_energy *= level
	if _hero_light != null:
		_hero_light.light_energy *= get_lamp(moment - _plan.lamp_times[Vector2i(_plan.hero)], 0)


## Une vieille lampe hésite avant de tenir. `since` : secondes depuis son allumage.
static func get_lamp(since: float, id: int) -> float:
	if since <= 0.0:
		return 0.0
	if since >= FLICKER_SECONDS:
		return 1.0
	var chance: float = fposmod(sin(id * 127.1 + floorf(since * FLICKERS_PER_SECOND) * 311.7) * 43758.5453, 1.0)
	return 1.0 if chance < 0.25 + 0.75 * since / FLICKER_SECONDS else 0.1


func _add_fire(place: Vector2) -> void:
	var material: ShaderMaterial = FactoryMaterials.make_object_material()
	_machines.control_map.apply_to(material)
	for i: int in FIRE_GROUP:
		var spot: Vector2 = place + Vector2.from_angle(place.x + FIRE_SPOTS[i].x) * FIRE_SPOTS[i].y
		var barrel: Node3D = ModelLibrary.instantiate(BRAZIER)
		barrel.position = Vector3(spot.x, 0.0, spot.y)
		barrel.scale = Vector3.ONE * FIRE_SCALE
		for mesh: Node in barrel.find_children("*", "MeshInstance3D", true, false):
			(mesh as MeshInstance3D).material_override = material
		add_child(barrel)
		_flames.append(_make_flame(barrel.position))
	_fire_lights.append(_add_light(Vector3(place.x, 1.6, place.y), FIRE_LIGHT_RANGE))


func _make_flame(place: Vector3) -> MeshInstance3D:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = FLAME
	material.set_shader_parameter("noise", FactoryMaterials.NOISE)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(1.5, 1.7)
	quad.center_offset = Vector3(0.0, 0.85, 0.0)
	var flame: MeshInstance3D = MeshInstance3D.new()
	flame.mesh = quad
	flame.material_override = material
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.position = place + Vector3.UP * 0.33 * FIRE_SCALE
	flame.set_instance_shader_parameter(&"shift", fposmod(place.x * 0.37, 1.0))
	add_child(flame)
	return flame


func _show_fires(moment: float) -> void:
	for i: int in _fire_lights.size():
		var start: float = lerpf(ChapterPlan.FIRES_START, ChapterPlan.FIRES_END, float(i) / _fire_lights.size())
		var level: float = smoothstep(start, start + 0.7, moment)
		var beat: float = 0.86 + 0.14 * sin(moment * 11.0 + i * 2.1) * sin(moment * 6.3 + i)
		_fire_lights[i].light_energy *= level * beat
		for k: int in FIRE_GROUP:
			_flames[i * FIRE_GROUP + k].set_instance_shader_parameter(&"strength", level)
