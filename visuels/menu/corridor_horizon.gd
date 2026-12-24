class_name CorridorHorizon
extends Node3D
## Le lieu du chapitre, au bout du couloir, avec les vrais bâtiments du jeu. Comme tout ce qui est loin, il ne se rapproche
## jamais : ce nœud suit la caméra. Tout tient dans l'allée (|x| < 3,3) et sous les ponts et banderoles.

enum Place { NONE, VILLAGE, UNION, DAM, CITY, CORE }

const DISTANCE: float = 23.0
## Les pieds des bâtiments se perdent dans la brume, un peu au-dessus de l'allée.
const LIFT: float = 0.7
## Mêmes gradins que TIERS dans assets/modeles/source/couloir.py : (profondeur, hauteur du sol).
const TIERS: Array[Vector2] = [Vector2(0.0, 0.06), Vector2(-1.9, 0.91), Vector2(-3.7, 1.81), Vector2(-5.4, 2.81)]
## Bâtiments : [type, x, gradin, taille].
const VILLAGE: Array[Array] = [
	[&"house", -2.45, 0, 1.45], [&"house", -0.85, 0, 1.45], [&"market", 0.85, 0, 1.5], [&"house", 2.45, 0, 1.45],
	[&"house", -2.2, 1, 1.4], [&"house", -0.1, 1, 1.4], [&"house", 1.7, 1, 1.4],
	[&"house", -1.1, 2, 1.35], [&"house", 0.9, 2, 1.35], [&"house", 2.4, 2, 1.3],
]
const UNION: Array[Array] = [
	[&"house", -2.45, 0, 1.4], [&"house", 2.45, 0, 1.4], [&"hall", 0.0, 0, 2.6],
	[&"house", -2.3, 1, 1.4], [&"house", 2.3, 1, 1.4], [&"house", -2.1, 2, 1.35], [&"house", 2.1, 2, 1.35], [&"house", -0.2, 2, 1.35],
]
const CITY: Array[Array] = [
	[&"house", -2.6, 0, 1.2], [&"house", -1.3, 0, 1.25], [&"market", 0.0, 0, 1.2], [&"house", 1.3, 0, 1.2], [&"house", 2.6, 0, 1.25],
	[&"house", -2.4, 1, 1.25], [&"office", -0.9, 1, 1.35], [&"house", 0.6, 1, 1.25], [&"hall", 2.1, 1, 1.35],
	[&"house", -2.3, 2, 1.25], [&"house", -0.8, 2, 1.2], [&"house", 0.7, 2, 1.25], [&"office", 2.1, 2, 1.3],
	[&"house", -0.9, 3, 1.1], [&"barracks", 0.6, 3, 1.5],
]
const DAM_PLACE: Vector3 = Vector3(0.0, 0.06, -4.2)
const DAM_SCALE: float = 6.1
## Mêmes mesures que MAST_X, MAST_Z et MAST_SCALE dans couloir.py.
const MAST_PLACE: Vector3 = Vector3(2.55, 0.0, 0.35)
const MAST_SCALE: float = 2.15
const CORE_SCALE: float = 3.9
const CORE_LIGHT_PLACE: Vector3 = Vector3(0.0, 3.1, 3.5)
const CORE_LIGHT_ENERGY: float = 3.0

## Projecteurs de la milice : place de la lampe, sur le dernier gradin.
const BEAM_PLACES: Array[Vector3] = [Vector3(-2.25, 2.81, -5.2), Vector3(2.3, 2.81, -5.2)]
const BEAM_MODEL_SCALE: float = 1.25
const BEAM_HEIGHT: float = 1.35
const BEAM_ENERGY: float = 14.0
const BEAM_RANGE: float = 34.0
const BEAM_ANGLE: float = 5.0
const BEAM_HAZE: float = 6.0
const BEAM_TILT: float = 0.03
const BEAM_SWING: float = 0.13
const BEAM_SECONDS: float = 13.0

const HOUSE_CONTROL: float = 0.3
## Fenêtres d'ambre : les vieilles lampes des habitants.
const AMBER: float = 1.5
const WHITE: float = 1.2
## Une façade sur sa pente ne reçoit presque rien du hall : une lampe devant la détache de la brume.
const FILL_PLACE: Vector3 = Vector3(0.0, 4.4, 5.0)
const FILL_ENERGY: float = 5.0
const FILL_RANGE: float = 13.0
const GLOW_SIZE: Vector2 = Vector2(22.0, 15.0)
const GLOW_PLACE: Vector3 = Vector3(0.0, 2.8, -8.0)
## Voile sur les bâtiments : il les éloigne. Le noyau, dans le couloir, reste plus net.
const VEIL: float = 0.45
const CORE_VEIL: float = 0.12
## Nappe devant le bord de la butte. Elle ne descend pas jusqu'au sol : elle y dessinerait un trait.
const MIST_SIZE: Vector2 = Vector2(11.0, 1.36)
const MIST_PLACE: Vector3 = Vector3(0.0, 0.0, 2.4)
const GLOW_SHADER: Shader = preload("res://visuels/menu/lueur.gdshader")
const FLAG: StringName = &"Flag"

var _look: CorridorLook
var _pieces: CorridorPieces
var _machines: Array[CorridorMachine] = []
var _beams: Array[SpotLight3D] = []


