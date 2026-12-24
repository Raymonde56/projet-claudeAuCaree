class_name VillageView
extends Node3D
## Ce que les bâtiments des habitants disent d'eux-mêmes, en plus de leur modèle. Lit la simulation, sans la modifier.
##
##   maison    fenêtres ambre sur ses vieilles lampes, blanches quand l'usine l'éclaire, noires pendant une panne ou une fois vide
##   syndicat  drapeau ambre au calme, rouille pendant un préavis, en berne pendant une grève, blanc une fois l'accord signé
##   centrale  lampes allumées et turbine en marche quand elle est reliée au noyau
##   pylône    lampe allumée seulement quand il est prêt à tirer

const FLAG: StringName = &"Flag"
const FLAG_HIGH: float = 1.27
## En grève, le drapeau est en berne.
const FLAG_LOW: float = 0.98
const FLAG_EASE: float = 1.6
## Battement du drapeau : angle en radians, puis battements par seconde.
const FLAG_SWING: float = 0.16
const FLAG_BEAT: float = 0.35
const FLAG_ROUGHNESS: float = 0.95

## fonction(numéro de maison) -> bool : sa famille est encore sur la route du retour.
var is_awaited: Callable = Callable()

var _factory: FactorySystem
var _machines: MachinesView
var _village: VillageSystem
var _union: UnionSystem
var _militia: MilitiaSystem
var _inspection: InspectionSystem
var _flag_material: StandardMaterial3D = StandardMaterial3D.new()
var _flag_height: float
var _time: float = 0.0
## Bâtiments dont cette vue s'occupe.
var _shown: Array[Building] = []


func setup(factory: FactorySystem, machines: MachinesView, village: VillageSystem, union: UnionSystem, militia: MilitiaSystem,
		inspection: InspectionSystem) -> void:
	_factory = factory
	_machines = machines
	_village = village
	_union = union
	_militia = militia
	_inspection = inspection
	_flag_material.roughness = FLAG_ROUGHNESS
	_flag_height = _get_flag_target()
	Events.building_placed.connect(func(_id: int, _type: StringName, _cell: Vector2i, _steps: int) -> void: _list_buildings())
	Events.building_removed.connect(func(_id: int, _cause: StringName) -> void: _list_buildings())
	_list_buildings()


## À appeler à chaque image. `delta` : secondes réelles.
func refresh(delta: float) -> void:
	_time += delta
	_flag_height = lerpf(_get_flag_target(), _flag_height, exp(-FLAG_EASE * delta))
	_flag_material.albedo_color = get_flag_color()
	for building: Building in _shown:
		match building.type.id:
			VillageSystem.HOUSE:
				_machines.get_model(building.id).is_dark = _is_house_dark(building)
			MilitiaSystem.PYLON:
				_machines.get_model(building.id).is_dark = not _militia.is_armed(building)
			InspectionSystem.DAM:
				_machines.get_model(building.id).is_dark = not _inspection.is_active()
			UnionSystem.HALL:
				_show_flag(_machines.get_model(building.id).get_part(FLAG))


func _is_house_dark(house: Building) -> bool:
	if _village.get_house_state(house) in [VillageSystem.OUTAGE, VillageSystem.EMPTY]:
		return true
	return is_awaited.is_valid() and is_awaited.call(house.id)


func get_flag_color() -> Color:
	if _union.is_signed:
		return FactoryMaterials.AI_SIGNAL
	return FactoryMaterials.SODIUM_LAMP if _union.phase == UnionSystem.CALM else FactoryMaterials.RUST


func _list_buildings() -> void:
	_shown.assign(_factory.buildings.values().filter(func(building: Building) -> bool:
		return building.type.id in [VillageSystem.HOUSE, MilitiaSystem.PYLON, InspectionSystem.DAM, UnionSystem.HALL]))


func _show_flag(flag: MeshInstance3D) -> void:
	flag.material_override = _flag_material
	flag.position.y = _flag_height
	flag.rotation.y = FLAG_SWING * sin(_time * FLAG_BEAT * TAU)


func _get_flag_target() -> float:
	return FLAG_LOW if _union.phase == UnionSystem.STRIKE else FLAG_HIGH
