class_name BuildingType
extends RefCounted
## Description d'un type de bâtiment, lue dans data/factory.json.

## NETWORK : noyau, relais, générateur, projecteur, compteur, minuterie ; sans rôle dans la production.
## GATE : convoyeur d'une cellule qui peut se fermer ou dévier les items.
## JUNCTION : fusionneur, répartiteur ou trieur, d'une cellule aussi.
## DOCK : quai de camions, l'avant tourné vers la route.
## SITE : grand chantier, qui garde ce qu'on lui livre sans le payer (WorksSystem).
enum Kind { MACHINE, CONVEYOR, DELIVERY, NETWORK, GATE, JUNCTION, DOCK, SITE }

const KINDS: Dictionary[String, Kind] = {
	"machine": Kind.MACHINE,
	"conveyor": Kind.CONVEYOR,
	"delivery": Kind.DELIVERY,
	"network": Kind.NETWORK,
	"gate": Kind.GATE,
	"junction": Kind.JUNCTION,
	"dock": Kind.DOCK,
	"site": Kind.SITE,
}
const SORT_INPUTS: String = "inputs"
const SORT_OUTPUTS: String = "outputs"

var id: StringName
var kind: Kind
var cost: int
var buildable: bool
## Machine qu'un robot ne sait pas tenir.
var human_only: bool
## Ressource du gisement sur lequel ce bâtiment se pose (vide : n'importe où).
var deposit: StringName
## Point de livraison : part du prix qu'il paie. En dessous de 1, c'est un partage avec les habitants.
var price_share: float
## Recette (machines seulement) : ressource -> quantité.
var inputs: Dictionary[StringName, int] = {}
var outputs: Dictionary[StringName, int] = {}
var recipe_seconds: float = 0.0
## Quai : objets gardés en attendant un camion ou un tapis.
var capacity: int = 0
## Côtés d'un aiguillage, en quarts de tour depuis l'avant dans le sens horaire : 0 avant, 1 droite, 2 arrière, 3 gauche.
var input_sides: Array[int] = []
var output_sides: Array[int] = []
## Côtés qui portent une règle de tri (vide pour une pièce simple).
var sorted_sides: Array[int] = []
var sorts_inputs: bool = false
var sorts_outputs: bool = false


static func from_dictionary(type_id: String, values: Dictionary) -> BuildingType:
	var type: BuildingType = BuildingType.new()
	type.id = StringName(type_id)
	type.kind = KINDS[values["kind"]]
	type.cost = int(values["cost"])
	type.buildable = values.get("buildable", true)
	type.human_only = values.get("human_only", false)
	type.deposit = StringName(values.get("deposit", ""))
	type.price_share = values.get("price_share", 1.0)
	type.capacity = int(values.get("capacity", 0))
	if type.kind == Kind.MACHINE:
		var recipe: Dictionary = values["recipe"]
		type.inputs = _read_amounts(recipe["inputs"])
		type.outputs = _read_amounts(recipe["outputs"])
		type.recipe_seconds = recipe["seconds"]
	if type.kind == Kind.JUNCTION:
		type.input_sides.assign(values["inputs"].map(func(side: float) -> int: return int(side)))
		type.output_sides.assign(values["outputs"].map(func(side: float) -> int: return int(side)))
		type.sorts_inputs = values.get("sorts") == SORT_INPUTS
		type.sorts_outputs = values.get("sorts") == SORT_OUTPUTS
		if type.sorts_inputs or type.sorts_outputs:
			type.sorted_sides = type.input_sides if type.sorts_inputs else type.output_sides
	return type


static func _read_amounts(values: Dictionary) -> Dictionary[StringName, int]:
	var amounts: Dictionary[StringName, int] = {}
	for resource: String in values:
		amounts[StringName(resource)] = int(values[resource])
	return amounts
