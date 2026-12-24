class_name TruckModel
extends Node3D
## Le camion à l'écran : ses deux essieux suivent la voie, ses roues tournent, sa caisse accuse freinages et virages.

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
const BEAM_PLACE: Vector3 = Vector3(0.78, 0.26, 0.0)
const BEAM_RANGE: float = 4.5
const BEAM_ANGLE: float = 34.0
const BEAM_ENERGY: float = 1.4
const BEAM_DIP: float = -0.2

var pile: CargoPile

var _body: Node3D = Node3D.new()
var _wheels: Array[Node3D] = []
var _steering: Array[Node3D] = []
var _last_speed: float = 0.0
var _lean: Vector2 = Vector2.ZERO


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
	var beam: SpotLight3D = SpotLight3D.new()
	beam.position = BEAM_PLACE
	beam.rotation = Vector3(BEAM_DIP, -PI / 2.0, 0.0)
	beam.light_color = FactoryMaterials.AI_SIGNAL
	beam.spot_range = BEAM_RANGE
	beam.spot_angle = BEAM_ANGLE
	beam.light_energy = BEAM_ENERGY
	_body.add_child(beam)


## `distance` : milieu du camion sur `path`. `game_delta` : secondes de jeu écoulées, 0 en pause.
func show_at(path: TruckPath, distance: float, speed: float, game_delta: float) -> void:
	var front: Vector2 = path.get_point(distance + FRONT_AXLE)
	var back: Vector2 = path.get_point(distance + REAR_AXLE)
	var way: Vector2 = (front - back).normalized()
	var middle: Vector2 = back - way * REAR_AXLE
	position = Vector3(middle.x, RoadMesh.ROAD_HEIGHT, middle.y)
	rotation.y = -way.angle()
	var ahead: Vector2 = path.get_point(distance + FRONT_AXLE + TruckPath.SPACING * 2.0) - path.get_point(distance + FRONT_AXLE - TruckPath.SPACING * 2.0)
	var steer: float = way.angle_to(ahead)
	for pivot: Node3D in _steering:
		pivot.rotation.y = -steer
	for wheel: MeshInstance3D in _wheels:
		wheel.rotation.z = fposmod(-distance / WHEEL_RADIUS, TAU)
	if game_delta <= 0.0:
		return
	var acceleration: float = (speed - _last_speed) / game_delta
	_last_speed = speed
	# Virage : plus il est serré et rapide, plus la caisse penche vers l'extérieur.
	var side_acceleration: float = speed * speed * tan(steer) / (FRONT_AXLE - REAR_AXLE)
	var target: Vector2 = Vector2(acceleration * PITCH_PER_ACCELERATION, side_acceleration * ROLL_PER_ACCELERATION)
	_lean = _lean.lerp(target.clampf(-MAX_LEAN, MAX_LEAN), 1.0 - exp(-LEAN_EASE * game_delta))
	_body.rotation = Vector3(-_lean.y, 0.0, _lean.x)


static func _make_mesh(model_id: StringName, material: Material) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = ModelLibrary.get_mesh(model_id)
	instance.material_override = material
	return instance
