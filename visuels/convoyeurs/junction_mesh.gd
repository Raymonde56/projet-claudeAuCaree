class_name JunctionMesh
extends RefCounted
## Pièces mobiles des fusionneurs et des répartiteurs : tapis, rouleaux et galets orientables.
## Le bâti fixe est un modèle de assets/modeles/source/jonctions.py.
##
## Repère de la cellule : +X = avant de la pièce, +Z = sa droite. Les côtés sont des quarts de tour
## dans le sens horaire : 0 avant, 1 droite, 2 arrière, 3 gauche.

const FRONT: int = 0
const RIGHT: int = 1
const BACK: int = 2
const LEFT: int = 3
const SIDES: Array[int] = [FRONT, RIGHT, BACK, LEFT]

const EDGE: float = 0.5
const HALF_BELT: float = ConveyorMesh.WIDTH / 2.0
## Les tapis passent sous les longerons d'un cheveu, pour ne laisser aucun jour.
const TUCK: float = 0.01
## Rouleaux entre le tapis central et le bord de la cellule.
const ROLLER_COUNT: int = 3
const ROLLER_RADIUS: float = 0.018
const ROLLER_ZONE: float = 0.115
const ROLLER_SIDES: int = 10
## Un répartiteur : tapis d'entrée court, puis une table de galets.
const ENTRY_BELT_END: float = -0.33
const WHEELS_PER_ROW: int = 5
const WHEEL_PITCH: float = 0.13
const WHEEL_RADIUS: float = 0.044
const WHEEL_WIDTH: float = 0.05
const WHEEL_SIDES: int = 12


## Tapis et rouleaux d'un fusionneur : un tapis file vers l'avant, les côtés arrivent sur des rouleaux.
static func build_merger(inputs: Array[int], belt_material: Material, frame_material: Material) -> ArrayMesh:
	var belt: SurfaceTool = ConveyorMesh.begin(belt_material, FactoryMaterials.Id.RUBBER)
	var rollers: SurfaceTool = ConveyorMesh.begin(frame_material, FactoryMaterials.Id.STEEL)
	var start: float = -EDGE if BACK in inputs else -HALF_BELT - TUCK
	var left: float = _get_belt_edge(LEFT in inputs)
	var right: float = _get_belt_edge(RIGHT in inputs)
	_add_belt(belt, start, EDGE, -left, right)
	for side: int in [LEFT, RIGHT]:
		if side in inputs:
			_add_rollers(rollers, side)
	return rollers.commit(belt.commit())


## Tapis d'entrée et rouleaux de sortie d'un répartiteur. Ses galets sont un modèle à part.
static func build_splitter(outputs: Array[int], belt_material: Material, frame_material: Material) -> ArrayMesh:
	var belt: SurfaceTool = ConveyorMesh.begin(belt_material, FactoryMaterials.Id.RUBBER)
	var rollers: SurfaceTool = ConveyorMesh.begin(frame_material, FactoryMaterials.Id.STEEL)
	_add_belt(belt, -EDGE, ENTRY_BELT_END, -HALF_BELT, HALF_BELT)
	for side: int in outputs:
		_add_rollers(rollers, side)
	return rollers.commit(belt.commit())


## Table de galets. UV2 porte l'axe de chaque galet, autour duquel le shader le fait pivoter.
static func build_wheels(material: Material) -> ArrayMesh:
	var builder: SurfaceTool = ConveyorMesh.begin(material, FactoryMaterials.Id.STEEL)
	var first: float = -WHEEL_PITCH * (WHEELS_PER_ROW - 1) / 2.0
	for row: int in WHEELS_PER_ROW:
		for column: int in WHEELS_PER_ROW:
			var pivot: Vector2 = Vector2(first + column * WHEEL_PITCH, first + row * WHEEL_PITCH)
			builder.set_uv2(pivot)
			var center: Vector3 = Vector3(pivot.x, ConveyorMesh.HEIGHT - WHEEL_RADIUS, pivot.y)
			_add_cylinder(builder, center, Vector3.BACK * WHEEL_WIDTH / 2.0, WHEEL_RADIUS, WHEEL_SIDES)
	return builder.commit()


static func _get_belt_edge(is_open: bool) -> float:
	return EDGE - ROLLER_ZONE if is_open else HALF_BELT + TUCK


static func _add_belt(builder: SurfaceTool, from: float, to: float, left: float, right: float) -> void:
	var top: float = ConveyorMesh.HEIGHT
	var bottom: float = top - ConveyorMesh.BELT_THICKNESS
	ConveyorMesh.add_quad(builder, [Vector3(from, top, left), Vector3(to, top, left), Vector3(to, top, right),
			Vector3(from, top, right)], Vector3.UP)
	for x: float in [from, to]:
		ConveyorMesh.add_quad(builder, [Vector3(x, top, left), Vector3(x, top, right), Vector3(x, bottom, right),
				Vector3(x, bottom, left)], Vector3.RIGHT * (x - (from + to) / 2.0))
	for z: float in [left, right]:
		ConveyorMesh.add_quad(builder, [Vector3(from, top, z), Vector3(to, top, z), Vector3(to, bottom, z),
				Vector3(from, bottom, z)], Vector3.BACK * (z - (left + right) / 2.0))


static func _add_rollers(builder: SurfaceTool, side: int) -> void:
	var outward: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, -side * PI / 2.0)
	var half_length: Vector3 = outward.cross(Vector3.UP) * HALF_BELT
	for i: int in ROLLER_COUNT:
		var distance: float = EDGE - ROLLER_ZONE * (i + 0.5) / ROLLER_COUNT
		var center: Vector3 = outward * distance + Vector3.UP * (ConveyorMesh.HEIGHT - ROLLER_RADIUS)
		_add_cylinder(builder, center, half_length, ROLLER_RADIUS, ROLLER_SIDES)


## `half_axis` : du centre à l'un des bouts, à l'horizontale.
static func _add_cylinder(builder: SurfaceTool, center: Vector3, half_axis: Vector3, radius: float, sides: int) -> void:
	var across: Vector3 = half_axis.normalized().cross(Vector3.UP)
	for i: int in sides:
		var a: Vector3 = _get_rim(across, radius, i, sides)
		var b: Vector3 = _get_rim(across, radius, i + 1, sides)
		ConveyorMesh.add_quad(builder, [center - half_axis + a, center + half_axis + a, center + half_axis + b,
				center - half_axis + b], a + b)
		for end: Vector3 in [-half_axis, half_axis]:
			ConveyorMesh.add_quad(builder, [center + end, center + end + a, center + end + (a + b) / 2.0, center + end + b], end)


static func _get_rim(across: Vector3, radius: float, index: int, sides: int) -> Vector3:
	var angle: float = TAU * index / sides
	return (across * cos(angle) + Vector3.UP * sin(angle)) * radius
