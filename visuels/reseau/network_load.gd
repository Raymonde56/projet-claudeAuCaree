class_name NetworkLoad
extends RefCounted
## Énergie portée par chaque câble, et son sens. Lit le réseau sans le modifier.
## Appeler `network.update_network()` avant.

## Nombre de câbles entre le noyau et le bâtiment relié le plus lointain.
var depth: int = 0

var _network: NetworkSystem
## Câble -> énergie nette de tout ce qu'il relie au noyau : négative s'il l'alimente, positive s'il en reçoit.
## Un câble de secours, qui ne porte rien, vaut 0.
var _energy: Dictionary[int, int] = {}


func _init(network: NetworkSystem) -> void:
	_network = network
	# Bâtiments reliés, du plus lointain au plus proche : chacun transmet son bilan au suivant.
	var balance: Dictionary[Building, int] = {}
	for link: NetworkLink in network.links.values():
		_energy[link.id] = 0
		for building: Building in [link.from, link.to]:
			if network.is_online(building):
				balance[building] = network.get_energy(building)
	var ordered: Array[Building] = balance.keys()
	ordered.sort_custom(func(a: Building, b: Building) -> bool:
		return network.get_distance_to_core(a) > network.get_distance_to_core(b))
	for building: Building in ordered:
		var distance: int = network.get_distance_to_core(building)
		depth = maxi(depth, distance)
		for link: NetworkLink in network.get_links(building):
			var other: Building = link.get_other(building)
			if link.state != NetworkLink.CUT and balance.has(other) and network.get_distance_to_core(other) == distance - 1:
				_energy[link.id] = balance[building]
				balance[other] += balance[building]
				break


## Énergie qui passe dans le câble, sans son sens.
func get_amount(link: NetworkLink) -> int:
	return absi(_energy[link.id])


## Vrai si le courant remonte vers le noyau : le câble mène à plus d'énergie produite que consommée.
func flows_to_core(link: NetworkLink) -> bool:
	return _energy[link.id] > 0


## Bout du câble le plus proche du noyau. Un bout non relié passe toujours en second.
func get_near_end(link: NetworkLink) -> Building:
	var from: int = _network.get_distance_to_core(link.from)
	var to: int = _network.get_distance_to_core(link.to)
	return link.to if to >= 0 and (from < 0 or to < from) else link.from
