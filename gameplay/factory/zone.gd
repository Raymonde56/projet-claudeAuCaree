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

## Facultatif : absent, on construit partout et il n'y a pas de route.
const TRANSPORT_SCHEMA: Dictionary = {
	"sites": {JsonFile.ANY: {"name": TYPE_STRING, "cell": JsonFile.CELL, "size": JsonFile.CELL}},
	"roads": {JsonFile.ANY: {"cell": JsonFile.CELL, "size": JsonFile.CELL}},
}
## Facultatif : gisements pauvres. Chaque cellule donne `amount` unités, puis seulement `left_share` de son débit.
const VEIN_SCHEMA: Dictionary = {
	"amount": TYPE_FLOAT, "left_share": TYPE_FLOAT, "cells": {JsonFile.ANY: JsonFile.CELL},
}
## Facultatif : plan de la région, pour passer d'un site à l'autre. Positions sur une feuille de 160 sur 90.
const REGION_SCHEMA: Dictionary = {
	"places": {JsonFile.ANY: {"site": TYPE_FLOAT, "at": JsonFile.CELL}},
	"roads": {JsonFile.ANY: {"from": TYPE_FLOAT, "to": TYPE_FLOAT, "points": {JsonFile.ANY: JsonFile.CELL}}},
	"rails": {JsonFile.ANY: {"points": {JsonFile.ANY: JsonFile.CELL}}},
}
## Facultatif : voies ferrées, en bandes de RAIL_ROWS cellules : l'évitement au bord des sites, puis la voie principale.
const RAIL_SCHEMA: Dictionary = {JsonFile.ANY: {"cell": JsonFile.CELL, "size": JsonFile.CELL}}
const RAIL_ROWS: int = 2
const NO_SIDE: int = -1
## Champ facultatif `kind` d'un site : il choisit son décor.
const FACTORY_KIND: StringName = &"factory"
const QUARRY_KIND: StringName = &"quarry"
const VILLAGE_KIND: StringName = &"village"
const KINDS: Array[StringName] = [&"", FACTORY_KIND, QUARRY_KIND, VILLAGE_KIND]

const METAL: StringName = &"metal"
const SILICON: StringName = &"silicon"
const SAND: StringName = &"sand"

var size: Vector2i
var start_credits: int
## Cellules de gisement de métal (la valeur est ignorée : le dictionnaire sert d'ensemble).
var deposits: Dictionary[Vector2i, bool] = {}
var silicon_deposits: Dictionary[Vector2i, bool] = {}
## Facultatif dans le fichier : seul le village des verriers en a.
var sand_deposits: Dictionary[Vector2i, bool] = {}
## Bâtiments de départ : {type, cell, rotation}.
var buildings: Array[Dictionary] = []
## Quartiers dont les habitants peuvent couper le courant.
var districts: Array[District] = []
## Terrains où se posent machines et tapis. Vide : partout.
var sites: Array[Rect2i] = []
## Leurs noms, dans le même ordre.
var site_names: Array[String] = []
## Leur décor : FACTORY_KIND, QUARRY_KIND, VILLAGE_KIND ou un nom vide.
var site_kinds: Array[StringName] = []
## Cellules de route (ensemble).
var roads: Dictionary[Vector2i, bool] = {}
## Cellules de voie ferrée (ensemble).
var rails: Dictionary[Vector2i, bool] = {}
## Cellules de gisement qui s'épuisent (ensemble).
var veins: Dictionary[Vector2i, bool] = {}
## Plan de la région (REGION_SCHEMA), ou vide : tous les sites se voient alors d'une seule traite.
var region: Dictionary = {}
var vein_amount: int = 0
var vein_left_share: float = 1.0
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
	JsonFile.check(values.get("sand_deposits", []), {JsonFile.ANY: JsonFile.CELL}, "%s > sand_deposits" % path.get_file(), zone.errors)
	if not zone.errors.is_empty():
		return zone
	for cell: Array in values.get("sand_deposits", []):
		zone.sand_deposits[JsonFile.to_cell(cell)] = true
	for entry: Dictionary in values["buildings"]:
		zone.buildings.append({
			"type": StringName(entry["type"]),
			"cell": JsonFile.to_cell(entry["cell"]),
			"rotation": int(entry["rotation"]),
		})
	for entry: Dictionary in values["districts"]:
		zone._read_district(entry)
	if values.has("roads"):
		zone._read_transport(values, path.get_file())
	if values.has("rails"):
		zone._read_rails(values["rails"], path.get_file())
	if values.has("region"):
		JsonFile.check(values["region"], REGION_SCHEMA, path.get_file(), zone.errors)
		zone.region = values["region"]
	if values.has("veins"):
		zone._read_veins(values["veins"], path.get_file())
	return zone


func contains(cell: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, size).has_point(cell)


