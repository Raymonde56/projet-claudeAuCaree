class_name SaveFile
extends RefCounted
## Lecture et écriture d'une partie sur le disque, en JSON versionné.
##
## Le fichier est écrit à côté puis renommé, et le précédent est gardé : une coupure de courant pendant
## l'écriture ne fait jamais perdre la partie.

const VERSION: int = 24
const DEFAULT_PATH: String = "user://partie.json"
const FREE_PATH: String = "user://partie_libre.json"
const DEMO_PATH: String = "user://partie_demo.json"
const DEMO_FREE_PATH: String = "user://partie_demo_libre.json"
const BACKUP_SUFFIX: String = ".ancienne"
const TEMP_SUFFIX: String = ".tmp"
## Copie gardée d'une partie commencée avant les camions, telle qu'elle était. Le jeu ne l'efface jamais.
const OLD_MAPS_SUFFIX: String = ".avant_camions"
## Première version où la carrière et la route séparent l'usine des villages.
const TRUCKS_VERSION: int = 22
# Objectifs ajoutés par la version 6 : chapitre -> leur rang dans la nouvelle liste, du premier au dernier.
const ADDED_OBJECTIVES: Dictionary[int, Array] = {2: [5, 8], 3: [4, 7], 4: [4, 7], 5: [1]}
# Objectifs ajoutés par la version 13, même forme : dix moteurs, cinq bras.
const ARM_OBJECTIVES: Dictionary[int, Array] = {4: [4], 5: [3]}
# Objectifs ajoutés par la version 16, même forme : les trois étapes du château d'eau.
const WORKS_OBJECTIVES: Dictionary[int, Array] = {2: [6, 8, 11]}
# Objectifs ajoutés par la version 18, même forme : les trois étapes de l'école, et la seconde ligne de relais.
const SCHOOL_OBJECTIVES: Dictionary[int, Array] = {3: [5, 7, 9, 11]}
# Objectifs ajoutés par la version 19, même forme : les trois étapes de la halle, et la seconde ligne vers la centrale.
const TURBINE_OBJECTIVES: Dictionary[int, Array] = {4: [5, 8, 10, 12]}
# Objectifs ajoutés par la version 20, même forme : les trois étapes de l'hôpital, et les pylônes abrités.
const HOSPITAL_OBJECTIVES: Dictionary[int, Array] = {5: [4, 6, 9, 12]}
# Objectifs ajoutés par la version 21, même forme : les trois étapes du refuge.
const REFUGE_OBJECTIVES: Dictionary[int, Array] = {6: [1, 3, 5]}
# Objectif ajouté par la version 23, même forme : les barrages sur la route.
const ROAD_OBJECTIVES: Dictionary[int, Array] = {5: [5]}
# Avant la version 14, les commandes étaient comptées depuis le début de la partie : total que demandait déjà le
# chapitre précédent.
const ORDERS_BEFORE: Dictionary[int, float] = {3: 2.0, 4: 5.0, 5: 7.0, 6: 9.0}
## Chapitre ajouté par la version 10 : les suivants ont changé de numéro.
const ENGINEERS_CHAPTER: float = 4.0
## Chapitre ajouté par la version 24, de même.
const GLASS_CHAPTER: float = 5.0
const GLASS_ZONE: String = "res://data/zone_glass.json"
const GLASS_DISTRICTS: Array[StringName] = [&"glass_north", &"glass_south"]
const VERSION_SCHEMA: Dictionary = {"version": TYPE_FLOAT}


static func exists(path: String = DEFAULT_PATH) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + BACKUP_SUFFIX)


static func write(values: Dictionary, path: String = DEFAULT_PATH) -> bool:
	var content: Dictionary = values.duplicate()
	content["version"] = VERSION
	var file: FileAccess = FileAccess.open(path + TEMP_SUFFIX, FileAccess.WRITE)
	if file == null:
		return false
	var written: bool = file.store_string(JSON.stringify(content, "", false, true))
	file.close()
	if not written:
		return false
	if FileAccess.file_exists(path):
		DirAccess.rename_absolute(path, path + BACKUP_SUFFIX)
	return DirAccess.rename_absolute(path + TEMP_SUFFIX, path) == OK


