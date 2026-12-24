class_name SecondPaths
extends RefCounted
## Cherche les bâtiments qu'aucun câble coupé, pris seul, ne peut séparer du noyau.

## Identifiants de ces bâtiments (ensemble), noyau compris.
static func find(network: NetworkSystem) -> Dictionary[int, bool]:
	var core: Building = network.get_core()
	if core == null:
		return {}
	# Arbre des plus courts chemins : bâtiment -> câble qui y mène, du plus proche au plus lointain.
	var arrivals: Dictionary[int, NetworkLink] = {core.id: null}
	var depths: Dictionary[int, int] = {core.id: 0}
	var order: Array[Building] = [core]
	var spare_links: Dictionary[NetworkLink, bool] = {}
	var next: int = 0
	while next < order.size():
		var building: Building = order[next]
		next += 1
		for link: NetworkLink in network.get_links(building):
			var other: Building = link.get_other(building)
			if link.state == NetworkLink.CUT or link == arrivals[building.id]:
				continue
			if arrivals.has(other.id):
				if arrivals[other.id] != link:
					spare_links[link] = true
				continue
			arrivals[other.id] = link
			depths[other.id] = depths[building.id] + 1
			order.append(other)
	# Un câble hors de l'arbre ferme une boucle : tous les câbles de cette boucle ont un remplaçant.
	var doubled: Dictionary[int, bool] = {}
	for link: NetworkLink in spare_links:
		var a: Building = link.from
		var b: Building = link.to
		while a != b:
			if depths[a.id] < depths[b.id]:
				var deeper: Building = b
				b = a
				a = deeper
			doubled[a.id] = true
			a = arrivals[a.id].get_other(a)
	var sheltered: Dictionary[int, bool] = {core.id: true}
	for building: Building in order.slice(1):
		if doubled.has(building.id) and sheltered.has(arrivals[building.id].get_other(building).id):
			sheltered[building.id] = true
	return sheltered
