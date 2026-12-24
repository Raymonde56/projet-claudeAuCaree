class_name FreeMap
extends RefCounted
## Carte du mode libre : une zone de l'histoire, sans les bâtiments d'où viennent les menaces.

const DEFAULT_PATH: String = "res://data/free_mode.json"
## Carte d'essai des camions (Issue 105), à part du mode libre : ni défis ni sauvegarde.
const TRIAL_PATH: String = "res://data/essai_camions.json"
const SCHEMA: Dictionary = {
	"maps": {JsonFile.ANY: {
		"id": TYPE_STRING, "title": TYPE_STRING, "hint": TYPE_STRING, "zone": TYPE_STRING, "start_credits": TYPE_FLOAT,
	}},
	"removed_buildings": {JsonFile.ANY: TYPE_STRING},
	"locked_buildings": {JsonFile.ANY: TYPE_STRING},
	"removed_upgrades": {JsonFile.ANY: TYPE_STRING},
}

var id: StringName
## Rang dans la liste des cartes, à partir de 1 : les grandes cartes proposent aussi les défis des petites.
var rank: int
var title: String
var hint: String
var zone_path: String
var start_credits: int
## Bâtiments de la zone qui ne sont pas posés.
var removed: Array[StringName] = []
## Bâtiments que le joueur ne peut pas construire : ils ne servent que contre les menaces.
var locked: Array[StringName] = []
## Améliorations qui ne servent que contre les menaces.
var removed_upgrades: Array[StringName] = []
var is_trial: bool = false


static func load_all(errors: Array[String], path: String = DEFAULT_PATH) -> Array[FreeMap]:
	var maps: Array[FreeMap] = []
	var values: Dictionary = JsonFile.load_dictionary(path, SCHEMA, errors)
	for entry: Dictionary in values.get("maps", []):
		var map: FreeMap = FreeMap.new()
		map.id = StringName(entry["id"])
		map.title = entry["title"]
		map.hint = entry["hint"]
		map.zone_path = entry["zone"]
		map.start_credits = int(entry["start_credits"])
		map.removed = _read_names(values["removed_buildings"])
		map.locked = _read_names(values["locked_buildings"])
		map.removed_upgrades = _read_names(values["removed_upgrades"])
		maps.append(map)
		map.rank = maps.size()
	return maps


## Carte qui porte ce nom, ou null en ajoutant la raison à `errors`.
static func find(id: StringName, errors: Array[String]) -> FreeMap:
	for map: FreeMap in load_all(errors):
		if map.id == id:
			return map
	errors.append("carte inconnue : %s" % id)
	return null


## Carte d'essai des camions, ou null en ajoutant la raison à `errors`.
static func load_trial(errors: Array[String]) -> FreeMap:
	var maps: Array[FreeMap] = load_all(errors, TRIAL_PATH)
	if maps.is_empty():
		return null
	maps[0].is_trial = true
	return maps[0]


## Adapte la zone lue dans son fichier.
func apply(zone: Zone) -> void:
	zone.start_credits = start_credits
	zone.buildings = zone.buildings.filter(func(entry: Dictionary) -> bool: return not entry["type"] in removed)


func lock_buildings(factory: FactorySystem) -> void:
	for type_id: StringName in locked:
		factory.locked[type_id] = true


func remove_upgrades(system: UpgradeSystem) -> void:
	system.upgrades = system.upgrades.filter(func(upgrade: Upgrade) -> bool: return not upgrade.id in removed_upgrades)


static func _read_names(source: Array) -> Array[StringName]:
	var names: Array[StringName] = []
	for text: String in source:
		names.append(StringName(text))
	return names
