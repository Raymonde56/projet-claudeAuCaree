class_name JunctionUpgrade
extends RefCounted
## Parties d'avant la version 9 : deux tapis se rejoignaient sans fusionneur. Chaque croisement en reçoit un, sans frais.
## Travaille sur le contenu brut du fichier, pas encore contrôlé : tout ce qui surprend est laissé tel quel.

const BELT: String = "conveyor"
const GATE: String = "gate"
const DOUBLE: String = "merger_2"
const TRIPLE: String = "merger_3"
## Bâtiments de l'époque qui déposent des items devant eux.
const SOURCES: Array[String] = [BELT, GATE, "extractor", "smelter", "drill", "assembler", "workshop"]


static func apply(factory: Dictionary) -> void:
	var by_cell: Dictionary[Vector2i, Dictionary] = {}
	for entry: Variant in factory.get("buildings", []):
		if not entry is Dictionary or not entry.get("cell") is Array or not entry.get("rotation") is float or entry["cell"].size() != 2:
			return
		entry["next_exit"] = 0.0
		entry["sort_rules"] = {}
		by_cell[JsonFile.to_cell(entry["cell"])] = entry
	# Côtés d'entrée, par numéro du tapis remplacé. Tout est lu avant de changer le moindre type.
	var entries: Dictionary[int, Array] = {}
	for cell: Vector2i in by_cell:
		if by_cell[cell].get("type") != BELT:
			continue
		var sides: Array[int] = _find_sides(by_cell, cell, [BELT, GATE])
		if sides.size() > 1:
			entries[int(by_cell[cell].get("id", 0.0))] = _find_sides(by_cell, cell, SOURCES)
	for entry: Dictionary in by_cell.values():
		var sides: Array = entries.get(int(entry.get("id", 0.0)), [])
		if not sides.is_empty():
			entry["type"] = TRIPLE if Building.BACK in sides else DOUBLE
	for item: Variant in factory.get("items", []):
		if not item is Dictionary or not item.get("conveyor") is float:
			return
		item["entry"] = float(entries.get(int(item["conveyor"]), [Building.BACK])[0])
		item["exit"] = float(Building.FRONT)


# Côtés d'une cellule où un voisin de l'un de ces types dépose ses items.
static func _find_sides(by_cell: Dictionary[Vector2i, Dictionary], cell: Vector2i, types: Array[String]) -> Array[int]:
	var sides: Array[int] = []
	for side: int in [Building.LEFT, Building.RIGHT, Building.BACK]:
		var toward: Vector2i = Building.DIRECTIONS[posmod(int(by_cell[cell]["rotation"]) + side, Building.DIRECTIONS.size())]
		var neighbour: Dictionary = by_cell.get(cell + toward, {})
		if not neighbour.get("type", "") in types:
			continue
		var steps: int = posmod(int(neighbour["rotation"]), Building.DIRECTIONS.size())
		var outputs: Array[Vector2i] = [Building.DIRECTIONS[steps]]
		if neighbour["type"] == GATE:
			outputs.append(Building.DIRECTIONS[(steps + 1) % Building.DIRECTIONS.size()])
		if -toward in outputs:
			sides.append(side)
	return sides