## Contenu du fichier, ou un dictionnaire vide en ajoutant les raisons à `errors`.
static func read(path: String, schema: Dictionary, errors: Array[String]) -> Dictionary:
	var found: Array[String] = []
	var values: Dictionary = JsonFile.load_dictionary(path, VERSION_SCHEMA, found)
	if found.is_empty() and not int(values["version"]) in range(1, VERSION + 1):
		found.append("%s vient d'une autre version du jeu" % path.get_file())
	if found.is_empty():
		_upgrade(values)
	var is_before_trucks: bool = found.is_empty() and int(values["version"]) < TRUCKS_VERSION and not values.has("map")
	if found.is_empty():
		JsonFile.check(values, schema, path.get_file(), found)
	# Les cartes de l'histoire ont changé. Le mode libre a gardé les siennes.
	if found.is_empty() and is_before_trucks and values.has("chapter"):
		if not FileAccess.file_exists(path + OLD_MAPS_SUFFIX):
			DirAccess.copy_absolute(path, path + OLD_MAPS_SUFFIX)
		MapUpgrade.apply(values)
	# Version 23 : barrages, avec leur objectif. Après MapUpgrade, qui compte les objectifs de la version 21.
	if found.is_empty() and int(values["version"]) < 23:
		_skip_objectives(values, ROAD_OBJECTIVES)
	# Version 24 : village des verriers, un chapitre de plus avant la ville. Une partie déjà en ville y reste, avec le
	# village en plus. En dernier : tout ce qui précède compte les chapitres comme avant.
	if found.is_empty() and int(values["version"]) < 24 and values.has("chapter") and values["chapter"] >= GLASS_CHAPTER:
		MapUpgrade.clear_cells(values, list_glass_cells())
		values["chapter"] += 1.0
	errors.append_array(found)
	return values if found.is_empty() else {}


