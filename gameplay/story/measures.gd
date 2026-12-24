class_name Measures
extends RefCounted
## Mesures de l'usine que les conditions des fichiers de réglages peuvent demander, par leur nom.
## L'histoire en a davantage (StorySystem) ; le mode libre n'a que celles d'une usine sans menace.

const CONDITIONS_SCHEMA: Dictionary = {JsonFile.ANY: {
	"goal": TYPE_STRING, "item": TYPE_STRING, "at_least": TYPE_FLOAT, "below": TYPE_FLOAT,
}}

var _factory: FactorySystem
# Mesure -> fonction(objet) -> valeur actuelle.
var _sources: Dictionary[StringName, Callable]


func _init(factory: FactorySystem, sources: Dictionary[StringName, Callable]) -> void:
	_factory = factory
	_sources = sources


## Mesures du mode libre.
static func for_free_mode(factory: FactorySystem, network: NetworkSystem, village: VillageSystem, orders: OrderSystem, stats: ProductionStats) -> Measures:
	return Measures.new(factory, {
		&"delivered": func(item: StringName) -> float: return factory.delivered.get(item, 0),
		&"rate": func(item: StringName) -> float: return stats.get_delivered(item),
		&"houses": func(_item: StringName) -> float: return village.count_served(),
		&"orders": func(_item: StringName) -> float: return orders.kept,
		&"order_streak": func(_item: StringName) -> float: return orders.streak,
		&"humans": func(_item: StringName) -> float: return factory.count_operators(Building.HUMAN),
		&"robots": func(_item: StringName) -> float: return factory.count_operators(Building.ROBOT),
		&"energy": func(_item: StringName) -> float: return network.energy_produced,
	})


func has(goal: StringName) -> bool:
	return _sources.has(goal)


func read(goal: StringName, item: StringName) -> float:
	return _sources[goal].call(item)


## Vrai si toutes les conditions sont remplies en ce moment : chacune entre `at_least` compris et `below` exclu.
func are_met(conditions: Array[Dictionary]) -> bool:
	return conditions.all(func(condition: Dictionary) -> bool:
		var value: float = read(StringName(condition["goal"]), StringName(condition["item"]))
		return value >= condition["at_least"] and value < condition["below"])


## Erreurs dans des conditions lues dans un fichier de réglages.
func check(conditions: Array[Dictionary]) -> Array[String]:
	var found: Array[String] = []
	for condition: Dictionary in conditions:
		if not has(StringName(condition["goal"])):
			found.append("mesure inconnue « %s »" % condition["goal"])
		elif condition["goal"] == "rate" and not _factory.catalog.prices.has(StringName(condition["item"])):
			found.append("ressource inconnue « %s »" % condition["item"])
	return found
