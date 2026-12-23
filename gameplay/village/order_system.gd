class_name OrderSystem
extends SimulationSystem
## Commandes des habitants, présentes dès qu'un marché est sur la carte.
##
## Un marché propose une commande ; le joueur l'accepte, en demande une autre ou la laisse passer, sans
## conséquence. Acceptée et livrée à temps, elle paie bien et rassure, et paie mieux encore si la ressource
## n'est pas celle de la commande précédente. Acceptée et manquée, elle déçoit.

const DEFAULT_PATH: String = "res://data/orders.json"
const TEXTS_PATH: String = "res://narration/commandes.json"
const SCHEMA: Dictionary = {
	"pause_seconds": TYPE_FLOAT,
	"offer_seconds": TYPE_FLOAT,
	"growth": TYPE_FLOAT,
	"growth_maximum": TYPE_FLOAT,
	"reward_share": TYPE_FLOAT,
	"variety_share": TYPE_FLOAT,
	"kept_mistrust": TYPE_FLOAT,
	"missed_mistrust": TYPE_FLOAT,
	"offers": {JsonFile.ANY: {
		"id": TYPE_STRING, "item": TYPE_STRING, "maker": TYPE_STRING, "amount": TYPE_FLOAT, "seconds": TYPE_FLOAT,
	}},
}
const TEXT_SCHEMA: Dictionary = {"orders": {JsonFile.ANY: {
	"title": TYPE_STRING, "request": TYPE_STRING, "kept": TYPE_STRING, "missed": TYPE_STRING,
}}}
const SAVE_SCHEMA: Dictionary = {
	"phase": TYPE_STRING, "time_left": TYPE_FLOAT, "offer": TYPE_STRING, "amount": TYPE_FLOAT, "before": TYPE_FLOAT,
	"kept": TYPE_FLOAT, "missed": TYPE_FLOAT, "random": TYPE_STRING,
	"last_item": TYPE_STRING, "streak": TYPE_FLOAT,
}
## Contenu d'une sauvegarde faite avant l'arrivée des commandes.
const EMPTY_SAVE: Dictionary = {
	"phase": "pause", "time_left": 20.0, "offer": "", "amount": 0.0, "before": 0.0, "kept": 0.0, "missed": 0.0, "random": "0",
	"last_item": "", "streak": 0.0,
}

const PAUSE: StringName = &"pause"
const OFFERED: StringName = &"offered"
const ACCEPTED: StringName = &"accepted"
const PHASES: Array[StringName] = [PAUSE, OFFERED, ACCEPTED]

var phase: StringName = PAUSE
## Secondes avant la fin de la phase.
var time_left: float = 0.0
## Commande proposée ou en cours (vide : aucune). Son texte est dans narration/commandes.json.
var offer_id: StringName = &""
var item: StringName = &""
var amount: int = 0
## Commandes livrées à temps, et commandes acceptées puis manquées.
var kept: int = 0
var missed: int = 0
## Commandes tenues depuis la dernière manquée.
var streak: int = 0
## Ressource de la dernière commande tenue (vide : aucune).
var last_item: StringName = &""
var errors: Array[String] = []

var _factory: FactorySystem
var _mistrust: MistrustSystem
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _values: Dictionary
var _texts: Dictionary
var _is_present: bool = false
# Livraisons de cette ressource déjà faites aux marchés quand la commande a été acceptée.
var _before: int = 0


func _init(factory: FactorySystem, mistrust: MistrustSystem, random_seed: int, path: String = DEFAULT_PATH) -> void:
	_factory = factory
	_mistrust = mistrust
	_random.seed = random_seed
	_values = JsonFile.load_dictionary(path, SCHEMA, errors)
	_texts = JsonFile.load_dictionary(TEXTS_PATH, TEXT_SCHEMA, errors)
	if not errors.is_empty():
		return
	for offer: Dictionary in _values["offers"]:
		if not factory.catalog.prices.has(StringName(offer["item"])) or not factory.catalog.types.has(StringName(offer["maker"])):
			errors.append("orders.json : la commande « %s » demande une ressource ou une machine inconnue" % offer["id"])
		if not _texts["orders"].has(offer["id"]):
			errors.append("narration : commande « %s » sans texte" % offer["id"])
	time_left = _values["pause_seconds"]
	for building: Building in factory.buildings.values():
		_is_present = _is_present or building.type.id == VillageSystem.MARKET


