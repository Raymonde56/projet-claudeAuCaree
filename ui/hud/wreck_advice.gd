class_name WreckAdvice
extends RefCounted
## Sortie de crise : démonter une épave rend des crédits, même quand il n'y en a plus assez pour réparer.
##
## Lecture seule.

const CRISIS_ONE_TEXT: String = "Plus assez de crédits pour réparer. Démonter mon épave en rendrait %d (%s, clic maintenu)."
const CRISIS_TEXT: String = "Plus assez de crédits pour réparer. Démonter mes %d épaves en rendrait %d (%s, clic maintenu)."
const HINT_TEXT: String = "%s : épave   Clic : réparer (%d crédits)   %s, clic maintenu : démonter (+%d crédits%s)"
const LOST_ROBOT_TEXT: String = ", robot perdu"

var _factory: FactorySystem
var _network: NetworkSystem


func _init(factory: FactorySystem, network: NetworkSystem) -> void:
	_factory = factory
	_network = network


## Crédits rendus par le démontage d'une épave, câbles coupés déduits.
func get_salvage(wreck: Building) -> int:
	var cut_links: int = _network.get_links(wreck).filter(func(link: NetworkLink) -> bool: return link.state == NetworkLink.CUT).size()
	return maxi(wreck.type.cost - _factory.get_repair_cost(wreck) - cut_links * _network.repair_cost, 0)


## Alerte à garder affichée tant qu'aucune épave n'est réparable, vide sinon.
func describe_crisis() -> String:
	var wrecks: Array[Building] = _find_wrecks()
	if wrecks.is_empty() or wrecks.any(func(wreck: Building) -> bool: return _factory.get_repair_cost(wreck) <= _factory.credits):
		return ""
	# Un câble coupé entre deux épaves n'est payé qu'une fois : le vrai gain peut être un peu plus haut.
	var total: int = 0
	for wreck: Building in wrecks:
		total += get_salvage(wreck)
	if total == 0:
		return ""
	var key: String = UiTexts.get_key(&"demolish")
	return CRISIS_ONE_TEXT % [total, key] if wrecks.size() == 1 else CRISIS_TEXT % [wrecks.size(), total, key]


## Aide sous le curseur : les deux choix devant une épave.
func describe_wreck(wreck: Building) -> String:
	return HINT_TEXT % [UiTexts.NAMES[wreck.type.id], _factory.get_repair_cost(wreck), UiTexts.get_key(&"demolish"),
			get_salvage(wreck), LOST_ROBOT_TEXT if wreck.operator == Building.ROBOT else ""]


func _find_wrecks() -> Array[Building]:
	var wrecks: Array[Building] = []
	for building: Building in _factory.buildings.values():
		if building.is_broken() and building.type.buildable:
			wrecks.append(building)
	return wrecks
