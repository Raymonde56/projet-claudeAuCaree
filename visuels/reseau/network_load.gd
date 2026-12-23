class_name NetworkLoad
extends RefCounted
## Sens et charge des câbles : combien de bâtiments chacun alimente, en partant du noyau.
## Lit le réseau sans le modifier. Appeler `network.update_network()` avant.

## Câble -> bâtiments servis. Un câble de secours, qui ne porte rien, vaut 0.
var served: Dictionary[int, int] = {}
## Nombre de câbles entre le noyau et le bâtiment relié le plus lointain.
var depth: int = 0


func _init(network: NetworkSystem) -> void:
	# Bâtiments reliés, du plus lointain au plus proche : chacun transmet sa charge au suivant.
	var online: Dictionary[Building, int] = {}
	for link: NetworkLink in network.links.values():
		served[link.id] = 0
		for building: Building in [link.from, link.to]:
			if network.is_online(building):
				online[building] = 1
	var ordered: Array[Building] = online.keys()
	ordered.sort_custom(func(a: Building, b: Building) -> bool:
		return network.get_distance_to_core(a) > network.get_distance_to_core(b))
	for building: Building in ordered:
		var distance: int = network.get_distance_to_core(building)
		depth = maxi(depth, distance)
		for link: NetworkLink in network.get_links(building):
			var other: Building = link.get_other(building)
			if link.state != NetworkLink.CUT and online.has(other) and network.get_distance_to_core(other) == distance - 1:
				served[link.id] = online[building]
				online[other] += online[building]
				break


## Bâtiment d'où vient le courant : le plus proche du noyau. Un bout non relié passe toujours en second.
static func get_source(network: NetworkSystem, link: NetworkLink) -> Building:
	var from: int = network.get_distance_to_core(link.from)
	var to: int = network.get_distance_to_core(link.to)
	return link.to if to >= 0 and (from < 0 or to < from) else link.from
