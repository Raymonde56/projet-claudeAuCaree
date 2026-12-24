class_name ControlMap
extends RefCounted
## Ce que l'IA tient, cellule par cellule : 0 = lui échappe (rouillé), 1 = tenu (propre).
## Les shaders lisent cette carte. Une cellule change en douceur, plus vite à la prise qu'à la perte.

const MARGIN: int = 1
## Portée de la propreté autour d'un bâtiment relié, en cellules.
const REACH: float = 1.6
const NODE_REACH: float = 3.2
## Largeur de la bordure, où l'emprise décroît.
const FADE: float = 1.6
const GAIN_PER_SECOND: float = 0.7
const LOSS_PER_SECOND: float = 0.25

var texture: ImageTexture

var _size: Vector2i
var _values: PackedFloat32Array = []
var _targets: PackedFloat32Array = []
## Cellules qui n'ont pas encore atteint leur valeur.
var _moving: PackedInt32Array = []


func _init(zone_size: Vector2i) -> void:
	_size = zone_size + Vector2i.ONE * MARGIN * 2
	_values.resize(_size.x * _size.y)
	_targets.resize(_size.x * _size.y)
	texture = ImageTexture.create_from_image(_make_image())


## Branche un matériau qui inclut usure.gdshaderinc.
func apply_to(material: ShaderMaterial) -> void:
	material.set_shader_parameter("control_map", texture)
	material.set_shader_parameter("zone_size", Vector2(_size - Vector2i.ONE * MARGIN * 2))


func get_value(cell: Vector2i) -> float:
	return _values[_get_index(cell)]


## Recalcule l'emprise. Un quartier privé de courant reste à l'IA ; un câble coupé le lui fait perdre.
func update_targets(factory: FactorySystem, network: NetworkSystem) -> void:
	_targets.fill(0.0)
	var lost: Array[Vector2i] = []
	for building: Building in factory.buildings.values():
		if building.is_conveyor():
			continue
		if not network.is_cabled(building):
			lost.append(building.cell)
			continue
		var is_node: bool = building.type.kind == BuildingType.Kind.NETWORK
		_spread(building.cell, NODE_REACH if is_node else REACH)
	# Une machine qui échappe à l'IA reste rouillée, même entourée de machines reliées.
	for cell: Vector2i in lost:
		_targets[_get_index(cell)] = 0.0
	_moving.clear()
	for i: int in _values.size():
		if _values[i] != _targets[i]:
			_moving.append(i)


## Fait avancer les transitions. `delta` en secondes réelles : le décor vit aussi pendant la pause.
func advance(delta: float) -> void:
	if _moving.is_empty():
		return
	var still_moving: PackedInt32Array = []
	for i: int in _moving:
		var speed: float = GAIN_PER_SECOND if _values[i] < _targets[i] else LOSS_PER_SECOND
		_values[i] = move_toward(_values[i], _targets[i], speed * delta)
		if _values[i] != _targets[i]:
			still_moving.append(i)
	_moving = still_moving
	texture.update(_make_image())


## Passe tout de suite à l'état final (chargement d'une partie).
func finish() -> void:
	_values = _targets.duplicate()
	_moving.clear()
	texture.update(_make_image())


func _spread(center: Vector2i, reach: float) -> void:
	var span: int = ceili(reach)
	for y: int in range(-span, span + 1):
		for x: int in range(-span, span + 1):
			var cell: Vector2i = center + Vector2i(x, y)
			if not Rect2i(-Vector2i.ONE * MARGIN, _size).has_point(cell):
				continue
			var strength: float = clampf((reach - Vector2(x, y).length()) / FADE, 0.0, 1.0)
			var index: int = _get_index(cell)
			_targets[index] = maxf(_targets[index], smoothstep(0.0, 1.0, strength))


func _get_index(cell: Vector2i) -> int:
	return (cell.y + MARGIN) * _size.x + cell.x + MARGIN


func _make_image() -> Image:
	return Image.create_from_data(_size.x, _size.y, false, Image.FORMAT_RF, _values.to_byte_array())
