class_name FactoryAccounts
extends RefCounted
## Argent de l'usine : ce que chaque point de livraison paie, et le salaire des ouvriers.
##
## Un point de livraison achète au prix fort une certaine quantité de chaque ressource par minute. Le surplus est
## payé bien moins : il faut varier sa production ou ouvrir un autre marché, pas répéter la même ligne.

const SAVE_SCHEMA: Dictionary = {
	"appetites": {JsonFile.ANY: {"point": TYPE_FLOAT, "item": TYPE_STRING, "amount": TYPE_FLOAT}},
	"change": TYPE_FLOAT,
	"wages_due": TYPE_FLOAT,
	"surplus": TYPE_FLOAT,
}
## Contenu d'une sauvegarde faite avant l'arrivée des salaires.
const EMPTY_SAVE: Dictionary = {"appetites": [], "change": 0.0, "wages_due": 0.0, "surplus": 0.0}
const SECONDS_PER_MINUTE: float = 60.0
## Marge des arrondis : une unité tout juste redevenue disponible est payée au prix fort.
const EPSILON: float = 0.0001
## Appétit sous lequel un point est présenté comme plein : entre deux ventes, il remonte un peu.
const FULL_BELOW: float = 2.0

## Unités payées au prix réduit depuis le début.
var surplus: int = 0

var _catalog: FactoryCatalog
# Point de livraison -> ressource -> unités encore payées au prix fort. Absent : la quantité d'une minute.
var _appetites: Dictionary[int, Dictionary] = {}
# Fractions de crédit pas encore versées, et salaires pas encore prélevés.
var _change: float = 0.0
var _wages_due: float = 0.0


func _init(catalog: FactoryCatalog) -> void:
	_catalog = catalog


## Les points de livraison retrouvent peu à peu leur appétit.
func step(tick_duration: float) -> void:
	for appetites: Dictionary in _appetites.values():
		for item: StringName in appetites:
			var demand: float = _catalog.demands[item]
			appetites[item] = minf(appetites[item] + demand / SECONDS_PER_MINUTE * tick_duration, demand)


## Crédits versés pour une unité livrée. Les fractions sont gardées pour la suivante.
func sell(point: Building, item: StringName) -> int:
	var appetites: Dictionary = _appetites.get_or_add(point.id, {})
	var left: float = appetites.get(item, _catalog.demands[item])
	var share: float = point.type.price_share
	if left >= 1.0 - EPSILON:
		left -= 1.0
	else:
		share *= _catalog.surplus_share
		surplus += 1
	appetites[item] = left
	_change += _catalog.prices[item] * share
	var paid: int = floori(_change + EPSILON)
	_change = maxf(_change - paid, 0.0)
	return paid


## Ressources que ce point ne paie plus au prix fort en ce moment.
func get_full_items(point_id: int) -> Array[StringName]:
	var items: Array[StringName] = []
	for item: StringName in _appetites.get(point_id, {}):
		if _appetites[point_id][item] < FULL_BELOW:
			items.append(item)
	return items


## Salaires à prélever maintenant. Rien n'est pris sous le plancher : cette part-là est oubliée, jamais réclamée.
func take_wages(workers: int, credits: int, tick_duration: float) -> int:
	_wages_due += _catalog.wage_per_minute * workers / SECONDS_PER_MINUTE * tick_duration
	var due: int = floori(_wages_due + EPSILON)
	_wages_due = maxf(_wages_due - due, 0.0)
	return mini(due, maxi(credits - _catalog.wage_floor, 0))


func save_state() -> Dictionary:
	var appetites: Array[Dictionary] = []
	for point_id: int in _appetites:
		for item: StringName in _appetites[point_id]:
			appetites.append({"point": point_id, "item": item, "amount": _appetites[point_id][item]})
	return {"appetites": appetites, "change": _change, "wages_due": _wages_due, "surplus": surplus}


func load_state(values: Dictionary) -> void:
	for entry: Dictionary in values["appetites"]:
		var item: StringName = StringName(entry["item"])
		if _catalog.demands.has(item):
			_appetites.get_or_add(int(entry["point"]), {})[item] = clampf(entry["amount"], 0.0, _catalog.demands[item])
	_change = clampf(values["change"], 0.0, 1.0)
	_wages_due = clampf(values["wages_due"], 0.0, 1.0)
	surplus = maxi(int(values["surplus"]), 0)
