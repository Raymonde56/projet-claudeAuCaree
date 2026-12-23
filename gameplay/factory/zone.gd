class_name Zone
extends RefCounted
## Terrain d'une zone : taille, gisements, bâtiments déjà présents.

const CENTRAL_PATH: String = "res://data/zone_central.json"
const SCHEMA: Dictionary = {
	"size": JsonFile.CELL,
	"start_credits": TYPE_FLOAT,
	"deposits": {JsonFile.ANY: JsonFile.CELL},
	"buildings": {JsonFile.ANY: {"type": TYPE_STRING, "cell": JsonFile.CELL, "rotation": TYPE_FLOAT}},
}

var size: Vector2i
var start_credits: int
## Cellules de gisement (la valeur est ignorée : le dictionnaire sert d'ensemble).
var deposits: Dictionary[Vector2i, bool] = {}
## Bâtiments de départ : {type, cell, rotation}.
var buildings: Array[Dictionary] = []
var errors: Array[String] = []


static func load_from_file(path: String = CENTRAL_PATH) -> Zone:
	var zone: Zone = Zone.new()
	var values: Dictionary = JsonFile.load_dictionary(path, SCHEMA, zone.errors)
	if not zone.errors.is_empty():
		return zone
	zone.size = JsonFile.to_cell(values["size"])
	zone.start_credits = int(values["start_credits"])
	for cell: Array in values["deposits"]:
		zone.deposits[JsonFile.to_cell(cell)] = true
	for entry: Dictionary in values["buildings"]:
		zone.buildings.append({
			"type": StringName(entry["type"]),
			"cell": JsonFile.to_cell(entry["cell"]),
			"rotation": int(entry["rotation"]),
		})
	return zone


func contains(cell: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, size).has_point(cell)


## Vérifie que les bâtiments de départ existent dans le catalogue.
func check_types(catalog: FactoryCatalog) -> void:
	for entry: Dictionary in buildings:
		if not catalog.types.has(entry["type"]):
			errors.append("bâtiment de départ inconnu : %s" % entry["type"])