## Ressource du sol sur cette cellule, ou un nom vide.
func get_deposit(cell: Vector2i) -> StringName:
	if deposits.has(cell):
		return METAL
	if silicon_deposits.has(cell):
		return SILICON
	return SAND if sand_deposits.has(cell) else &""


## Cellules où cette ressource se trouve (ensemble).
func get_cells(resource: StringName) -> Dictionary[Vector2i, bool]:
	return {METAL: deposits, SILICON: silicon_deposits, SAND: sand_deposits}[resource]


## Nom du terrain le plus proche de cette cellule, ou un nom vide sur une carte sans terrains.
func get_nearest_site_name(cell: Vector2i) -> String:
	var found: String = ""
	var nearest: float = INF
	for index: int in sites.size():
		var distance: float = cell.distance_to(cell.clamp(sites[index].position, sites[index].end - Vector2i.ONE))
		if distance < nearest:
			nearest = distance
			found = site_names[index]
	return found


## Où la caméra commence, en cellules : au milieu de l'usine, ou de la carte si elle n'a pas de sites.
func get_view_center() -> Vector2:
	var index: int = site_kinds.find(FACTORY_KIND)
	var area: Rect2i = Rect2i(Vector2i.ZERO, size) if index < 0 else sites[index]
	return Vector2(area.position) + Vector2(area.size - Vector2i.ONE) / 2.0


## Faux entre deux sites : on n'y pose que le réseau.
func is_on_site(cell: Vector2i) -> bool:
	return sites.is_empty() or sites.any(func(site: Rect2i) -> bool: return site.has_point(cell))


## Côté (direction de Building) où une route touche cette cellule, `preferred` d'abord, ou NO_SIDE.
func find_road_side(cell: Vector2i, preferred: int) -> int:
	for offset: int in Building.DIRECTIONS.size():
		var side: int = (preferred + offset) % Building.DIRECTIONS.size()
		if roads.has(cell + Building.DIRECTIONS[side]):
			return side
	return NO_SIDE


## Côté où une voie ferrée longe cette cellule, sur toute sa largeur, ou NO_SIDE.
func find_rail_side(cell: Vector2i) -> int:
	for side: int in Building.DIRECTIONS.size():
		if range(1, RAIL_ROWS + 1).all(func(step: int) -> bool: return rails.has(cell + Building.DIRECTIONS[side] * step)):
			return side
	return NO_SIDE


func _read_rails(values: Variant, label: String) -> void:
	var count: int = errors.size()
	JsonFile.check(values, RAIL_SCHEMA, label + " > rails", errors)
	if errors.size() > count:
		return
	for entry: Dictionary in values:
		var area: Rect2i = Rect2i(JsonFile.to_cell(entry["cell"]), JsonFile.to_cell(entry["size"]))
		for x: int in range(area.position.x, area.end.x):
			for y: int in range(area.position.y, area.end.y):
				var cell: Vector2i = Vector2i(x, y)
				rails[cell] = true
				if not contains(cell) or roads.has(cell) or is_on_site(cell):
					errors.append("voie ferrée impossible en %s" % cell)


func _read_transport(values: Dictionary, label: String) -> void:
	var count: int = errors.size()
	JsonFile.check(values, TRANSPORT_SCHEMA, label, errors)
	if errors.size() > count:
		return
	for entry: Dictionary in values["sites"]:
		site_names.append(entry["name"])
		site_kinds.append(StringName(str(entry.get("kind", ""))))
		if not KINDS.has(site_kinds.back()):
			errors.append("décor de site inconnu : %s" % site_kinds.back())
		sites.append(Rect2i(JsonFile.to_cell(entry["cell"]), JsonFile.to_cell(entry["size"])))
	for entry: Dictionary in values["roads"]:
		var area: Rect2i = Rect2i(JsonFile.to_cell(entry["cell"]), JsonFile.to_cell(entry["size"]))
		for x: int in range(area.position.x, area.end.x):
			for y: int in range(area.position.y, area.end.y):
				roads[Vector2i(x, y)] = true
	for cell: Vector2i in roads:
		if not contains(cell) or get_deposit(cell) != &"":
			errors.append("route impossible en %s" % cell)


func _read_veins(values: Variant, label: String) -> void:
	var count: int = errors.size()
	if not values is Dictionary:
		errors.append("%s > veins : un objet est attendu" % label)
		return
	JsonFile.check(values, VEIN_SCHEMA, label, errors)
	if errors.size() > count:
		return
	vein_amount = int(values["amount"])
	vein_left_share = values["left_share"]
	if vein_amount < 1 or vein_left_share <= 0.0 or vein_left_share > 1.0:
		errors.append("%s > veins : quantité ou part restante impossible" % label)
	for entry: Array in values["cells"]:
		var cell: Vector2i = JsonFile.to_cell(entry)
		if get_deposit(cell) == &"":
			errors.append("veine sans gisement en %s" % cell)
		veins[cell] = true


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
