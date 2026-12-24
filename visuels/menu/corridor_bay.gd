class_name CorridorBay
extends Node3D
## Une travée du couloir : ses pièces, ses lampes. Ses pièces ne changent plus une fois posées ;
## la même travée revient toujours avec les mêmes lampes.

const LENGTH: float = 8.0
## Une travée sur cinq porte un pont ; un poste de bras pour trois modules.
const BRIDGE_EVERY: int = 5
const CELL_EVERY: int = 3
## Écart entre deux rangs : les travées changent une à une, sans se suivre (nombre d'or).
const RANK_STEP: float = 0.618034

## Deux bâtiments du jeu sur chaque assise.
const MACHINE_PLACE: Vector3 = Vector3(5.5, 0.28, 1.3)
const MACHINE_SCALE: float = 2.5
## Une travée sur trois garde un meuble propre au couloir : vieux convoyeur à gauche, armoire de l'IA à droite.
const FURNITURE_EVERY: int = 3
## Voyants d'une machine que l'IA ne tient pas.
const LOOSE_LAMP: float = 0.5
const BANNER_TEXT: String = "LA CITÉ VOTE"
const BANNER_PLACE: Vector3 = Vector3(0.0, 4.83, 0.85)
const BANNER_FONT: Font = preload("res://assets/polices/barlow_condensed_semibold.ttf")

const LAMP_PLACE: Vector3 = Vector3(5.75, 4.36, 4.0)
const BULB_LEVEL: float = 3.2
const LAMP_ENERGY: float = 9.0
const LAMP_RANGE: float = 9.5
const LAMP_ANGLE: float = 64.0
const LAMP_HAZE: float = 2.2
const SIGNAL_PLACE: Vector3 = Vector3(3.5, 1.8, 0.0)
const SIGNAL_ENERGY: float = 0.9
const SIGNAL_RANGE: float = 5.5
const RIBBON_PLACE: Vector3 = Vector3(0.0, 7.6, 0.0)
const RIBBON_ENERGY: float = 1.6
const RIBBON_RANGE: float = 11.0
const NEGLIGIBLE: float = 0.004

var _index: int
var _look: CorridorLook
var _pieces: CorridorPieces
var _lamps: Array[Lamp] = []
var _arms: Array[CorridorArm] = []
var _machines: Array[CorridorMachine] = []


## Une lampe : sa pièce lumineuse et la lumière qui la suit.
class Lamp:
	var number: int
	var is_old: bool
	var meshes: Array[MeshInstance3D] = []
	var light: Light3D
	var energy: float


func _init(index: int, look: CorridorLook, pieces: CorridorPieces) -> void:
	_index = index
	_look = look
	_pieces = pieces
	_build_hall()
	for side: int in 2:
		_build_side(side)


func show_time(time: float) -> void:
	for lamp: Lamp in _lamps:
		var level: float = LampFlicker.get_level(time, lamp.number, _look.sodium_fault if lamp.is_old else _look.signal_fault)
		for mesh: MeshInstance3D in lamp.meshes:
			mesh.set_instance_shader_parameter(&"old_lamp" if lamp.is_old else &"power", level * (BULB_LEVEL if lamp.is_old else 1.0))
		lamp.light.light_energy = lamp.energy * level
	for arm: CorridorArm in _arms:
		arm.show_time(time)
	for machine: CorridorMachine in _machines:
		machine.show_time(time + _index * 1.7)


## Les ombres des vieilles lampes : chacune redessine toute la travée.
func set_lamp_shadows(is_enabled: bool) -> void:
	for lamp: Lamp in _lamps:
		lamp.light.shadow_enabled = lamp.is_old and is_enabled


func _build_hall() -> void:
	var ground: MeshInstance3D = _pieces.add(self, &"Floor", _look.hall_control)
	ground.material_override = _pieces.ground_material
	var panes: MeshInstance3D = _pieces.add(self, &"Panes", 0.0)
	panes.material_override = _pieces.glass_material
	panes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pieces.add(self, &"Frame", _look.hall_control)
	_pieces.add(self, &"RoofBars", _look.hall_control)
	if _has_bridge():
		_pieces.add(self, &"Bridge", _look.hall_control)
		if _look.has_banners:
			_add_banner()
	if _look.has_floor_lines:
		_pieces.add(self, &"FloorLines", 1.0, 1.0)
	if _look.has_ribbons:
		_pieces.add(self, &"Ribbons", 1.0, 1.0)
		var light: OmniLight3D = OmniLight3D.new()
		light.position = RIBBON_PLACE
		light.omni_range = RIBBON_RANGE
		light.light_color = FactoryMaterials.AI_SIGNAL
		light.light_energy = RIBBON_ENERGY
		light.light_specular = 0.0
		add_child(light)


