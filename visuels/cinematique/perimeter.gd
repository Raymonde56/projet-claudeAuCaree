class_name Perimeter
extends Node3D
## Enceinte de l'ancienne carte et son portail, le temps de la cinématique. Le portail passe à l'IA, s'ouvre, puis toute
## l'enceinte s'enfonce dans le sol, de proche en proche : la carte est réunie.
## Elle court dans la rangée de cellules juste après l'ancienne carte, où le joueur n'a encore rien pu poser.

const PANEL: StringName = &"fence_panel"
const LEAF: StringName = &"gate_leaf"
const PILLAR: StringName = &"gate_pillar"
const RAIL: StringName = &"gate_rail"
## Mêmes mesures que assets/modeles/source/enceinte.py.
const LEAF_WIDTH: float = 1.84
const PILLAR_PLACE: float = 1.87
## Recul de la grille : un ouvrier posté au bord de la carte dépasse presque d'une demi-cellule.
const GAP: float = 0.25
## Le vantail coulisse derrière la clôture, côté usine.
const LEAF_BACK: float = 0.19
const SLIDE: float = 1.82
const GATE_HALF: int = 2
## Longueur des panneaux de coin.
const CORNER: float = 0.5 + GAP
const DEPTH: float = 1.7
const SINK_SECONDS: float = 0.9
## Temps entre le premier panneau enfoncé et le dernier.
const SINK_SPREAD: float = 1.5
const LAMP_HEIGHT: float = 1.47
const LAMP_RANGE: float = 4.0
const LAMP_ENERGY: float = 1.3

var _panels: MultiMesh
var _places: Array[Transform3D] = []
var _delays: PackedFloat32Array = []
var _gate: Node3D = Node3D.new()
var _leaves: Array[Node3D] = []
var _held_meshes: Array[MeshInstance3D] = []
var _lights: Array[OmniLight3D] = []
var _held_map: ImageTexture
var _held_image: Image = Image.create_empty(1, 1, false, Image.FORMAT_RF)


## `outward` : côté du portail, vers le nouveau quartier.
func setup(size: Vector2i, gate: Vector2, outward: Vector2i, fence_material: Material) -> void:
	var line: Vector2 = gate + Vector2(outward) * GAP
	_build_gate(line, outward)
	_place_panels(size, line, outward)
	_panels = MultiMesh.new()
	_panels.transform_format = MultiMesh.TRANSFORM_3D
	_panels.mesh = ModelLibrary.get_mesh(PANEL)
	_panels.instance_count = _places.size()
	var fence: MultiMeshInstance3D = MultiMeshInstance3D.new()
	fence.multimesh = _panels
	fence.material_override = fence_material
	add_child(fence)
	set_sunk(0.0)
	set_held(0.0)
	set_open(0.0)


## Emprise de l'IA sur le portail : 0 = rouillé, lampes au sodium ; 1 = propre, lampes blanches.
func set_held(held: float) -> void:
	_held_image.set_pixel(0, 0, Color(held, 0.0, 0.0))
	_held_map.update(_held_image)
	for light: OmniLight3D in _lights:
		light.light_color = FactoryMaterials.SODIUM_LAMP.lerp(FactoryMaterials.AI_SIGNAL, held)
		# La vieille lampe meurt avant que l'IA ne la rallume.
		light.light_energy = LAMP_ENERGY * (0.15 + 0.85 * absf(1.0 - 2.0 * held))


## Ouverture du portail, de 0 à 1.
func set_open(open: float) -> void:
	for i: int in _leaves.size():
		var way: float = -1.0 if i == 0 else 1.0
		_leaves[i].position.x = way * (LEAF_WIDTH / 2.0 + SLIDE * open)


## `time` : secondes depuis le début de la descente.
func set_sunk(time: float) -> void:
	for i: int in _places.size():
		var place: Transform3D = _places[i]
		place.origin.y = -DEPTH * _ease_in_out((time - _delays[i]) / SINK_SECONDS)
		_panels.set_instance_transform(i, place)
	var gate_sunk: float = _ease_in_out((time - SINK_SPREAD) / SINK_SECONDS)
	_gate.position.y = -DEPTH * gate_sunk
	for light: OmniLight3D in _lights:
		light.visible = gate_sunk < 0.5