func _init(look: CorridorLook, pieces: CorridorPieces) -> void:
	_look = look
	_pieces = pieces
	match look.horizon:
		Place.VILLAGE:
			_add_hill(&"HillVillage", VILLAGE)
		Place.UNION:
			_add_hill(&"HillVillage", UNION)
		Place.DAM:
			_add_dam()
		Place.CITY:
			_add_hill(&"HillCity", CITY)
			for place: Vector3 in BEAM_PLACES:
				_add_searchlight(place)
		Place.CORE:
			_add_core()
	for mesh: Node in find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).set_instance_shader_parameter(&"far_veil", CORE_VEIL if look.horizon == Place.CORE else VEIL)
	if look.horizon != Place.NONE:
		_add_veil(MIST_PLACE, MIST_SIZE, CorridorPieces.get_mist_color(look), 1.0, 1.0)
	if look.glow > 0.0:
		_add_veil(GLOW_PLACE, GLOW_SIZE, CorridorPieces.get_mist_color(look), 1.0, 1.0)
		_add_light(FILL_PLACE, CorridorPieces.MIST, FILL_ENERGY, FILL_RANGE)


func show_time(time: float) -> void:
	for machine: CorridorMachine in _machines:
		machine.show_time(time)
	for i: int in _beams.size():
		_beams[i].rotation.y = PI + BEAM_SWING * sin(TAU * (time / BEAM_SECONDS + i * 0.37))


func _add_hill(hill: StringName, buildings: Array[Array]) -> void:
	_pieces.add(self, hill, 0.0, 0.0, true)
	for i: int in buildings.size():
		var row: Array = buildings[i]
		var tier: Vector2 = TIERS[row[2]]
		# Les maisons éclairées par l'usine sont mêlées aux autres.
		_add_building(row[0], Vector3(row[1], tier.y, tier.x), row[3], CorridorBay.get_rank(i) < _look.served)


func _add_dam() -> void:
	_pieces.add(self, &"HillLow", 0.0, 0.0, true)
	_pieces.add(self, &"Wires", 0.6, 0.0, true)
	_add_building(&"dam", DAM_PLACE, DAM_SCALE, true)
	for x: int in [-1, 1]:
		var mast: CorridorMachine = _add_building(&"mast", MAST_PLACE * Vector3(x, 1.0, 1.0), MAST_SCALE, true)
		# La ligne va d'un mât à l'autre : les traverses restent dans l'axe du couloir.
		mast.rotation.y = 0.0


func _add_core() -> void:
	var core: CorridorMachine = _add_building(&"core", Vector3.ZERO, CORE_SCALE, true)
	core.set_light(&"control", 1.0)
	_add_light(CORE_LIGHT_PLACE, FactoryMaterials.AI_SIGNAL, CORE_LIGHT_ENERGY, 9.0)


func _add_building(type: StringName, place: Vector3, size: float, is_served: bool) -> CorridorMachine:
	var building: CorridorMachine = _pieces.add_machine(self, type, HOUSE_CONTROL if is_served else 0.0, is_served)
	building.position = place
	# L'avant des modèles est vers +X : il regarde la caméra.
	building.rotation.y = -PI / 2.0
	building.scale = Vector3.ONE * size
	# L'usure suit le bâtiment, puisqu'il suit la caméra.
	building.set_light(&"is_moving", 1.0)
	building.set_light(&"power" if is_served else &"old_lamp", WHITE if is_served else AMBER)
	var flag: MeshInstance3D = building.find_child(FLAG, true, false) as MeshInstance3D
	if flag != null:
		var cloth: StandardMaterial3D = StandardMaterial3D.new()
		cloth.albedo_color = FactoryMaterials.SODIUM_LAMP if _look.horizon == Place.UNION else FactoryMaterials.RUST
		cloth.roughness = 0.95
		flag.material_override = cloth
	_machines.append(building)
	return building


func _add_searchlight(place: Vector3) -> void:
	var model: CorridorMachine = _add_building(&"floodlight", place, BEAM_MODEL_SCALE, false)
	model.set_light(&"old_lamp", 4.0)
	var beam: SpotLight3D = SpotLight3D.new()
	beam.position = place + Vector3(0.0, BEAM_HEIGHT * BEAM_MODEL_SCALE, 0.3)
	beam.rotation.x = BEAM_TILT
	beam.light_color = FactoryMaterials.SODIUM_LAMP
	beam.light_energy = BEAM_ENERGY
	beam.light_volumetric_fog_energy = BEAM_HAZE
	beam.spot_range = BEAM_RANGE
	beam.spot_angle = BEAM_ANGLE
	beam.spot_attenuation = 0.5
	add_child(beam)
	_beams.append(beam)


func _add_light(place: Vector3, color: Color, energy: float, reach: float) -> void:
	var light: OmniLight3D = OmniLight3D.new()
	light.position = place
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.light_specular = 0.0
	light.light_volumetric_fog_energy = 0.0
	add_child(light)


func _add_veil(place: Vector3, size: Vector2, color: Color, energy: float, strength: float) -> void:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = GLOW_SHADER
	material.set_shader_parameter("color", color)
	material.set_shader_parameter("energy", energy)
	material.set_shader_parameter("strength", strength)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = size
	var veil: MeshInstance3D = MeshInstance3D.new()
	veil.mesh = quad
	veil.material_override = material
	veil.position = place
	veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(veil)
