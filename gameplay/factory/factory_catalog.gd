class_name FactoryCatalog
extends RefCounted
## Réglages de l'usine : bâtiments, recettes, prix, vitesses. Source : data/factory.json.

const DEFAULT_PATH: String = "res://data/factory.json"

const SCHEMA: Dictionary = {
	"conveyor": {"units_per_tick": TYPE_FLOAT, "item_spacing": TYPE_FLOAT},
	"operators": {
		"human": {"speed": TYPE_FLOAT, "cost": TYPE_FLOAT},
		"robot": {"speed": TYPE_FLOAT, "cost": TYPE_FLOAT},
	},
	"prices": {JsonFile.ANY: TYPE_FLOAT},
	"repair_share": TYPE_FLOAT,
	"salvage": {"below": TYPE_FLOAT, "period_seconds": TYPE_FLOAT},
	"buildings": {JsonFile.ANY: {"kind": TYPE_STRING, "cost": TYPE_FLOAT}},
}
## Bâtiments que le jeu propose toujours : ils doivent exister dans le fichier.
const REQUIRED_BUILDINGS: Array[StringName] = [
	&"extractor", &"smelter", &"conveyor", &"relay", &"generator", &"floodlight", &"gate", &"counter", &"timer",
]
const RECIPE_SCHEMA: Dictionary = {
	"inputs": {JsonFile.ANY: TYPE_FLOAT},
	"outputs": {JsonFile.ANY: TYPE_FLOAT},
	"seconds": TYPE_FLOAT,
}

var types: Dictionary[StringName, BuildingType] = {}
var prices: Dictionary[StringName, int] = {}
var operator_speeds: Dictionary[StringName, float] = {}
var operator_costs: Dictionary[StringName, int] = {}
var conveyor_units_per_tick: int
var item_spacing: int
## Part du prix d'un bâtiment à payer pour réparer son épave (0 à 1).
var repair_share: float
## Sous ce nombre de crédits, le noyau récupère de la ferraille : 1 crédit par période. Personne ne reste bloqué.
var salvage_below: int
var salvage_seconds: float
var errors: Array[String] = []


static func load_from_file(path: String = DEFAULT_PATH) -> FactoryCatalog:
	var catalog: FactoryCatalog = FactoryCatalog.new()
	var values: Dictionary = JsonFile.load_dictionary(path, SCHEMA, catalog.errors)
	if catalog.errors.is_empty():
		catalog._read(values)
	return catalog


func _read(values: Dictionary) -> void:
	conveyor_units_per_tick = int(values["conveyor"]["units_per_tick"])
	item_spacing = int(values["conveyor"]["item_spacing"])
	# Sans cela, l'item suivant n'arrive pas pile au bout du convoyeur et le débit baisse.
	if conveyor_units_per_tick < 1 or item_spacing < 1 or item_spacing % conveyor_units_per_tick != 0:
		errors.append("conveyor.item_spacing doit être un multiple positif de units_per_tick")
	repair_share = values["repair_share"]
	if repair_share < 0.0 or repair_share > 1.0:
		errors.append("factory.json > repair_share doit être entre 0 et 1")
	salvage_below = int(values["salvage"]["below"])
	salvage_seconds = values["salvage"]["period_seconds"]
	if salvage_seconds <= 0.0:
		errors.append("factory.json > salvage > period_seconds doit être positif")
	for operator: String in values["operators"]:
		operator_speeds[StringName(operator)] = values["operators"][operator]["speed"]
		operator_costs[StringName(operator)] = int(values["operators"][operator]["cost"])
	for resource: String in values["prices"]:
		prices[StringName(resource)] = int(values["prices"][resource])
	for type_id: String in values["buildings"]:
		_read_building(type_id, values["buildings"][type_id])
	for type_id: StringName in REQUIRED_BUILDINGS:
		if not values["buildings"].has(type_id):
			errors.append("factory.json > buildings > %s est absent" % type_id)


func _read_building(type_id: String, values: Dictionary) -> void:
	var label: String = "factory.json > buildings > %s" % type_id
	if not BuildingType.KINDS.has(values["kind"]):
		errors.append("%s > kind est inconnu : %s" % [label, values["kind"]])
		return
	if BuildingType.KINDS[values["kind"]] == BuildingType.Kind.MACHINE:
		var count: int = errors.size()
		JsonFile.check(values.get("recipe"), RECIPE_SCHEMA, label + " > recipe", errors)
		if errors.size() > count:
			return
	types[StringName(type_id)] = BuildingType.from_dictionary(type_id, values)
