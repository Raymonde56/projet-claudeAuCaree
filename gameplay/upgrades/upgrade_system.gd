class_name UpgradeSystem
extends SimulationSystem
## Améliorations du noyau : achetées une fois avec des crédits, elles durent toute la partie.
##
## Les réglages lus dans data/ appartiennent à la partie en cours : une amélioration les modifie sur place, et
## une sauvegarde reprise les modifie de nouveau.

const DEFAULT_PATH: String = "res://data/upgrades.json"
const TEXTS_PATH: String = "res://narration/ameliorations.json"
const SCHEMA: Dictionary = {"upgrades": {JsonFile.ANY: {
	"id": TYPE_STRING, "chapter": TYPE_FLOAT, "cost": TYPE_FLOAT, "mistrust": TYPE_FLOAT, "scar": TYPE_FLOAT,
	"effect": TYPE_STRING, "value": TYPE_FLOAT,
}}}
const TEXT_SCHEMA: Dictionary = {"upgrades": {JsonFile.ANY: {"title": TYPE_STRING, "hint": TYPE_STRING}}}
const SAVE_SCHEMA: Dictionary = {"owned": {JsonFile.ANY: TYPE_STRING}}
## Contenu d'une sauvegarde faite avant l'arrivée des améliorations.
const EMPTY_SAVE: Dictionary = {"owned": []}

## Réponses de `check_purchase()`.
const VALID: StringName = &"valid"
const OWNED: StringName = &"owned"
const TOO_EARLY: StringName = &"too_early"
const TOO_EXPENSIVE: StringName = &"too_expensive"

var upgrades: Array[Upgrade] = []
## Améliorations achetées, dans l'ordre.
var owned: Array[StringName] = []
var errors: Array[String] = []

var _factory: FactorySystem
var _network: NetworkSystem
var _mistrust: MistrustSystem
var _chapter: int
# Effet -> fonction(valeur).
var _effects: Dictionary[StringName, Callable] = {
	&"human_speed": func(value: float) -> void: _factory.catalog.operator_speeds[Building.HUMAN] *= value,
	&"robot_speed": func(value: float) -> void: _factory.catalog.operator_speeds[Building.ROBOT] *= value,
	&"repair_share": func(value: float) -> void: _factory.catalog.repair_share *= value,
	&"cable_range": func(value: float) -> void: _network.stretch_cables(value),
	&"core_energy": func(value: float) -> void: _network.add_energy(NetworkSystem.CORE, int(value)),
	&"generator_energy": func(value: float) -> void: _network.add_energy(BlackoutSystem.GENERATOR, int(value)),
}


func _init(factory: FactorySystem, network: NetworkSystem, mistrust: MistrustSystem, chapter: int, path: String = DEFAULT_PATH) -> void:
	_factory = factory
	_network = network
	_mistrust = mistrust
	_chapter = chapter
	var values: Dictionary = JsonFile.load_dictionary(path, SCHEMA, errors)
	var texts: Dictionary = JsonFile.load_dictionary(TEXTS_PATH, TEXT_SCHEMA, errors)
	if not errors.is_empty():
		return
	for source: Dictionary in values["upgrades"]:
		upgrades.append(_read(source, texts["upgrades"]))


## Améliorations proposées dans ce chapitre, achetées ou non.
func get_offered() -> Array[Upgrade]:
	return upgrades.filter(func(upgrade: Upgrade) -> bool: return upgrade.chapter <= _chapter)


## Dit si l'amélioration peut être achetée : VALID, ou la raison du refus.
func check_purchase(upgrade: Upgrade) -> StringName:
	if upgrade.id in owned:
		return OWNED
	if upgrade.chapter > _chapter:
		return TOO_EARLY
	return VALID if _factory.credits >= upgrade.cost else TOO_EXPENSIVE


func buy(id: StringName) -> bool:
	var upgrade: Upgrade = _find(id)
	if upgrade == null or check_purchase(upgrade) != VALID:
		return false
	_factory.credits -= upgrade.cost
	_apply(upgrade)
	_mistrust.add_scar(upgrade.scar)
	_mistrust.add(upgrade.mistrust)
	Events.upgrade_bought.emit(id)
	return true


func _apply(upgrade: Upgrade) -> void:
	owned.append(upgrade.id)
	_effects[upgrade.effect].call(upgrade.value)


func _find(id: StringName) -> Upgrade:
	for upgrade: Upgrade in upgrades:
		if upgrade.id == id:
			return upgrade
	return null


func _read(source: Dictionary, texts: Dictionary) -> Upgrade:
	var upgrade: Upgrade = Upgrade.new()
	upgrade.id = StringName(source["id"])
	upgrade.chapter = int(source["chapter"])
	upgrade.cost = int(source["cost"])
	upgrade.mistrust = source["mistrust"]
	upgrade.scar = source["scar"]
	upgrade.effect = StringName(source["effect"])
	upgrade.value = source["value"]
	if texts.has(source["id"]):
		upgrade.title = texts[source["id"]]["title"]
		upgrade.hint = texts[source["id"]]["hint"]
	else:
		errors.append("narration : amélioration « %s » sans texte" % upgrade.id)
	if not _effects.has(upgrade.effect):
		errors.append("upgrades.json : effet inconnu « %s »" % upgrade.effect)
	if upgrade.value <= 0.0 or upgrade.cost < 0:
		errors.append("upgrades.json : « %s » a une valeur ou un prix impossible" % upgrade.id)
	return upgrade


# --- Sauvegarde ---

func save_state() -> Dictionary:
	return {"owned": owned.duplicate()}


func load_state(values: Dictionary, load_errors: Array[String]) -> void:
	for id: String in values["owned"]:
		var upgrade: Upgrade = _find(StringName(id))
		if upgrade == null or upgrade.id in owned:
			load_errors.append("amélioration inconnue : %s" % id)
			return
		_apply(upgrade)
