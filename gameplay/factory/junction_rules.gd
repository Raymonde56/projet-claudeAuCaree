class_name JunctionRules
extends RefCounted
## Règles des fusionneurs, répartiteurs et trieurs : par où un item entre, et par où il sort.
##
## La sortie est choisie à l'entrée et ne change plus, sinon l'item sauterait d'une courbe à l'autre à l'écran.
## Un répartiteur ne prend donc un item que si la sortie choisie a la place de le garder, même si elle se bouche.

## Règles d'un côté trié, en plus d'une ressource : tout ce qu'aucun autre côté ne demande, ou rien.
const REST: StringName = &"sort_rest"
const CLOSED: StringName = &"sort_closed"
const NO_SIDE: int = -1
## Répartiteurs qui se suivent : au-delà, on suppose qu'il reste de la place. Évite aussi de tourner en rond.
const MAX_DEPTH: int = 3


## Vrai si cette entrée laisse passer la ressource.
static func allows_entry(junction: Building, item: StringName, side: int) -> bool:
	return not junction.type.sorts_inputs or side in _get_sides_for(junction, item)


## Sorties que la ressource a le droit de prendre, raccordées ou non.
static func get_allowed_exits(junction: Building, item: StringName) -> Array[int]:
	return _get_sides_for(junction, item) if junction.type.sorts_outputs else junction.type.output_sides


## Sortie du prochain item, à tour de rôle, ou NO_SIDE s'il doit attendre devant la pièce.
## `coming` : items déjà en route vers cette pièce.
static func choose_exit(junction: Building, item: StringName, catalog: FactoryCatalog, coming: int = 0, depth: int = 0) -> int:
	var sides: Array[int] = junction.type.output_sides
	# Un fusionneur se remplit même sans suite, comme un tapis.
	if sides.size() == 1:
		return sides[0]
	var allowed: Array[int] = get_allowed_exits(junction, item)
	for offset: int in sides.size():
		var side: int = sides[(junction.next_exit + offset) % sides.size()]
		if side in allowed and junction.exits.has(side) \
				and has_room(junction.exits[side], junction, item, junction.count_leaving(side) + coming, catalog, depth):
			return side
	return NO_SIDE


## Vrai si `target` peut garder un item de plus venu de `from`, une fois arrivés les `coming` déjà en route.
static func has_room(target: Building, from: Building, item: StringName, coming: int, catalog: FactoryCatalog, depth: int = 0) -> bool:
	if target.is_broken():
		return false
	match target.type.kind:
		BuildingType.Kind.DELIVERY:
			return catalog.prices.has(item)
		BuildingType.Kind.SITE:
			return target.needs.get(item, 0) > coming
		BuildingType.Kind.MACHINE:
			return target.stock_in.get(item, 0) + coming < target.get_stock_limit(item)
		BuildingType.Kind.DOCK:
			return target.get_stored() + coming < target.type.capacity
		BuildingType.Kind.GATE:
			if not target.is_gate_ready():
				return false
		BuildingType.Kind.JUNCTION:
			if not allows_entry(target, item, target.get_side_of(from.cell)):
				return false
			if depth < MAX_DEPTH and choose_exit(target, item, catalog, coming, depth + 1) == NO_SIDE:
				return false
	return target.segment != null and (target.segment.items.size() + coming) * catalog.item_spacing <= target.segment.length


## Côté qui coince un trieur, ou NO_SIDE. `waiting` : côté d'entrée -> ressource qui attend devant la pièce.
static func find_jam(junction: Building, waiting: Dictionary[int, StringName], catalog: FactoryCatalog) -> int:
	for side: int in waiting:
		if not allows_entry(junction, waiting[side], side):
			return side
		if not junction.type.sorts_outputs or choose_exit(junction, waiting[side], catalog) != NO_SIDE:
			continue
		var allowed: Array[int] = get_allowed_exits(junction, waiting[side])
		return side if allowed.is_empty() else allowed[0]
	return NO_SIDE


static func _get_sides_for(junction: Building, item: StringName) -> Array[int]:
	var named: Array[int] = []
	var others: Array[int] = []
	for side: int in junction.type.sorted_sides:
		if junction.sort_rules[side] == item:
			named.append(side)
		elif junction.sort_rules[side] == REST:
			others.append(side)
	return others if named.is_empty() else named
