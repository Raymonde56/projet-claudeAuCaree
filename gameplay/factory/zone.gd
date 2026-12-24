class_name Zone
extends RefCounted
## Terrain d'une zone : taille, gisements, bâtiments déjà présents.

const CENTRAL_PATH: String = "res://data/zone_central.json"
const SCHEMA: Dictionary = {
	"size": JsonFile.CELL,
	"start_credits": TYPE_FLOAT,
	"deposits": {JsonFile.ANY: JsonFile.CELL},
	"silicon_deposits": {JsonFile.ANY: JsonFile.CELL},
	"districts": {JsonFile.ANY: {
		"id": TYPE_STRING, "name": TYPE_STRING, "cell": JsonFile.CELL, "size": JsonFile.CELL,
	}},
	"buildings": {JsonFile.ANY: {"type": TYPE_STRING, "cell": JsonFile.CELL, "rotation": TYPE_FLOAT}},
}

const METAL: StringName = &"metal"
const SILICON: StringName = &"silicon"

var size: Vector2i
var start_credits: int
## Cellules de gisement de métal (la valeur est ignorée : le dictionnaire sert d'ensemble).
var deposits: Dictionary[Vector2i, bool] = {}
var silicon_deposits: Dictionary[Vector2i, bool] = {}
## Bâtiments de départ : {type, cell, rotation}.
var buildings: Array[Dictionary] = []
## Quartiers dont les habitants peuvent couper le courant.
var districts: Array[District] = []
## Routes, quais et dalles, ou null : sans eux, on construit partout.
var roads: RoadMap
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
	for cell: Array in values["silicon_deposits"]:
		zone.silicon_deposits[JsonFile.to_cell(cell)] = true
	for entry: Dictionary in values["buildings"]:
		zone.buildings.append({
			"type": StringName(entry["type"]),
			"cell": JsonFile.to_cell(entry["cell"]),
			"rotation": int(entry["rotation"]),
		})
	for entry: Dictionary in values["districts"]:
		zone._read_district(entry)
	if values.has("roads"):
		zone.roads = RoadMap.read(values["roads"], zone.size, zone.errors)
	return zone


func contains(cell: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, size).has_point(cell)


## Ressource du sol sur cette cellule, ou un nom vide.
func get_deposit(cell: Vector2i) -> StringName:
	if deposits.has(cell):
		return METAL
	return SILICON if silicon_deposits.has(cell) else &""


func _read_district(entry: Dictionary) -> void:
	var area: Rect2i = Rect2i(JsonFile.to_cell(entry["cell"]), JsonFile.to_cell(entry["size"]))
	if not area.has_area() or not Rect2i(Vector2i.ZERO, size).encloses(area):
		errors.append("quartier vide ou hors de la zone : %s" % entry["id"])
	districts.append(District.new(StringName(entry["id"]), entry["name"], area))


## Vérifie que les bâtiments de départ existent dans le catalogue.
func check_types(catalog: FactoryCatalog) -> void:
	for entry: Dictionary in buildings:
		if not catalog.types.has(entry["type"]):
			errors.append("bâtiment de départ inconnu : %s" % entry["type"])
