class_name CraftSystem
extends SimulationSystem
## Artisans d'un village : des familles qui vivent d'un métier que l'usine sait aussi faire (les verriers).
##
## Un four tenu par un robot prend le travail de plusieurs familles, un four tenu par un ouvrier en garde autant. Quand
## le travail manque, elles ne protestent pas : elles partent, une par une, et leur maison reste vide. Tant qu'elles sont
## là, leur savoir-faire accélère les fours tenus par un ouvrier.

const DEFAULT_PATH: String = "res://data/craft.json"
const SCHEMA: Dictionary = {
	"machine": TYPE_STRING,
	"districts": {JsonFile.ANY: TYPE_STRING},
	"families_per_human": TYPE_FLOAT,
	"families_per_robot": TYPE_FLOAT,
	"leave_seconds": TYPE_FLOAT,
	"return_seconds": TYPE_FLOAT,
	"skill_bonus": TYPE_FLOAT,
}
const SAVE_SCHEMA: Dictionary = {"progress": TYPE_FLOAT, "departures": TYPE_FLOAT, "returns": TYPE_FLOAT}
## Contenu d'une sauvegarde faite avant l'arrivée des artisans.
const EMPTY_SAVE: Dictionary = {"progress": 0.0, "departures": 0.0, "returns": 0.0}

## Départs et retours depuis le début de la partie.
var departures: int = 0
var returns: int = 0
## Effets de la verrière : le savoir-faire compte davantage, mais les familles attendent moins avant de partir.
var skill_share: float = 1.0
var leave_share: float = 1.0
var errors: Array[String] = []

var _factory: FactorySystem
var _village: VillageSystem
var _values: Dictionary
var _homes: Array[Building] = []
# Secondes écoulées depuis que des familles ont une raison de partir (ou de revenir).
var _progress: float = 0.0


func _init(factory: FactorySystem, village: VillageSystem, path: String = DEFAULT_PATH) -> void:
	_factory = factory
	_village = village
	_values = JsonFile.load_dictionary(path, SCHEMA, errors)
	if not errors.is_empty():
		return
	if not factory.catalog.types.has(get_machine()):
		errors.append("craft.json : machine inconnue « %s »" % _values["machine"])
	for house: Building in village.get_houses():
		if factory.zone.districts.any(func(district: District) -> bool:
				return String(district.id) in _values["districts"] and district.contains(house.cell)):
			_homes.append(house)
	_update_skill()


func step(_tick: int, tick_duration: float) -> void:
	if _homes.is_empty():
		return
	var missing: int = get_wanted_families() - count_families()
	if missing == 0:
		_progress = 0.0
		return
	_progress += tick_duration
	if missing < 0 and _progress >= _values["leave_seconds"] * leave_share:
		_move_family(true)
	elif missing > 0 and _progress >= _values["return_seconds"]:
		_move_family(false)


func is_present() -> bool:
	return not _homes.is_empty()


## Machine de leur métier.
func get_machine() -> StringName:
	return StringName(_values["machine"])


func is_home(house: Building) -> bool:
	return house in _homes


func count_homes() -> int:
	return _homes.size()


func count_families() -> int:
	return _homes.size() - count_empty()


func count_empty() -> int:
	return _homes.filter(func(house: Building) -> bool: return _village.get_house_state(house) == VillageSystem.EMPTY).size()


func count_craftsmen() -> int:
	return _count_machines(Building.HUMAN)


## Familles que le travail laissé par l'usine fait vivre. Toutes, tant qu'elle ne fait pas leur métier.
func get_wanted_families() -> int:
	var balance: float = _values["families_per_human"] * count_craftsmen() - _values["families_per_robot"] * _count_machines(Building.ROBOT)
	return clampi(_homes.size() + int(balance), 0, _homes.size())


## Vitesse que leur savoir-faire donne à un four tenu par un ouvrier.
func get_skill() -> float:
	if _homes.is_empty():
		return 1.0
	return 1.0 + _values["skill_bonus"] * skill_share * count_families() / _homes.size()


## Changement apporté par la verrière. À passer par ici : la vitesse des fours suit.
func improve_skill(share: float) -> void:
	skill_share *= share
	_update_skill()


## Un four débranché ou cassé ne fait vivre ni ne remplace personne.
func is_giving_work(building: Building) -> bool:
	return building.type.id == get_machine() and building.network_speed > 0.0 and not building.is_broken()


func _count_machines(operator: StringName) -> int:
	return _factory.buildings.values().filter(func(building: Building) -> bool:
		return building.operator == operator and is_giving_work(building)).size()


func _move_family(is_leaving: bool) -> void:
	_progress = 0.0
	for house: Building in _homes:
		if (_village.get_house_state(house) == VillageSystem.EMPTY) == is_leaving:
			continue
		_village.set_empty(house, is_leaving)
		if is_leaving:
			departures += 1
		else:
			returns += 1
		_update_skill()
		Events.family_moved.emit(house.id, is_leaving)
		return


func _update_skill() -> void:
	_factory.craft_speeds[get_machine()] = get_skill()


# --- Sauvegarde ---

## Les maisons vides sont dans celle du village.
func save_state() -> Dictionary:
	return {"progress": _progress, "departures": departures, "returns": returns}


func load_state(values: Dictionary, _load_errors: Array[String]) -> void:
	_progress = maxf(values["progress"], 0.0)
	departures = maxi(int(values["departures"]), 0)
	returns = maxi(int(values["returns"]), 0)
	_update_skill()
