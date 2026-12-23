class_name JsonFile
extends RefCounted
## Lecture et contrôle d'un fichier de réglages JSON dont la racine est un objet.
##
## Un schéma décrit les clés obligatoires : clé -> type attendu (TYPE_FLOAT pour tout nombre),
## CELL, ou un sous-schéma. La clé ANY s'applique à toutes les entrées d'un objet ou d'une liste.

const ANY: String = "*"
## Liste de deux nombres : une cellule ou une taille.
const CELL: String = "cell"


## Renvoie le contenu du fichier, ou un dictionnaire vide en ajoutant les raisons à `errors`.
static func load_dictionary(path: String, schema: Dictionary, errors: Array[String]) -> Dictionary:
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
	var count: int = errors.size()
	check(json.data, schema, path.get_file(), errors)
	return json.data if errors.size() == count else {}


## Compare une valeur à un schéma et ajoute chaque problème à `errors`.
static func check(value: Variant, expected: Variant, label: String, errors: Array[String]) -> void:
	if expected is String:
		if not value is Array or value.size() != 2 or not value.all(func(part: Variant) -> bool: return part is float):
			errors.append("%s doit être une liste de deux nombres" % label)
	elif expected is int:
		if typeof(value) != expected:
			errors.append("%s est absent ou n'a pas le bon type" % label)
	elif expected.has(ANY):
		_check_entries(value, expected[ANY], label, errors)
	elif not value is Dictionary:
		errors.append("%s est absent ou n'est pas un objet" % label)
	else:
		for key: String in expected:
			check(value.get(key), expected[key], "%s > %s" % [label, key], errors)


static func _check_entries(value: Variant, expected: Variant, label: String, errors: Array[String]) -> void:
	if value is Dictionary:
		for key: String in value:
			check(value[key], expected, "%s > %s" % [label, key], errors)
	elif value is Array:
		for i: int in value.size():
			check(value[i], expected, "%s > %d" % [label, i], errors)
	else:
		errors.append("%s est absent ou n'est pas une liste" % label)


static func to_cell(value: Array) -> Vector2i:
	return Vector2i(int(value[0]), int(value[1]))
