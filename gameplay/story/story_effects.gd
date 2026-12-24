class_name StoryEffects
extends RefCounted
## Effets qui durent des réponses données dans l'histoire. Comme les améliorations, ils modifient les réglages de la
## partie en cours, et une sauvegarde reprise les applique de nouveau.

var _factory: FactorySystem
var _network: NetworkSystem
var _village: VillageSystem
var _union: UnionSystem
# Effet -> fonction(valeur).
var _effects: Dictionary[StringName, Callable] = {
	&"gate_keepers": func(value: float) -> void: _factory.gate_keepers += int(value),
	&"human_speed": func(value: float) -> void: _factory.catalog.operator_speeds[Building.HUMAN] *= value,
	&"core_energy": func(value: float) -> void: _network.add_energy(NetworkSystem.CORE, int(value)),
	&"outage_share": func(value: float) -> void: _village.fallback_share *= value,
	&"union_quota": func(value: float) -> void: _union.quota += int(value),
	&"first_strike_seconds": func(value: float) -> void: _union.first_strike_bonus += value,
}


func _init(factory: FactorySystem, network: NetworkSystem, village: VillageSystem, union: UnionSystem) -> void:
	_factory = factory
	_network = network
	_village = village
	_union = union


func has(effect: StringName) -> bool:
	return _effects.has(effect)


func apply(option: Dilemma.Option) -> void:
	for effect: StringName in option.effects:
		_effects[effect].call(option.effects[effect])
