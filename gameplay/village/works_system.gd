class_name WorksSystem
extends SimulationSystem
## Grands chantiers des habitants, payés en marchandises : ce qui y part n'est pas vendu.
##
## Un chantier n'accepte que ce que son étape demande encore. Chaque étape finie rassure. Une fois en service, l'ouvrage
## change la vie des maisons : elles calment davantage, et leurs pannes sont reprochées plus fort.

const DEFAULT_PATH: String = "res://data/works.json"
const SCHEMA: Dictionary = {
	"stage_mistrust": TYPE_FLOAT,
	"works": {JsonFile.ANY: {
		"id": TYPE_STRING, "stages": {JsonFile.ANY: {JsonFile.ANY: TYPE_FLOAT}},
		"calm_share": TYPE_FLOAT, "outage_share": TYPE_FLOAT,
	}},
}
const SAVE_SCHEMA: Dictionary = {
	"works": {JsonFile.ANY: {"id": TYPE_STRING, "stage": TYPE_FLOAT, "used": {JsonFile.ANY: TYPE_FLOAT}}},
}
## Contenu d'une sauvegarde faite avant l'arrivée des chantiers.
const EMPTY_SAVE: Dictionary = {"works": []}

## Un ouvrage présent sur la carte.
class Work:
	var site: Building
	## Une étape : ressource -> quantité demandée.
	var stages: Array[Dictionary] = []
	## Étapes finies.
	var stage: int = 0
	var calm_share: float
	var outage_share: float

	func is_finished() -> bool:
		return stage >= stages.size()

	## Ce que l'étape en cours demande : ressource -> quantité. Vide une fois l'ouvrage fini.
	func get_needs() -> Dictionary:
		return {} if is_finished() else stages[stage]

	func get_used(item: StringName) -> int:
		return get_needs().get(item, 0) - site.needs.get(item, 0)

	## Avancement de l'étape en cours, de 0 à 1.
	func get_stage_share() -> float:
		var total: float = 0.0
		var used: float = 0.0
		for item: StringName in get_needs():
			total += get_needs()[item]
			used += get_used(item)
		return 1.0 if total == 0.0 else used / total


var works: Dictionary[StringName, Work] = {}
var errors: Array[String] = []

var _mistrust: MistrustSystem
var _village: VillageSystem
var _stage_mistrust: float


func _init(factory: FactorySystem, mistrust: MistrustSystem, village: VillageSystem, path: String = DEFAULT_PATH) -> void:
	_mistrust = mistrust
	_village = village
	var values: Dictionary = JsonFile.load_dictionary(path, SCHEMA, errors)
	if not errors.is_empty():
		return
	_stage_mistrust = values["stage_mistrust"]
	for entry: Dictionary in values["works"]:
		_read_work(entry, factory)
	factory.item_used.connect(_on_item_used)


## Étapes finies d'un ouvrage. Zéro s'il n'est pas sur la carte.
func count_stages(id: StringName) -> int:
	return works[id].stage if works.has(id) else 0


func _read_work(entry: Dictionary, factory: FactorySystem) -> void:
	var work: Work = Work.new()
	for source: Dictionary in entry["stages"]:
		var stage: Dictionary[StringName, int] = {}
		for item: String in source:
			if not factory.catalog.prices.has(StringName(item)) or source[item] < 1.0:
				errors.append("works.json > %s : quantité impossible pour « %s »" % [entry["id"], item])
			stage[StringName(item)] = int(source[item])
		if stage.is_empty():
			errors.append("works.json > %s : une étape ne demande rien" % entry["id"])
		work.stages.append(stage)
	work.calm_share = entry["calm_share"]
	work.outage_share = entry["outage_share"]
	for building: Building in factory.buildings.values():
		if building.type.id == StringName(entry["id"]):
			work.site = building
	if work.site != null:
		works[StringName(entry["id"])] = work
		_open_stage(work)


func _open_stage(work: Work) -> void:
	work.site.needs.assign(work.get_needs())


func _on_item_used(site: Building, _item: StringName) -> void:
	var work: Work = works.get(site.type.id)
	if work == null or work.site.needs.values().any(func(left: int) -> bool: return left > 0):
		return
	work.stage += 1
	_open_stage(work)
	_mistrust.add(_stage_mistrust)
	_apply_effects()
	Events.work_stage_finished.emit(site.id, work.stage, work.is_finished())


func _apply_effects() -> void:
	_village.calm_share = 1.0
	_village.outage_share = 1.0
	for work: Work in works.values():
		if work.is_finished():
			_village.calm_share *= work.calm_share
			_village.outage_share *= work.outage_share


# --- Sauvegarde ---

func save_state() -> Dictionary:
	var saved: Array[Dictionary] = []
	for id: StringName in works:
		var used: Dictionary[StringName, int] = {}
		for item: StringName in works[id].get_needs():
			used[item] = works[id].get_used(item)
		saved.append({"id": id, "stage": works[id].stage, "used": used})
	return {"works": saved}


func load_state(values: Dictionary, load_errors: Array[String]) -> void:
	for entry: Dictionary in values["works"]:
		var work: Work = works.get(StringName(entry["id"]))
		if work == null or int(entry["stage"]) < 0 or int(entry["stage"]) > work.stages.size():
			load_errors.append("chantier impossible : %s" % entry["id"])
			return
		work.stage = int(entry["stage"])
		_open_stage(work)
		for item: String in entry["used"]:
			# Une étape reste ouverte tant qu'il lui manque un objet : le dernier livré la ferme.
			var needed: int = work.get_needs().get(StringName(item), 0)
			if needed > 0:
				work.site.needs[StringName(item)] = clampi(needed - int(entry["used"][item]), 0, needed)
		if not work.is_finished() and not work.site.needs.values().any(func(left: int) -> bool: return left > 0):
			work.stage += 1
			_open_stage(work)
	_apply_effects()