func step(_tick: int, tick_duration: float) -> void:
	if not _is_present:
		return
	time_left = maxf(time_left - tick_duration, 0.0)
	if phase == ACCEPTED and get_progress() >= amount:
		_finish(true)
	elif time_left > 0.0:
		return
	elif phase == PAUSE:
		_propose()
	elif phase == OFFERED:
		_rest()
	else:
		_finish(false)


## Accepte la commande proposée. Renvoie false s'il n'y en a pas.
func accept() -> bool:
	if phase != OFFERED:
		return false
	_before = _factory.shared.get(item, 0)
	time_left = _find_offer(offer_id)["seconds"]
	_enter(ACCEPTED)
	return true


## Demande autre chose au marché. Renvoie false si aucune commande n'est proposée.
func ask_another() -> bool:
	if phase != OFFERED:
		return false
	_propose()
	return true


## Vrai si cette commande donne droit à la prime de variété.
func is_varied() -> bool:
	return last_item != &"" and item != last_item


## Texte d'une commande : `title`, `request`, `kept` ou `missed`.
func get_text(id: StringName, key: String) -> String:
	return _texts["orders"][String(id)][key]


## Quantité déjà livrée aux marchés pour la commande en cours.
func get_progress() -> int:
	return mini(_factory.shared.get(item, 0) - _before, amount) if phase == ACCEPTED else 0


## Crédits versés en plus de la vente, si la commande est livrée à temps.
func get_reward() -> int:
	var share: float = _values["reward_share"]
	if is_varied():
		share += _values["variety_share"]
	return roundi(_factory.catalog.prices.get(item, 0) * amount * share)


## Temps total accordé à la commande, en secondes.
func get_duration() -> float:
	return 0.0 if offer_id == &"" else _find_offer(offer_id)["seconds"]


# Seulement ce que le joueur sait déjà produire. La ressource change à chaque fois, ou au moins la demande.
func _propose() -> void:
	var choices: Array = _values["offers"].filter(func(offer: Dictionary) -> bool:
		return not _factory.locked.has(StringName(offer["maker"])))
	for key: String in ["id", "item"]:
		var last: StringName = offer_id if key == "id" else item
		var others: Array = choices.filter(func(offer: Dictionary) -> bool: return StringName(offer[key]) != last)
		if not others.is_empty():
			choices = others
	if choices.is_empty():
		_rest()
		return
	var chosen: Dictionary = choices[_random.randi_range(0, choices.size() - 1)]
	offer_id = StringName(chosen["id"])
	item = StringName(chosen["item"])
	amount = roundi(chosen["amount"] * minf(1.0 + _values["growth"] * kept, _values["growth_maximum"]))
	time_left = _values["offer_seconds"]
	_enter(OFFERED)


func _finish(was_kept: bool) -> void:
	if was_kept:
		kept += 1
		streak += 1
		_factory.credits += get_reward()
		last_item = item
	else:
		missed += 1
		streak = 0
	_mistrust.add(_values["kept_mistrust" if was_kept else "missed_mistrust"])
	Events.order_finished.emit(offer_id, was_kept)
	_rest()


func _rest() -> void:
	time_left = _values["pause_seconds"]
	_enter(PAUSE)


func _enter(new_phase: StringName) -> void:
	phase = new_phase
	Events.order_phase_changed.emit(phase)


func _find_offer(id: StringName) -> Dictionary:
	for offer: Dictionary in _values["offers"]:
		if StringName(offer["id"]) == id:
			return offer
	return {}


# --- Sauvegarde ---

func save_state() -> Dictionary:
	return {
		"phase": phase, "time_left": time_left, "offer": offer_id, "amount": amount, "before": _before,
		"kept": kept, "missed": missed, "random": str(_random.state),
		"last_item": last_item, "streak": streak,
	}


func load_state(values: Dictionary, load_errors: Array[String]) -> void:
	phase = StringName(values["phase"])
	offer_id = StringName(values["offer"])
	var offer: Dictionary = _find_offer(offer_id)
	if not phase in PHASES or (phase != PAUSE and offer.is_empty()):
		load_errors.append("commande impossible")
		return
	item = StringName(offer.get("item", ""))
	time_left = maxf(values["time_left"], 0.0)
	amount = maxi(int(values["amount"]), 0)
	_before = maxi(int(values["before"]), 0)
	kept = maxi(int(values["kept"]), 0)
	missed = maxi(int(values["missed"]), 0)
	last_item = StringName(values["last_item"])
	streak = maxi(int(values["streak"]), 0)
	_random.state = String(values["random"]).to_int()
