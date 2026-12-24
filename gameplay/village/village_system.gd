class_name VillageSystem
extends SimulationSystem
## Villages reliés à l'usine : maisons alimentées et marché.
##
## Une maison bien alimentée calme les habitants, minute après minute. Une panne qui dure les inquiète,
## sauf s'ils ont eux-mêmes coupé le courant du quartier. Le marché paie mal, mais rassure bien plus.

const HOUSE: StringName = &"house"
const MARKET: StringName = &"market"
const SECONDS_PER_MINUTE: float = 60.0
const DEFAULT_PATH: String = "res://data/village.json"
const SCHEMA: Dictionary = {
	"calm_per_house_minute": TYPE_FLOAT,
	"calming_houses": TYPE_FLOAT,
	"outage_grace_seconds": TYPE_FLOAT,
	"outage_mistrust": TYPE_FLOAT,
	"blaming_houses": TYPE_FLOAT,
	"shared_mistrust": TYPE_FLOAT,
	"goodwill_maximum": TYPE_FLOAT,
	"goodwill_per_minute": TYPE_FLOAT,
}
const SAVE_SCHEMA: Dictionary = {
	"houses": {JsonFile.ANY: {"id": TYPE_FLOAT, "state": TYPE_STRING, "grace_left": TYPE_FLOAT}},
	"outages": TYPE_FLOAT,
	"goodwill": TYPE_FLOAT,
}

## Jamais alimentée par l'usine.
const WAITING: StringName = &"waiting"
const SERVED: StringName = &"served"
## Privée du courant qu'elle recevait.
const OUTAGE: StringName = &"outage"
## Ses habitants sont partis (CraftSystem) : ni éclairée, ni en panne.
const EMPTY: StringName = &"empty"
const STATES: Array[StringName] = [WAITING, SERVED, OUTAGE, EMPTY]

## Pannes que les habitants ont reprochées à l'usine depuis le début.
var outages: int = 0
## Livraisons au marché qui rassureront encore. Trop fréquentes, elles deviennent une habitude.
var goodwill: float
## Effet des grands chantiers : calme apporté par une maison éclairée, et reproches pour une panne.
var calm_share: float = 1.0
var outage_share: float = 1.0
## Reproches pour une panne quand les habitants ont de quoi s'éclairer sans l'usine (choix de l'histoire).
var fallback_share: float = 1.0
var errors: Array[String] = []

var _factory: FactorySystem
var _network: NetworkSystem
var _mistrust: MistrustSystem
var _houses: Array[Building] = []
var _states: Dictionary[int, StringName] = {}
# Maison en panne -> secondes avant que ses habitants le reprochent. À 0, c'est déjà fait.
var _grace_left: Dictionary[int, float] = {}
var _calm_per_second: float
var _calming_houses: int
var _goodwill_maximum: float
var _goodwill_per_second: float
var _grace: float
var _outage_mistrust: float
var _blaming_houses: int
var _shared_mistrust: float


func _init(factory: FactorySystem, network: NetworkSystem, mistrust: MistrustSystem, path: String = DEFAULT_PATH) -> void:
	_factory = factory
	_network = network
	_mistrust = mistrust
	var values: Dictionary = JsonFile.load_dictionary(path, SCHEMA, errors)
	if not errors.is_empty():
		return
	_calm_per_second = values["calm_per_house_minute"] / SECONDS_PER_MINUTE
	_calming_houses = int(values["calming_houses"])
	_goodwill_maximum = values["goodwill_maximum"]
	_goodwill_per_second = values["goodwill_per_minute"] / SECONDS_PER_MINUTE
	goodwill = _goodwill_maximum
	_grace = values["outage_grace_seconds"]
	_outage_mistrust = values["outage_mistrust"]
	_blaming_houses = int(values["blaming_houses"])
	_shared_mistrust = values["shared_mistrust"]
	for building: Building in factory.buildings.values():
		if building.type.id == HOUSE:
			_houses.append(building)
			_states[building.id] = WAITING
	factory.goods_shared.connect(_on_goods_shared)


func step(_tick: int, tick_duration: float) -> void:
	for house: Building in _houses:
		_update_house(house, tick_duration)
	goodwill = minf(goodwill + _goodwill_per_second * tick_duration, _goodwill_maximum)
	_mistrust.calm(_calm_per_second * calm_share * mini(count_served(), _calming_houses) * tick_duration)


func get_houses() -> Array[Building]:
	return _houses


func get_house_state(house: Building) -> StringName:
	return _states[house.id]


## Vide une maison, ou lui rend ses habitants : elle attend alors la lumière comme la première fois.
func set_empty(house: Building, is_empty: bool) -> void:
	_set_state(house, EMPTY if is_empty else WAITING)


func count_served() -> int:
	return _states.values().count(SERVED)


func _update_house(house: Building, tick_duration: float) -> void:
	if _states[house.id] == EMPTY:
		return
	if _network.is_online(house) and _network.get_energy_ratio() >= 1.0:
		_set_state(house, SERVED)
		return
	if _states[house.id] == SERVED:
		_grace_left[house.id] = _grace
		_set_state(house, OUTAGE)
	# Les habitants ne reprochent pas la coupure qu'ils ont décidée, ni l'arrêt du noyau.
	var is_their_doing: bool = _network.is_dark(house) or not _network.is_core_enabled()
	if _states[house.id] != OUTAGE or is_their_doing or _grace_left[house.id] <= 0.0:
		return
	_grace_left[house.id] -= tick_duration
	if _grace_left[house.id] <= 0.0:
		_grace_left[house.id] = 0.0
		outages += 1
		# Une même panne n'empire pas sans fin : au-delà de quelques maisons, c'est toujours la même colère.
		if _count_blaming() <= _blaming_houses:
			_mistrust.add(_outage_mistrust * outage_share * fallback_share)
		Events.house_outage_blamed.emit(house.id)


func _count_blaming() -> int:
	return _houses.filter(func(house: Building) -> bool:
		return _states[house.id] == OUTAGE and _grace_left[house.id] <= 0.0).size()


func _set_state(house: Building, state: StringName) -> void:
	if _states[house.id] != state:
		_states[house.id] = state
		Events.house_state_changed.emit(house.id, state)


func _on_goods_shared(amount: int) -> void:
	var welcome: int = mini(amount, int(goodwill))
	goodwill -= welcome
	_mistrust.add(_shared_mistrust * welcome)


# --- Sauvegarde ---

func save_state() -> Dictionary:
	var saved: Array[Dictionary] = []
	for house: Building in _houses:
		saved.append({"id": house.id, "state": _states[house.id], "grace_left": _grace_left.get(house.id, 0.0)})
	return {"houses": saved, "outages": outages, "goodwill": goodwill}


func load_state(values: Dictionary, load_errors: Array[String]) -> void:
	outages = maxi(int(values["outages"]), 0)
	goodwill = clampf(values["goodwill"], 0.0, _goodwill_maximum)
	for entry: Dictionary in values["houses"]:
		var id: int = int(entry["id"])
		if not _states.has(id) or not StringName(entry["state"]) in STATES:
			load_errors.append("maison impossible")
			return
		_states[id] = StringName(entry["state"])
		_grace_left[id] = clampf(entry["grace_left"], 0.0, _grace)
