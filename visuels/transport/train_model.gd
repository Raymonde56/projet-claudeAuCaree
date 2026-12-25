class_name TrainModel
extends Node3D
## Le train à l'écran : une locomotive et ses wagons. Chacun repose sur deux bogies qui suivent la voie.

const LOCO: StringName = &"train_loco"
const WAGON: StringName = &"train_wagon"
const AXLE: StringName = &"train_axle"
## Mêmes mesures que assets/modeles/source/trains.py.
const GAUGE: float = 0.42
const WHEEL_RADIUS: float = 0.1
const AXLE_OFFSET: float = 0.13
const LOCO_BOGIE: float = 0.52
const WAGON_BOGIE: float = 0.45
## Milieu de chaque véhicule depuis le milieu du train, locomotive en tête.
const PLACES: PackedFloat32Array = [2.32, 0.66, -0.87, -2.4]
## Benne : premier item, écarts, colonnes en longueur et en largeur.
const BED_CORNER: Vector3 = Vector3(-0.6, 0.278, -0.2)
const BED_GAP: Vector3 = Vector3(0.2, 0.085, 0.2)
const BED_COLUMNS: Vector2i = Vector2i(7, 3)

var piles: Array[CargoPile] = []

var _cars: Array[Node3D] = []
var _axles: Array[MeshInstance3D] = []


func _init(material: Material) -> void:
	for i: int in PLACES.size():
		var car: Node3D = Node3D.new()
		add_child(car)
		_cars.append(car)
		car.add_child(_make_mesh(LOCO if i == 0 else WAGON, material))
		for bogie: float in [-1.0, 1.0]:
			for side: float in [-1.0, 1.0]:
				var axle: MeshInstance3D = _make_mesh(AXLE, material)
				axle.position = Vector3(bogie * _get_bogie(i) + side * AXLE_OFFSET, WHEEL_RADIUS, 0.0)
				car.add_child(axle)
				_axles.append(axle)
		if i > 0:
			var pile: CargoPile = CargoPile.new(BED_CORNER, BED_GAP, BED_COLUMNS, TruckModel.ITEM_SIZE, material)
			car.add_child(pile)
			piles.append(pile)


## `find_point` : Callable(distance) -> Vector3, dessus du rail à cette distance de la gare de départ. `size` : échelle.
func show_at(find_point: Callable, reach: float, size: float = 1.0) -> void:
	for i: int in _cars.size():
		var middle: float = reach + PLACES[i] * size
		var front: Vector3 = find_point.call(middle + _get_bogie(i) * size)
		var back: Vector3 = find_point.call(middle - _get_bogie(i) * size)
		var way: Vector3 = front - back
		_cars[i].transform = Transform3D(Basis(Vector3.UP, -Vector2(way.x, way.z).angle()).scaled(Vector3.ONE * size), (front + back) / 2.0)
	for axle: MeshInstance3D in _axles:
		axle.rotation.z = fposmod(-reach / (WHEEL_RADIUS * size), TAU)


static func _get_bogie(index: int) -> float:
	return LOCO_BOGIE if index == 0 else WAGON_BOGIE


static func _make_mesh(model_id: StringName, material: Material) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = ModelLibrary.get_mesh(model_id)
	instance.material_override = material
	return instance
