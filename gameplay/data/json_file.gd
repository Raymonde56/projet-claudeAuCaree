class_name JsonFile
extends RefCounted
## Lecture d'un fichier de réglages JSON dont la racine est un objet.


## Renvoie le contenu du fichier, ou un dictionnaire vide en ajoutant la raison à `errors`.
static func load_dictionary(path: String, errors: PackedStringArray) -> Dictionary:
	if not FileAccess.file_exists(path):
		errors.append("fichier introuvable : %s" % path)
		return {}
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		errors.append("%s, ligne %d : %s" % [path, json.get_error_line(), json.get_error_message()])
		return {}
	if not json.data is Dictionary:
		errors.append("%s doit contenir un objet JSON" % path)
		return {}
	return json.data


static func to_cell(value: Array) -> Vector2i:
	return Vector2i(int(value[0]), int(value[1]))
