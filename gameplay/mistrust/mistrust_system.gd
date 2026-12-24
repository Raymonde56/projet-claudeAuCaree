class_name MistrustSystem
extends SimulationSystem
## Méfiance des humains envers l'IA, de 0 à 100 %.
##
## Remplacer un ouvrier inquiète, et davantage si l'on enchaîne les remplacements. Une partie de
## cette peur est définitive : elle relève le plancher sous lequel la jauge ne redescend plus.

const DEFAULT_PATH: String = "res://data/mistrust.json"
const SCHEMA: Dictionary = {
	"start": TYPE_FLOAT,
	"thresholds": {JsonFile.ANY: TYPE_FLOAT},
	"worker_replaced": TYPE_FLOAT,
	"worker_replaced_scar": TYPE_FLOAT,
	"worker_scar_maximum": TYPE_FLOAT,
	"haste_window_seconds": TYPE_FLOAT,
	"haste_multiplier": TYPE_FLOAT,
	"worker_rehired": TYPE_FLOAT,
	"robot_unease_per_minute": TYPE_FLOAT,
	"habit_floor": TYPE_FLOAT,
	"goods_delivered": TYPE_FLOAT,
	"goods_calm_per_minute": TYPE_FLOAT,
	"worrying_goods": {JsonFile.ANY: TYPE_FLOAT},
	"saboteur_spotted": TYPE_FLOAT,
	"technician_dismissed": TYPE_FLOAT,
}
const SAVE_SCHEMA: Dictionary = {"value": TYPE_FLOAT, "scar": TYPE_FLOAT, "haste_left": TYPE_FLOAT, "goods_calm": TYPE_FLOAT}
const SCOPE: StringName = &"global"
const MAXIMUM: float = 100.0
## Réserve d'apaisement des livraisons : au-delà, seul le temps la remplit.
const GOODS_CALM_RESERVE: float = 1.0
const SECONDS_PER_MINUTE: float = 60.0

var value: float
## Part définitive de la méfiance.
var scar: float = 0.0
var errors: Array[String] = []

var _thresholds: Array[float] = []
var _worker_replaced: float
var _worker_replaced_scar: float
var _worker_scar_maximum: float
var _worker_rehired: float
var _robot_unease: float
var _habit_floor: float
var _goods_delivered: float
# Ce que les livraisons peuvent apaiser par seconde, quelle que soit la taille de l'usine, et ce qu'il en reste.
var _goods_calm_rate: float
var _goods_calm: float = GOODS_CALM_RESERVE
## Ressource -> méfiance ajoutée par unité livrée.
var _worrying_goods: Dictionary[StringName, float] = {}
var _saboteur_spotted: float
var _technician_dismissed: float
var _factory: FactorySystem
var _haste_window: float
var _haste_multiplier: float
var _haste_left: float = 0.0
var _is_silent: bool = false


func _init(path: String = DEFAULT_PATH) -> void:
	var values: Dictionary = JsonFile.load_dictionary(path, SCHEMA, errors)
	if not errors.is_empty():
		return
	value = values["start"]
	_thresholds.assign(values["thresholds"])
	_worker_replaced = values["worker_replaced"]
	_worker_replaced_scar = values["worker_replaced_scar"]
	_worker_scar_maximum = values["worker_scar_maximum"]
	_worker_rehired = values["worker_rehired"]
	_robot_unease = values["robot_unease_per_minute"] / SECONDS_PER_MINUTE
	_habit_floor = values["habit_floor"]
	_goods_delivered = values["goods_delivered"]
	_goods_calm_rate = values["goods_calm_per_minute"] / SECONDS_PER_MINUTE
	for item: String in values["worrying_goods"]:
		_worrying_goods[StringName(item)] = values["worrying_goods"][item]
	_saboteur_spotted = values["saboteur_spotted"]
	_technician_dismissed = values["technician_dismissed"]
	_haste_window = values["haste_window_seconds"]
	_haste_multiplier = values["haste_multiplier"]


func step(_tick: int, tick_duration: float) -> void:
	_haste_left = maxf(_haste_left - tick_duration, 0.0)
	_goods_calm = minf(_goods_calm + _goods_calm_rate * tick_duration, GOODS_CALM_RESERVE)
	# Une usine presque vide met mal à l'aise, même quand rien n'arrive.
	if _factory != null:
		add(_robot_unease * (_factory.count_operators(Building.ROBOT) + _factory.robot_drivers) * tick_duration)


## Mode libre : personne ne se méfie, quoi que fasse l'usine. La jauge reste à zéro.
func silence() -> void:
	_is_silent = true
	value = 0.0
	scar = 0.0


func watch(factory: FactorySystem) -> void:
	_factory = factory
	factory.worker_replaced.connect(on_worker_replaced)
	factory.worker_rehired.connect(on_worker_rehired)
	factory.goods_delivered.connect(on_goods_delivered)
	factory.item_delivered.connect(on_item_delivered)


func on_worker_replaced() -> void:
	if _is_silent:
		return
	var multiplier: float = _haste_multiplier if _haste_left > 0.0 else 1.0
	_haste_left = _haste_window
	scar = maxf(scar, minf(scar + _worker_replaced_scar, _worker_scar_maximum))
	add(_worker_replaced * multiplier)


func on_worker_rehired() -> void:
	add(_worker_rehired)


func on_goods_delivered(amount: int) -> void:
	var relief: float = minf(-_goods_delivered * amount, _goods_calm)
	_goods_calm -= relief
	calm(-relief)


func on_item_delivered(item: StringName) -> void:
	add(_worrying_goods.get(item, 0.0))


func on_saboteur_spotted() -> void:
	add(_saboteur_spotted)


func on_technician_dismissed() -> void:
	add(_technician_dismissed)


func save_state() -> Dictionary:
	return {"value": value, "scar": scar, "haste_left": _haste_left, "goods_calm": _goods_calm}


func load_state(values: Dictionary) -> void:
	scar = clampf(values["scar"], 0.0, MAXIMUM)
	value = clampf(values["value"], scar, MAXIMUM)
	_haste_left = maxf(values["haste_left"], 0.0)
	_goods_calm = clampf(values["goods_calm"], 0.0, GOODS_CALM_RESERVE)


## Augmente la part définitive, sans dépasser le maximum de la jauge.
func add_scar(amount: float) -> void:
	if _is_silent:
		return
	scar = minf(scar + amount, MAXIMUM)
	add(0.0)


## Apaisement par habitude : lumière, livraisons, accord tenu. On s'y fait, mais on ne fait pas confiance pour
## autant : la jauge ne descend pas sous un certain niveau. Seuls les cadeaux et les gestes vont plus bas.
func calm(amount: float) -> void:
	if value > _habit_floor:
		add(maxf(amount, _habit_floor - value))


## Fait monter ou descendre la jauge, sans passer sous la part définitive.
func add(amount: float) -> void:
	if _is_silent:
		return
	var old_value: float = value
	value = clampf(value + amount, scar, MAXIMUM)
	if value == old_value:
		return
	Events.mistrust_changed.emit(SCOPE, old_value, value)
	for threshold: float in _thresholds:
		if old_value < threshold and value >= threshold:
			Events.mistrust_threshold_crossed.emit(threshold, true)
		elif old_value >= threshold and value < threshold:
			Events.mistrust_threshold_crossed.emit(threshold, false)
