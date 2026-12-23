class_name FactoryCatalog
extends RefCounted
## Réglages de l'usine : bâtiments, recettes, prix, vitesses. Source : data/factory.json.

const DEFAULT_PATH: String = "res://data/factory.json"

var types: Dictionary[StringName, BuildingType] = {}
var prices: Dictionary[StringName, int] = {}
var operator_speeds: Dictionary[StringName, float] = {}
var operator_costs: Dictionary[StringName, int] = {}
var conveyor_units_per_tick: int
var item_spacing: int
var errors: PackedStringArray = []


static func load_from_file(path: String = DEFAULT_PATH) -> FactoryCatalog:
	var catalog: FactoryCatalog = FactoryCatalog.new()
	var values: Dictionary = JsonFile.load_dictionary(path, catalog.errors)
	if catalog.errors.is_empty():
		catalog._read(values)
	return catalog


func _read(values: Dictionary) -> void:
	conveyor_units_per_tick = int(values["conveyor"]["units_per_tick"])
	item_spacing = int(values["conveyor"]["item_spacing"])
	# Sans cela, l'item suivant n'arrive pas pile au bout du convoyeur et le débit baisse.
	if item_spacing % conveyor_units_per_tick != 0:
		errors.append("conveyor.item_spacing doit être un multiple de units_per_tick")
	for operator: String in values["operators"]:
		operator_speeds[StringName(operator)] = values["operators"][operator]["speed"]
		operator_costs[StringName(operator)] = int(values["operators"][operator]["cost"])
	for resource: String in values["prices"]:
		prices[StringName(resource)] = int(values["prices"][resource])
	for type_id: String in values["buildings"]:
		types[StringName(type_id)] = BuildingType.from_dictionary(type_id, values["buildings"][type_id])