# Complète une partie enregistrée par une version plus ancienne du jeu.
static func _upgrade(values: Dictionary) -> void:
	# Version 2 : chapitres et villages.
	if int(values["version"]) < 2:
		values["chapter"] = 1.0
		values["village"] = {"houses": [], "outages": 0.0}
		if values.get("factory") is Dictionary:
			values["factory"]["shared"] = {}
	# Version 3 : syndicat.
	if int(values["version"]) < 3:
		values["union"] = UnionSystem.EMPTY_SAVE.duplicate()
	# Version 4 : milice, et livraisons comptées depuis le début du chapitre.
	if int(values["version"]) < 4:
		values["militia"] = MilitiaSystem.EMPTY_SAVE.duplicate(true)
		if values.get("story") is Dictionary:
			values["story"]["delivered_before"] = {}
			values["story"]["shared_before"] = {}
		if values.get("village") is Dictionary:
			values["village"]["goodwill"] = 0.0
	# Version 5 : offensive et choix de la fin.
	if int(values["version"]) < 5:
		values["offensive"] = OffensiveSystem.EMPTY_SAVE.duplicate()
		if values.get("story") is Dictionary:
			values["story"]["decision"] = ""
		if values.get("militia") is Dictionary:
			for man: Dictionary in values["militia"]["squad"]:
				man["is_outsider"] = false
				man["aims_core"] = false
	# Version 6 : commandes et améliorations, avec leurs objectifs. Celui en cours ne change pas.
	if int(values["version"]) < 6:
		values["orders"] = OrderSystem.EMPTY_SAVE.duplicate()
		values["upgrades"] = UpgradeSystem.EMPTY_SAVE.duplicate(true)
		_skip_objectives(values, ADDED_OBJECTIVES)
	# Version 7 : mesures de production et défis.
	if int(values["version"]) < 7:
		values["stats"] = ProductionStats.EMPTY_SAVE.duplicate(true)
		values["challenges"] = ChallengeSystem.EMPTY_SAVE.duplicate(true)
		if values.get("factory") is Dictionary:
			values["factory"]["produced"] = {}
	# Version 8 : commandes d'affilée, vagues plus petites après un échec.
	if int(values["version"]) < 8:
		if values.get("orders") is Dictionary:
			values["orders"]["streak"] = 0.0
		if values.get("offensive") is Dictionary:
			values["offensive"]["failures"] = 0.0
	# Version 9 : aiguillages. Deux tapis ne se rejoignent plus sans fusionneur.
	if int(values["version"]) < 9 and values.get("factory") is Dictionary:
		JunctionUpgrade.apply(values["factory"])
	# Version 10 : ingénieurs du barrage, un chapitre de plus avant la ville. Une partie déjà en ville y reste.
	if int(values["version"]) < 10:
		values["inspection"] = InspectionSystem.EMPTY_SAVE.duplicate()
		if values.get("chapter") is float and values["chapter"] >= ENGINEERS_CHAPTER:
			values["chapter"] += 1.0
	# Version 11 : moment où chaque objectif a été atteint. Inconnu pour ceux d'avant.
	if int(values["version"]) < 11 and values.get("story") is Dictionary:
		values["story"]["completed_ticks"] = {}
	# Version 12 : défis du mode libre.
	if int(values["version"]) < 12 and values.has("map"):
		values["challenges"] = ChallengeSystem.EMPTY_SAVE.duplicate(true)
	# Version 13 : fil, moteurs et bras, avec leurs objectifs.
	if int(values["version"]) < 13:
		_skip_objectives(values, ARM_OBJECTIVES)
	# Version 14 : demande limitée, salaires, débits à tenir et commandes comptées par chapitre.
	if int(values["version"]) < 14:
		_add_accounts(values)
	# Version 15 : lignes de camions, en mode libre.
	if int(values["version"]) < 15 and values.has("map"):
		values["transport"] = TransportSystem.EMPTY_SAVE.duplicate(true)
	# Version 16 : grand chantier du village, avec ses objectifs.
	if int(values["version"]) < 16 and not values.has("map"):
		values["works"] = WorksSystem.EMPTY_SAVE.duplicate(true)
		_skip_objectives(values, WORKS_OBJECTIVES)
	# Version 17 : réponses aux questions posées en cours de chapitre.
	if int(values["version"]) < 17 and values.get("story") is Dictionary:
		values["story"]["answers"] = {}
	# Version 18 : école d'apprentissage de la cité, avec ses objectifs.
	if int(values["version"]) < 18:
		_skip_objectives(values, SCHOOL_OBJECTIVES)
	# Version 19 : halle des turbines du barrage, avec ses objectifs.
	if int(values["version"]) < 19:
		_skip_objectives(values, TURBINE_OBJECTIVES)
	# Version 20 : hôpital de la ville, avec ses objectifs.
	if int(values["version"]) < 20:
		_skip_objectives(values, HOSPITAL_OBJECTIVES)
	# Version 21 : refuge du dernier chapitre, avec ses objectifs.
	if int(values["version"]) < 21:
		_skip_objectives(values, REFUGE_OBJECTIVES)


## Où se dressent les bâtiments du village des verriers. Une ancienne partie a pu y faire passer une ligne de relais.
static func list_glass_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var zone: Zone = Zone.load_from_file(GLASS_ZONE)
	for entry: Dictionary in zone.buildings:
		if zone.districts.any(func(district: District) -> bool: return district.id in GLASS_DISTRICTS and district.contains(entry["cell"])):
			cells.append(entry["cell"])
	return cells


static func _add_accounts(values: Dictionary) -> void:
	if values.get("factory") is Dictionary:
		values["factory"]["accounts"] = FactoryAccounts.EMPTY_SAVE.duplicate(true)
	if values.get("mistrust") is Dictionary:
		values["mistrust"]["goods_calm"] = MistrustSystem.GOODS_CALM_RESERVE
	if values.get("story") is Dictionary and values.get("orders") is Dictionary and values.get("chapter") is float:
		values["story"]["held_seconds"] = 0.0
		values["story"]["orders_before"] = minf(ORDERS_BEFORE.get(int(values["chapter"]), 0.0), values["orders"].get("kept", 0.0))


# Garde l'objectif en cours quand d'autres se glissent avant lui dans son chapitre.
static func _skip_objectives(values: Dictionary, added: Dictionary[int, Array]) -> void:
	if not values.get("story") is Dictionary or not values.get("chapter") is float:
		return
	for rank: int in added.get(int(values["chapter"]), []):
		if values["story"].get("objective", 0.0) >= rank:
			values["story"]["objective"] += 1.0


static func remove(path: String = DEFAULT_PATH) -> void:
	for file: String in [path, path + BACKUP_SUFFIX, path + TEMP_SUFFIX]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
