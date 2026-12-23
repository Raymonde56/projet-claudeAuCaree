class_name BlackoutEffects
extends Node3D
## Coupure de courant : les lampes vacillent pendant l'alerte, puis le quartier s'éteint lampe par lampe.
## Les lampes des bâtiments sont sur leurs modèles : cette vue annonce seulement leur niveau.

## Niveau de la lampe d'un bâtiment : 1 = normal, 0 = éteinte. Émis seulement quand il change.
signal lamp_level_changed(building_id: int, level: float)

const SHADE: Shader = preload("res://visuels/effets/district_shade.gdshader")
const SHADE_HEIGHT: float = 8.0
## La nuit passe derrière les étincelles et la poussière.
const SHADE_PRIORITY: int = -10

enum Mode { LIT, WARNING, FALLING, DARK, RETURNING }

var mode: Mode = Mode.LIT

var _feel: EffectsFeel
var _factory: FactorySystem
var _blackout: BlackoutSystem
var _grid: LampGrid
var _time: float = 0.0
var _warning_length: float = 1.0
var _darkness: PackedFloat32Array = []
var _image: Image
var _texture: ImageTexture
var _shade: MeshInstance3D = MeshInstance3D.new()
var _shade_material: ShaderMaterial = ShaderMaterial.new()
# Bâtiment -> niveau de sa lampe, pour ceux qui ne sont pas à 1.
var _levels: Dictionary[int, float] = {}
# Parcelle -> bâtiments du quartier qui ont une lampe : ni les convoyeurs, ni le noyau, qui garde son courant.
var _lamps: Dictionary[int, Array] = {}
var _are_lamps_stale: bool = false


func _init(feel: EffectsFeel, factory: FactorySystem, blackout: BlackoutSystem) -> void:
	_feel = feel
	_factory = factory
	_blackout = blackout
	_build_shade()
	Events.building_placed.connect(func(_id: int, _t: StringName, _c: Vector2i, _r: int) -> void: _are_lamps_stale = true)
	Events.building_removed.connect(_on_building_removed)
	Events.zone_power_changed.connect(_on_power_changed)
	if blackout.is_dark:
		_on_power_changed(blackout.district.id, false)
		_time = _grid.get_fall_duration()


func refresh(delta: float) -> void:
	_time += delta
	_update_mode()
	if mode == Mode.LIT:
		return
	if _are_lamps_stale:
		_sort_lamps()
	_update_darkness()


## Obscurité du quartier sur une cellule : 0 = éclairée, 1 = éteinte.
func get_darkness(cell: Vector2i) -> float:
	if mode == Mode.LIT or not _grid.area.has_point(Vector2(cell)):
		return 0.0
	return _darkness[_grid.find_patch(cell)]


func get_lamp_level(building_id: int) -> float:
	return _levels.get(building_id, 1.0)


func _on_building_removed(id: int, _cause: StringName) -> void:
	_levels.erase(id)
	_are_lamps_stale = true


func _on_power_changed(_zone: StringName, powered: bool) -> void:
	if powered:
		if _grid != null:
			_enter(Mode.RETURNING)
		return
	_watch(_blackout.district)
	_enter(Mode.FALLING)


# Aucun signal n'annonce la fin d'une alerte évitée par un générateur : la phase se lit à chaque image.
func _update_mode() -> void:
	var is_warned: bool = _blackout.phase == BlackoutSystem.Phase.WARNING
	if is_warned and mode in [Mode.LIT, Mode.RETURNING]:
		_watch(_blackout.district)
		_warning_length = maxf(_blackout.time_left, 0.01)
		_enter(Mode.WARNING)
	elif mode == Mode.WARNING and not is_warned:
		_finish()
	elif mode == Mode.FALLING and _time >= _grid.get_fall_duration():
		_update_darkness()
		_enter(Mode.DARK)
	elif mode == Mode.RETURNING and _time >= _grid.get_return_duration():
		_finish()


func _watch(district: District) -> void:
	if _grid != null and mode != Mode.LIT and _grid.area.get_center() == Rect2(district.area).get_center() - Vector2.ONE / 2.0:
		return
	# Le quartier précédent finissait peut-être de se rallumer.
	_relight()
	_lamps.clear()
	_grid = LampGrid.new(_feel, district.area, hash(district.id))
	_darkness.resize(_grid.count())
	_darkness.fill(0.0)
	_are_lamps_stale = true
	_image = Image.create_empty(_grid.size.x, _grid.size.y, false, Image.FORMAT_RF)
	_texture = ImageTexture.create_from_image(_image)
	var center: Vector2 = _grid.area.get_center()
	_shade.position = Vector3(center.x, SHADE_HEIGHT / 2.0 - 0.1, center.y)
	(_shade.mesh as BoxMesh).size = Vector3(_grid.area.size.x, SHADE_HEIGHT, _grid.area.size.y)
	_shade_material.set_shader_parameter("darkness", _texture)
	_shade_material.set_shader_parameter("area", Vector4(_grid.area.position.x, _grid.area.position.y, _grid.area.size.x, _grid.area.size.y))


func _enter(next: Mode) -> void:
	mode = next
	_time = 0.0
	_shade.visible = true


func _finish() -> void:
	mode = Mode.LIT
	_shade.visible = false
	_relight()


func _relight() -> void:
	_darkness.fill(0.0)
	for patch: int in _lamps:
		_announce(patch)


func _update_darkness() -> void:
	if mode == Mode.DARK:
		return
	var has_changed: bool = false
	for patch: int in _darkness.size():
		var value: float = _get_patch_darkness(patch)
		if value != _darkness[patch]:
			_darkness[patch] = value
			@warning_ignore("integer_division")
			_image.set_pixel(patch % _grid.size.x, patch / _grid.size.x, Color(value, 0.0, 0.0))
			_announce(patch)
			has_changed = true
	if has_changed:
		_texture.update(_image)


func _get_patch_darkness(patch: int) -> float:
	match mode:
		Mode.WARNING:
			return _grid.get_warning(patch, _time, 1.0 - _blackout.time_left / _warning_length)
		Mode.RETURNING:
			return _grid.get_return(patch, _time)
		_:
			return _grid.get_fall(patch, _time)


# Un bâtiment posé pendant la coupure prend aussitôt le niveau de sa parcelle.
func _sort_lamps() -> void:
	_are_lamps_stale = false
	_lamps.clear()
	for building: Building in _factory.buildings.values():
		if building.is_conveyor() or building.type.id == NetworkSystem.CORE or not _grid.area.has_point(Vector2(building.cell)):
			continue
		var patch: int = _grid.find_patch(building.cell)
		var ids: Array = _lamps.get_or_add(patch, [])
		ids.append(building.id)
	for patch: int in _lamps:
		_announce(patch)


func _announce(patch: int) -> void:
	var level: float = 1.0 - _darkness[patch]
	for id: int in _lamps.get(patch, []):
		if level == get_lamp_level(id):
			continue
		if level == 1.0:
			_levels.erase(id)
		else:
			_levels[id] = level
		lamp_level_changed.emit(id, level)


func _build_shade() -> void:
	_shade_material.shader = SHADE
	_shade_material.render_priority = SHADE_PRIORITY
	_shade_material.set_shader_parameter("strength", _feel.shade_strength)
	_shade.mesh = BoxMesh.new()
	_shade.material_override = _shade_material
	_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shade.visible = false
	add_child(_shade)
