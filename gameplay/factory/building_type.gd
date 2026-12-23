class_name BuildingType
extends RefCounted
## Description d'un type de bâtiment, lue dans data/factory.json.

## NETWORK : noyau, relais, générateur, projecteur, compteur, minuterie ; sans rôle dans la production.
## GATE : convoyeur d'une cellule qui peut se fermer ou dévier les items.
enum Kind { MACHINE, CONVEYOR, DELIVERY, NETWORK, GATE }

const KINDS: Dictionary[String, Kind] = {
	"machine": Kind.MACHINE,
	"conveyor": Kind.CONVEYOR,
	"delivery": Kind.DELIVERY,
	"network": Kind.NETWORK,
	"gate": Kind.GATE,
}

var id: StringName
var kind: Kind
var cost: int
var buildable: bool
var needs_deposit: bool
## Recette (machines seulement) : ressource -> quantité.
var inputs: Dictionary[StringName, int] = {}
var outputs: Dictionary[StringName, int] = {}
var recipe_seconds: float = 0.0


static func from_dictionary(type_id: String, values: Dictionary) -> BuildingType:
	var type: BuildingType = BuildingType.new()
	type.id = StringName(type_id)
	type.kind = KINDS[values["kind"]]
	type.cost = int(values["cost"])
	type.buildable = values.get("buildable", true)
	type.needs_deposit = values.get("needs_deposit", false)
	if type.kind == Kind.MACHINE:
		var recipe: Dictionary = values["recipe"]
		type.inputs = _read_amounts(recipe["inputs"])
		type.outputs = _read_amounts(recipe["outputs"])
		type.recipe_seconds = recipe["seconds"]
	return type


static func _read_amounts(values: Dictionary) -> Dictionary[StringName, int]:
	var amounts: Dictionary[StringName, int] = {}
	for resource: String in values:
		amounts[StringName(resource)] = int(values[resource])
	return amounts
