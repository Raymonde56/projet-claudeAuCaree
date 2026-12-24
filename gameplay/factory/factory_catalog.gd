class_name FactoryCatalog
extends RefCounted
## Réglages de l'usine : bâtiments, recettes, prix, vitesses. Source : data/factory.json.

const DEFAULT_PATH: String = "res://data/factory.json"

const SCHEMA: Dictionary = {
	"conveyor": {"units_per_tick": TYPE_FLOAT, "item_spacing": TYPE_FLOAT, "jam_seconds": TYPE_FLOAT},
	"operators": {
		"human": {"speed": TYPE_FLOAT, "cost": TYPE_FLOAT},
		"robot": {"speed": TYPE_FLOAT, "cost": TYPE_FLOAT},
	},
	"prices": {JsonFile.ANY: TYPE_FLOAT},
	"demand": {JsonFile.ANY: TYPE_FLOAT},
	"surplus_share": TYPE_FLOAT,
	"wages": {"per_minute": TYPE_FLOAT, "floor": TYPE_FLOAT},
	"repair_share": TYPE_FLOAT,
	"salvage": {"below": TYPE_FLOAT, "period_seconds": TYPE_FLOAT},
	"buildings": {JsonFile.ANY: {"kind": TYPE_STRING, "cost": TYPE_FLOAT}},
}
## Bâtiments que le jeu propose toujours : ils doivent exister dans le fichier.
const REQUIRED_BUILDINGS: Array[StringName] = [
	&"extractor", &"smelter", &"conveyor", &"relay", &"generator", &"floodlight", &"gate", &"counter", &"timer",
	&"merger_2", &"merger_3", &"splitter_2", &"splitter_3",
	&"sort_merger_2", &"sort_merger_3", &"sort_splitter_2", &"sort_splitter_3",
]
const RECIPE_SCHEMA: Dictionary = {
	"inputs": {JsonFile.ANY: TYPE_FLOAT},
	"outputs": {JsonFile.ANY: TYPE_FLOAT},
	"seconds": TYPE_FLOAT,
}
const SIDES_SCHEMA: Dictionary = {
	"inputs": {JsonFile.ANY: TYPE_FLOAT},
	"outputs": {JsonFile.ANY: TYPE_FLOAT},
}

var types: Dictionary[StringName, BuildingType] = {}
var prices: Dictionary[StringName, int] = {}
## Ressource -> unités que chaque point de livraison achète au prix fort, par minute.
var demands: Dictionary[StringName, float] = {}
## Part du prix payée au-delà (0 à 1).
var surplus_share: float
## Salaire d'un ouvrier, et crédits sous lesquels rien n'est prélevé.
var wage_per_minute: float
var wage_floor: int
var operator_speeds: Dictionary[StringName, float] = {}
var operator_costs: Dictionary[StringName, int] = {}
var conveyor_units_per_tick: int
var item_spacing: int
## Attente avant qu'un trieur signale le côté qui le coince.
var jam_seconds: float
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
	jam_seconds = values["conveyor"]["jam_seconds"]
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
		if values["demand"].get(resource, 0.0) < 1.0:
			errors.append("factory.json > demand > %s doit valoir au moins 1" % resource)
		demands[StringName(resource)] = values["demand"].get(resource, 1.0)
	surplus_share = values["surplus_share"]
	if surplus_share < 0.0 or surplus_share > 1.0:
		errors.append("factory.json > surplus_share doit être entre 0 et 1")
	wage_per_minute = values["wages"]["per_minute"]
	wage_floor = int(values["wages"]["floor"])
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
	if BuildingType.KINDS[values["kind"]] == BuildingType.Kind.JUNCTION and not _check_sides(values, label):
		return
	if BuildingType.KINDS[values["kind"]] == BuildingType.Kind.DOCK and int(values.get("capacity", 0)) < 1:
		errors.append("%s > capacity doit valoir au moins 1" % label)
	types[StringName(type_id)] = BuildingType.from_dictionary(type_id, values)


func _check_sides(values: Dictionary, label: String) -> bool:
	var count: int = errors.size()
	JsonFile.check({"inputs": values.get("inputs"), "outputs": values.get("outputs")}, SIDES_SCHEMA, label, errors)
	if errors.size() > count:
		return false
	var seen: Array = []
	for side: Variant in values["inputs"] + values["outputs"]:
		if not int(side) in range(Building.DIRECTIONS.size()) or side in seen:
			errors.append("%s : le côté %s est inconnu ou répété" % [label, side])
		seen.append(side)
	if values["inputs"].is_empty() or values["outputs"].is_empty():
		errors.append("%s : il faut une entrée et une sortie" % label)
	if not values.get("sorts", BuildingType.SORT_INPUTS) in [BuildingType.SORT_INPUTS, BuildingType.SORT_OUTPUTS]:
		errors.append("%s > sorts est inconnu : %s" % [label, values["sorts"]])
	return errors.size() == count