static func get_sink_duration() -> float:
	return SINK_SPREAD + SINK_SECONDS


## Emprise au sol des panneaux et du portail, pour les tests.
func get_places() -> Array[Transform3D]:
	return _places


func _build_gate(place: Vector2, outward: Vector2i) -> void:
	add_child(_gate)
	_gate.position = Vector3(place.x, 0.0, place.y)
	_gate.rotation.y = atan2(outward.x, outward.y)
	_held_map = ImageTexture.create_from_image(_held_image)
	var material: ShaderMaterial = FactoryMaterials.make_object_material()
	material.set_shader_parameter("control_map", _held_map)
	for way: float in [-1.0, 1.0]:
		var leaf: Node3D = _add_model(LEAF, material)
		leaf.position.z = -LEAF_BACK
		_leaves.append(leaf)
		var pillar: Node3D = _add_model(PILLAR, material)
		pillar.position.x = way * PILLAR_PLACE
		var light: OmniLight3D = OmniLight3D.new()
		light.position = Vector3(way * PILLAR_PLACE, LAMP_HEIGHT, 0.2)
		light.omni_range = LAMP_RANGE
		_gate.add_child(light)
		_lights.append(light)
	_add_model(RAIL, material).position.z = -LEAF_BACK
	for mesh: MeshInstance3D in _held_meshes:
		mesh.set_instance_shader_parameter(&"power", 1.0)
		mesh.set_instance_shader_parameter(&"old_lamp", 1.0)


func _add_model(id: StringName, material: Material) -> Node3D:
	var model: Node3D = ModelLibrary.instantiate(id)
	for mesh: Node in model.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_override = material
		_held_meshes.append(mesh)
	_gate.add_child(model)
	return model


func _place_panels(size: Vector2i, gate: Vector2, outward: Vector2i) -> void:
	var along: Vector2 = Vector2(outward.y, outward.x).abs()
	var farthest: float = Vector2(size).length()
	var low: float = -1.0 - GAP
	var high: Vector2 = Vector2(size) + Vector2.ONE * GAP
	for x: int in range(0, size.x):
		_add_panel(Vector2(x, low), 0.0, gate, along, farthest)
		_add_panel(Vector2(x, high.y), 0.0, gate, along, farthest)
	for y: int in range(0, size.y):
		_add_panel(Vector2(low, y), PI / 2.0, gate, along, farthest)
		_add_panel(Vector2(high.x, y), PI / 2.0, gate, along, farthest)
	# Les coins : un panneau raccourci de chaque côté.
	for corner: Vector2 in [Vector2(low, low), Vector2(high.x, low), Vector2(low, high.y), high]:
		var inward: Vector2 = (Vector2(size) / 2.0 - corner).sign()
		_add_corner(corner + Vector2(inward.x * CORNER / 2.0, 0.0), 0.0, gate, farthest)
		_add_corner(corner + Vector2(0.0, inward.y * CORNER / 2.0), PI / 2.0, gate, farthest)


func _add_panel(place: Vector2, angle: float, gate: Vector2, along: Vector2, farthest: float) -> void:
	var offset: Vector2 = place - gate
	# Ouverture laissée au portail.
	if absf(offset.dot(along)) < GATE_HALF and absf(offset.dot(Vector2.ONE - along)) < 0.5:
		return
	_add_place(Transform3D(Basis(Vector3.UP, angle), Vector3(place.x, 0.0, place.y)), gate, farthest)


func _add_corner(place: Vector2, angle: float, gate: Vector2, farthest: float) -> void:
	var short: Basis = Basis(Vector3.UP, angle) * Basis.from_scale(Vector3(CORNER, 1.0, 1.0))
	_add_place(Transform3D(short, Vector3(place.x, 0.0, place.y)), gate, farthest)


func _add_place(place: Transform3D, gate: Vector2, farthest: float) -> void:
	_places.append(place)
	_delays.append(minf(gate.distance_to(Vector2(place.origin.x, place.origin.z)) / farthest * 1.6, 1.0) * SINK_SPREAD)


static func _ease_in_out(t: float) -> float:
	return smoothstep(0.0, 1.0, t)
