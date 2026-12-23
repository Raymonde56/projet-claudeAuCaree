class_name SaveFile
extends RefCounted
## Lecture et écriture d'une partie sur le disque, en JSON versionné.
##
## Le fichier est écrit à côté puis renommé, et le précédent est gardé : une coupure de courant pendant
## l'écriture ne fait jamais perdre la partie.

const VERSION: int = 5
const DEFAULT_PATH: String = "user://partie.json"
const BACKUP_SUFFIX: String = ".ancienne"
const TEMP_SUFFIX: String = ".tmp"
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
	if found.is_empty():
		JsonFile.check(values, schema, path.get_file(), found)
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


static func remove(path: String = DEFAULT_PATH) -> void:
	for file: String in [path, path + BACKUP_SUFFIX, path + TEMP_SUFFIX]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