# Côté 0 : à droite, celui de l'IA. Côté 1 : à gauche, tourné d'un demi-tour.
func _build_side(side: int) -> void:
	var root: Node3D = Node3D.new()
	root.rotation.y = PI * side
	add_child(root)
	var number: int = _index * 2 + side
	var rank: float = fposmod((_index + side * 0.5) * RANK_STEP + side * 0.31, 1.0)
	var is_held: bool = rank < (_look.held_left if side == 1 else _look.held_right)
	var is_modern: bool = rank < (_look.modern_left if side == 1 else _look.modern_right)
	var is_cased: bool = rank < _look.casings
	var control: float = _look.held_control if is_held or is_modern else _look.loose_control
	_pieces.add(root, &"Side", maxf(_look.hall_control, control * 0.6))
	_pieces.add(root, &"WalkwayOpen" if _has_bridge() else &"Walkway", _look.hall_control)
	if is_cased:
		_pieces.add(root, &"Casing", 1.0, 1.0)
	elif side == 1 or _index % 2 == 0:
		_add_old_lamp(root, number)
	if not is_modern and _get_chance(number, 5) < _look.cables:
		_pieces.add(root, &"Cables", _look.hall_control)
	if side == 1 and not is_modern and _get_chance(number, 9) < _look.rubble:
		_pieces.add(root, &"Rubble", 0.0)

	var meshes: Array[MeshInstance3D] = []
	if is_modern:
		var is_cell: bool = (_index + side) % CELL_EVERY == 1
		meshes.append(_pieces.add(root, &"Cell" if is_cell else &"Module", 1.0))
		if is_cell:
			_arms.append(_pieces.add_arm(root))
	elif _index % FURNITURE_EVERY == side:
		meshes.append(_pieces.add(root, &"OldBelt" if side == 1 else &"Cabinet", control))
	else:
		_pieces.add(root, &"Base", control)
		for place: int in 2:
			meshes.append_array(_add_machine(root, number * 2 + place, place, control, is_held))
	if is_held or is_modern:
		_add_signal(root, number, meshes)


func _add_machine(root: Node3D, number: int, place: int, control: float, is_held: bool) -> Array[MeshInstance3D]:
	var type: StringName = _look.machines[number % _look.machines.size()]
	var machine: CorridorMachine = _pieces.add_machine(root, type, control, is_held)
	machine.position = MACHINE_PLACE * Vector3(1.0, 1.0, 1.0 if place == 0 else -1.0)
	# La sortie des modèles est vers +X : elle donne sur l'allée.
	machine.rotation.y = PI
	machine.scale = Vector3.ONE * MACHINE_SCALE
	if not is_held:
		machine.set_light(&"old_lamp", LOOSE_LAMP)
	_machines.append(machine)
	return machine.meshes


func _add_banner() -> void:
	_pieces.add(self, &"Banner", 0.0)
	var text: Label3D = Label3D.new()
	text.text = BANNER_TEXT
	text.font = BANNER_FONT
	text.font_size = 160
	text.pixel_size = 0.0055
	text.modulate = CorridorPieces.MIST
	text.outline_size = 0
	text.shaded = true
	text.double_sided = false
	text.position = BANNER_PLACE
	add_child(text)


func _add_old_lamp(root: Node3D, number: int) -> void:
	var mesh: MeshInstance3D = _pieces.add(root, &"Lamp", 0.0)
	if get_rank(number) >= _look.sodium_lamps:
		return
	var light: SpotLight3D = SpotLight3D.new()
	light.position = LAMP_PLACE
	light.rotation.x = -PI / 2.0
	light.spot_range = LAMP_RANGE
	light.spot_angle = LAMP_ANGLE
	light.spot_attenuation = 1.2
	light.light_color = FactoryMaterials.SODIUM_LAMP
	light.light_volumetric_fog_energy = LAMP_HAZE
	_add_lamp(root, number, true, [mesh], light, LAMP_ENERGY)


func _add_signal(root: Node3D, number: int, meshes: Array[MeshInstance3D]) -> void:
	var light: OmniLight3D = OmniLight3D.new()
	light.position = SIGNAL_PLACE
	light.omni_range = SIGNAL_RANGE
	light.light_color = FactoryMaterials.AI_SIGNAL
	light.light_specular = 0.0
	_add_lamp(root, number + 100, false, meshes, light, SIGNAL_ENERGY)


func _add_lamp(root: Node3D, number: int, is_old: bool, meshes: Array[MeshInstance3D], light: Light3D, energy: float) -> void:
	var lamp: Lamp = Lamp.new()
	lamp.number = number
	lamp.is_old = is_old
	lamp.meshes = meshes
	lamp.light = light
	lamp.energy = energy
	root.add_child(light)
	_lamps.append(lamp)


func _has_bridge() -> bool:
	return _index % BRIDGE_EVERY == 2


## Rang d'un numéro, entre 0 et 1 : deux voisins ont des rangs éloignés.
static func get_rank(number: int) -> float:
	return fposmod(number * RANK_STEP, 1.0)


static func _get_chance(number: int, salt: int) -> float:
	return fposmod(number * RANK_STEP + salt * 0.377, 1.0)
