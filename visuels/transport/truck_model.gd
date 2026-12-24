class_name TruckModel
extends Node3D
## Le camion à l'écran : ses deux essieux suivent la voie, ses roues tournent, sa caisse accuse freinages et virages.

## Une voie fait un demi-mètre de large : le modèle est réduit pour y tenir.
const SIZE: float = 0.72
## Essieux avant et arrière, depuis le milieu du camion. Mêmes mesures que assets/modeles/source/transport.py.
const FRONT_AXLE: float = 0.5
const REAR_AXLE: float = -0.44
const WHEEL_RADIUS: float = 0.115
const WHEEL_SIDE: float = 0.232
const TRUCK: StringName = &"truck"
const WHEEL: StringName = &"truck_wheel"
## Benne : premier item, écarts, colonnes en longueur et en largeur.
const BED_CORNER: Vector3 = Vector3(-0.62, 0.206, -0.18)
const BED_GAP: Vector3 = Vector3(0.19, 0.085, 0.18)
const BED_COLUMNS: Vector2i = Vector2i(5, 3)
const ITEM_SIZE: float = 0.62
## Inclinaison de la caisse, en radians par unité d'accélération.
const PITCH_PER_ACCELERATION: float = 0.012
const ROLL_PER_ACCELERATION: float = 0.016
const MAX_LEAN: float = 0.05
const LEAN_EASE: float = 5.0
## Écart regardé de part et d'autre de l'essieu avant pour braquer les roues, en mètres.
const STEER_REACH: float = 0.2
const SIGNAL_SIZE: Vector3 = Vector3(0.05, 0.03, 0.34)
const SIGNAL_PLACE: Vector3 = Vector3(0.6, 0.55, 0.0)
const SIGNAL_LIGHT: float = 1.6

## En panne : la caisse penche, et une pointe rouge le montre de loin, comme au-dessus d'un saboteur à l'œuvre.
const SAG: float = 0.09
const MARK_COLOR: Color = Color("d0492f")
const MARK_SIZE: Vector2 = Vector2(0.36, 0.42)
const MARK_HEIGHT: float = 1.15

var pile: CargoPile

var _body: Node3D = Node3D.new()
var _wheels: Array[Node3D] = []
var _steering: Array[Node3D] = []
var _last_speed: float = 0.0
var _lean: Vector2 = Vector2.ZERO


# Lampe blanche au bord du toit : l'IA conduit.
var _signal: MeshInstance3D = MeshInstance3D.new()
var _mark: MeshInstance3D = MeshInstance3D.new()


func _init(material: Material) -> void:
	add_child(_body)
	_body.add_child(_make_mesh(TRUCK, material))
	pile = CargoPile.new(BED_CORNER, BED_GAP, BED_COLUMNS, ITEM_SIZE, material)
	_body.add_child(pile)
	for x: float in [FRONT_AXLE, REAR_AXLE]:
		for side: float in [-1.0, 1.0]:
			var pivot: Node3D = Node3D.new()
			pivot.position = Vector3(x, WHEEL_RADIUS, side * WHEEL_SIDE)
			var wheel: MeshInstance3D = _make_mesh(WHEEL, material)
			pivot.add_child(wheel)
			add_child(pivot)
			_wheels.append(wheel)
			if x == FRONT_AXLE:
				_steering.append(pivot)
	_body.add_child(_signal)
	_signal.position = SIGNAL_PLACE
	_signal.mesh = _make_signal_mesh()
	_signal.hide()
	_mark.mesh = _make_mark_mesh()
	_mark.position.y = MARK_HEIGHT
	_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mark.hide()
	add_child(_mark)
	scale = Vector3.ONE * SIZE


func show_self_driven(is_self_driven: bool) -> void:
	_signal.visible = is_self_driven


func show_broken(is_broken: bool) -> void:
	_mark.visible = is_broken


## `place` : position du camion sur sa ligne. `speed` : en mètres par seconde. `game_delta` : secondes de jeu écoulées.
func show_at(route: LineRoute, place: float, speed: float, game_delta: float) -> void:
	var front: Vector2 = route.get_point(place, FRONT_AXLE * SIZE)
	var back: Vector2 = route.get_point(place, REAR_AXLE * SIZE)
	var way: Vector2 = (front - back).normalized()
	var middle: Vector2 = back - way * REAR_AXLE * SIZE
	position = Vector3(middle.x, RoadMesh.ROAD_HEIGHT, middle.y)
	rotation.y = -way.angle()
	var ahead: Vector2 = route.get_point(place, FRONT_AXLE * SIZE + STEER_REACH) - route.get_point(place, FRONT_AXLE * SIZE - STEER_REACH)
	var steer: float = way.angle_to(ahead)
	for pivot: Node3D in _steering:
		pivot.rotation.y = -steer
	for wheel: MeshInstance3D in _wheels:
		wheel.rotation.z = fposmod(-route.get_distance(place) / (WHEEL_RADIUS * SIZE), TAU)
	if game_delta <= 0.0:
		return
	var acceleration: float = (speed - _last_speed) / game_delta
	_last_speed = speed
	# Virage : plus il est serré et rapide, plus la caisse penche vers l'extérieur.
	var side_acceleration: float = speed * speed * tan(steer) / ((FRONT_AXLE - REAR_AXLE) * SIZE)
	var target: Vector2 = Vector2(acceleration * PITCH_PER_ACCELERATION, side_acceleration * ROLL_PER_ACCELERATION)
	_lean = _lean.lerp(target.clampf(-MAX_LEAN, MAX_LEAN), 1.0 - exp(-LEAN_EASE * game_delta))
	_body.rotation = Vector3(-_lean.y + (SAG if _mark.visible else 0.0), 0.0, _lean.x)


static func _make_signal_mesh() -> BoxMesh:
	var lamp: StandardMaterial3D = StandardMaterial3D.new()
	lamp.albedo_color = UiPalette.AI_SIGNAL
	lamp.emission_enabled = true
	lamp.emission = UiPalette.AI_SIGNAL
	lamp.emission_energy_multiplier = SIGNAL_LIGHT
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = SIGNAL_SIZE
	mesh.material = lamp
	return mesh


static func _make_mark_mesh() -> CylinderMesh:
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = MARK_COLOR
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = MARK_SIZE.x / 2.0
	mesh.bottom_radius = 0.0
	mesh.height = MARK_SIZE.y
	mesh.radial_segments = 4
	mesh.rings = 1
	mesh.material = paint
	return mesh


static func _make_mesh(model_id: StringName, material: Material) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = ModelLibrary.get_mesh(model_id)
	instance.material_override = material
	return instance
