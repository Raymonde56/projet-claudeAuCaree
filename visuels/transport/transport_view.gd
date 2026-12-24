class_name TransportView
extends Node3D
## Dessine les routes, les limites des sites et les camions. Lit la simulation, sans la modifier.
##
## La route tient dans un seul maillage, et chaque modèle de camion dans un seul appel de dessin.

const TRUCK: StringName = &"truck"
const LOAD: StringName = &"truck_load"
const ROAD_HEIGHT: float = 0.012
const PAINT_HEIGHT: float = 0.018
const LINE_WIDTH: float = 0.04
const DASH: float = 0.42
const SITE_LINE: float = 0.07
## Plancher du plateau, relevé sur assets/modeles/source/transport.py.
const BED: Vector3 = Vector3(-0.21, 0.235, 0.0)
## Hauteur du chargement d'un camion presque vide, en part de sa hauteur pleine.
const LOW_LOAD: float = 0.35

var _transport: TransportSystem
var _trucks: MultiMesh
var _loads: MultiMesh


func setup(transport: TransportSystem, zone: Zone, control_map: ControlMap) -> void:
	_transport = transport
	if zone.roads.is_empty():
		set_process(false)
		return
	var ground: MeshInstance3D = MeshInstance3D.new()
	ground.mesh = _build_ground(zone)
	ground.material_override = FactoryMaterials.make_tiled_material()
	control_map.apply_to(ground.material_override)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)
	var material: ShaderMaterial = FactoryMaterials.make_object_material()
	material.set_shader_parameter("is_vehicle", true)
	control_map.apply_to(material)
	var area: AABB = AABB(Vector3(-1.0, 0.0, -1.0), Vector3(zone.size.x + 2.0, 2.0, zone.size.y + 2.0))
	_trucks = _add_batch(TRUCK, material, area)
	_loads = _add_batch(LOAD, material, area)


## À appeler à chaque image, après la simulation. `interpolation` : part du tick en cours déjà passée, de 0 à 1.
func refresh(interpolation: float) -> void:
	if _trucks == null:
		return
	var count: int = _transport.count_trucks()
	if count > _trucks.instance_count:
		_trucks.instance_count = count
		_loads.instance_count = count
	var shown: int = 0
	var loaded: int = 0
	for line: TransportLine in _transport.lines:
		for truck: Truck in line.trucks:
			if truck.state == Truck.WAITING:
				continue
			var place: Transform3D = TruckPath.get_transform(line.road, lerpf(truck.last_position, truck.position, interpolation))
			_trucks.set_instance_transform(shown, place)
			shown += 1
			var fill: float = float(truck.count_cargo()) / _transport.truck_capacity
			if fill > 0.0:
				var stretch: Vector3 = Vector3(1.0, lerpf(LOW_LOAD, 1.0, fill), 1.0)
				_loads.set_instance_transform(loaded, place.translated_local(BED).scaled_local(stretch))
				loaded += 1
	_trucks.visible_instance_count = shown
	_loads.visible_instance_count = loaded


func _add_batch(model_id: StringName, material: Material, area: AABB) -> MultiMesh:
	var batch: MultiMesh = MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = ModelLibrary.get_mesh(model_id)
	batch.custom_aabb = area
	var instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	instance.multimesh = batch
	instance.material_override = material
	add_child(instance)
	return batch


func _build_ground(zone: Zone) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for cell: Vector2i in zone.roads:
		_add_quad(tool, Rect2(Vector2(cell) - Vector2.ONE / 2.0, Vector2.ONE), ROAD_HEIGHT, FactoryMaterials.Id.RUBBER)
		_add_paint(tool, zone, cell)
	for site: Rect2i in zone.sites:
		_add_frame(tool, Rect2(Vector2(site.position) - Vector2.ONE / 2.0, Vector2(site.size)))
	return tool.commit()


# Bordures là où la route s'arrête, tirets au milieu des lignes droites.
func _add_paint(tool: SurfaceTool, zone: Zone, cell: Vector2i) -> void:
	var joined: Array[bool] = []
	for direction: Vector2i in Building.DIRECTIONS:
		joined.append(zone.roads.has(cell + direction))
		if not joined.back():
			var along: Vector2 = Vector2(absi(direction.y), absi(direction.x))
			var size: Vector2 = along + (Vector2.ONE - along) * LINE_WIDTH
			_add_quad(tool, Rect2(Vector2(cell) + Vector2(direction) * (0.5 - LINE_WIDTH) - size / 2.0, size), PAINT_HEIGHT, FactoryMaterials.Id.CONCRETE)
	for axis: int in 2:
		if joined[axis] and joined[axis + 2] and not joined[1 - axis] and not joined[3 - axis]:
			var dash: Vector2 = Vector2(DASH, LINE_WIDTH) if axis == 0 else Vector2(LINE_WIDTH, DASH)
			_add_quad(tool, Rect2(Vector2(cell) - dash / 2.0, dash), PAINT_HEIGHT, FactoryMaterials.Id.ENAMEL)


func _add_frame(tool: SurfaceTool, area: Rect2) -> void:
	var inner: Rect2 = area.grow(-SITE_LINE)
	var wide: Vector2 = Vector2(area.size.x, SITE_LINE)
	var tall: Vector2 = Vector2(SITE_LINE, inner.size.y)
	for side: Rect2 in [Rect2(area.position, wide), Rect2(Vector2(area.position.x, inner.end.y), wide),
			Rect2(Vector2(area.position.x, inner.position.y), tall), Rect2(Vector2(inner.end.x, inner.position.y), tall)]:
		_add_quad(tool, side, PAINT_HEIGHT, FactoryMaterials.Id.ENAMEL)


func _add_quad(tool: SurfaceTool, area: Rect2, height: float, id: FactoryMaterials.Id) -> void:
	tool.set_normal(Vector3.UP)
	tool.set_uv(FactoryMaterials.get_uv(id))
	var corners: Array[Vector2] = [area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)]
	for index: int in [0, 1, 2, 0, 2, 3]:
		tool.add_vertex(Vector3(corners[index].x, height, corners[index].y))
