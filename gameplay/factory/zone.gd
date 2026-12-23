class_name Zone
extends RefCounted
## Terrain d'une zone : taille, gisements, bâtiments déjà présents.

const CENTRAL_PATH: String = "res://data/zone_central.json"

var size: Vector2i
var start_credits: int
## Cellules de gisement (la valeur est ignorée : le dictionnaire sert d'ensemble).
var deposits: Dictionary[Vector2i, bool] = {}
## Bâtiments de départ : {type, cell, rotation}.
var buildings: Array[Dictionary] = []
var errors: PackedStringArray = []


static func load_from_file(path: String = CENTRAL_PATH) -> Zone:
	var zone: Zone = Zone.new()
	var values: Dictionary = JsonFile.load_dictionary(path, zone.errors)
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
