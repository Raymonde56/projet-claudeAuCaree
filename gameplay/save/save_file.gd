class_name SaveFile
extends RefCounted
## Lecture et écriture d'une partie sur le disque, en JSON versionné.
##
## Le fichier est écrit à côté puis renommé, et le précédent est gardé : une coupure de courant pendant
## l'écriture ne fait jamais perdre la partie.

const VERSION: int = 1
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
	if found.is_empty() and int(values["version"]) != VERSION:
		found.append("%s vient d'une autre version du jeu" % path.get_file())
	if found.is_empty():
		JsonFile.check(values, schema, path.get_file(), found)
	errors.append_array(found)
	return values if found.is_empty() else {}


static func remove(path: String = DEFAULT_PATH) -> void:
	for file: String in [path, path + BACKUP_SUFFIX, path + TEMP_SUFFIX]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
