class_name MapUpgrade
extends RefCounted
## Parties d'avant la version 22 : les villages touchaient l'usine. La carrière et la route sont venues entre les deux.
##
## L'usine reste telle quelle. Ce qui était construit dehors est remboursé en entier, et le chapitre reprend à son
## début ; un chapitre déjà fini le reste. Travaille sur un contenu déjà contrôlé.

## Usine sur les anciennes cartes. Rien n'y a bougé.
const FACTORY_AREA: Rect2i = Rect2i(0, 0, 24, 14)
## Nombre d'objectifs de chaque chapitre dans la version 21.
const OLD_COUNTS: Dictionary[int, int] = {1: 8, 2: 13, 3: 13, 4: 14, 5: 14, 6: 9}
## Le premier chapitre a perdu son dernier objectif au profit de quatre autres.
const FIRST_CHAPTER_COUNT: float = 11.0
const CALM_MILITIA: Dictionary = {"phase": "watch", "progress": 0.0, "warning_left": 0.0, "squad": [], "pylons": []}

## Marque laissée dans le contenu lu, jamais dans un fichier : la carte de cette partie a changé.
const CHANGED: String = "map_changed"


static func apply(values: Dictionary) -> void:
	var chapter: int = int(values["chapter"])
	var is_finished: bool = int(values["story"]["objective"]) >= OLD_COUNTS.get(chapter, 0)
	if chapter == 1:
		# Même usine, mêmes premiers objectifs : la partie continue où elle en était.
		if is_finished:
			values["story"]["objective"] = FIRST_CHAPTER_COUNT
		return
	values[CHANGED] = true
	_keep_factory(values)
	_calm_people(values)
	if not is_finished:
		_restart_chapter(values)


## Libère des cellules où la carte pose maintenant ses propres bâtiments. Ce qui s'y trouvait est remboursé.
static func clear_cells(values: Dictionary, cells: Array[Vector2i]) -> void:
	var is_taken: Callable = func(entry: Dictionary) -> bool: return JsonFile.to_cell(entry["cell"]) in cells
	if not values["factory"]["buildings"].any(is_taken):
		return
	_keep_buildings(values, func(cell: Vector2i) -> bool: return not cell in cells)
	# Quelqu'un visait peut-être ce qui vient de disparaître.
	values["sabotage"]["saboteurs"] = []
	values["militia"].merge(CALM_MILITIA, true)


static func _keep_factory(values: Dictionary) -> void:
	_keep_buildings(values, FACTORY_AREA.has_point)
	values["network"]["core_enabled"] = true


# Ne garde que les bâtiments des cellules pour lesquelles `is_kept` répond vrai, et ce qui les relie.
static func _keep_buildings(values: Dictionary, is_kept: Callable) -> void:
	var catalog: FactoryCatalog = FactoryCatalog.load_from_file()
	var factory: Dictionary = values["factory"]
	var kept: Dictionary[int, bool] = {}
	var buildings: Array = []
	for entry: Dictionary in factory["buildings"]:
		if is_kept.call(JsonFile.to_cell(entry["cell"])):
			kept[int(entry["id"])] = true
			buildings.append(entry)
			continue
		var type: BuildingType = catalog.types.get(StringName(entry["type"]))
		if type != null and type.buildable:
			factory["credits"] += type.cost
			if type.kind == BuildingType.Kind.MACHINE:
				factory["credits"] += catalog.operator_costs.get(StringName(entry["operator"]), 0)
	factory["buildings"] = buildings
	factory["items"] = factory["items"].filter(func(item: Dictionary) -> bool: return kept.has(int(item["conveyor"])))
	factory["accounts"]["appetites"] = factory["accounts"]["appetites"].filter(
			func(entry: Dictionary) -> bool: return kept.has(int(entry["point"])))
	values["network"]["links"] = values["network"]["links"].filter(
			func(link: Dictionary) -> bool: return kept.has(int(link["from"])) and kept.has(int(link["to"])))
	values["network"]["was_online"] = values["network"]["was_online"].filter(func(id: float) -> bool: return kept.has(int(id)))
	values["logic"]["sources"] = values["logic"]["sources"].filter(func(source: Dictionary) -> bool: return kept.has(int(source["id"])))
	values["logic"]["wires"] = values["logic"]["wires"].filter(
			func(wire: Dictionary) -> bool: return kept.has(int(wire["gate"])) and kept.has(int(wire["source"])))


# Personne n'est en route sur une carte qui vient de changer. Ce que les habitants savent de l'usine reste.
static func _calm_people(values: Dictionary) -> void:
	values["village"]["houses"] = []
	values["sabotage"]["saboteurs"] = []
	values["sabotage"]["progress"] = 0.0
	values["infiltration"]["technicians"] = []
	values["infiltration"]["progress"] = 0.0
	values["infiltration"]["core_down_left"] = 0.0
	values["blackout"].merge({"phase": 0.0, "district": "", "time_left": 0.0, "dark": false}, true)
	# Les ouvriers de dehors sont partis avec leurs machines : l'accord est à refaire, sans être rompu.
	values["union"].merge({"phase": "calm", "time_left": 0.0, "is_signed": false, "grace_left": 0.0}, true)
	values["inspection"].merge({"phase": "rest", "time_left": InspectionSystem.EMPTY_SAVE["time_left"], "criterion": "", "is_forged": false}, true)
	values["militia"].merge(CALM_MILITIA, true)
	values["offensive"].merge({"phase": "idle", "warning_left": 0.0, "breached": false}, true)


static func _restart_chapter(values: Dictionary) -> void:
	var story: Dictionary = values["story"]
	story["objective"] = 0.0
	story["delivered_before"] = values["factory"]["delivered"].duplicate()
	story["shared_before"] = values["factory"]["shared"].duplicate()
	story["orders_before"] = values["orders"]["kept"]
	story["held_seconds"] = 0.0
	story["decision"] = ""
	values["offensive"]["repelled"] = 0.0
	values["stats"] = ProductionStats.EMPTY_SAVE.duplicate(true)
