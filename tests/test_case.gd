class_name TestCase
extends RefCounted
## Base des tests : compte les vérifications et retient celles qui échouent.

var checks: int = 0
var failures: PackedStringArray = []


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)


func check_equal(actual: Variant, expected: Variant, label: String) -> void:
	check(actual == expected, "%s : attendu %s, obtenu %s" % [label, expected, actual])


## Rend une sauvegarde pareille à celles d'avant la version 24 : pas de village des verriers, un chapitre de moins.
func forget_glass_village(values: Dictionary) -> void:
	var cells: Array[Vector2i] = SaveFile.list_glass_cells()
	var added: Array[int] = []
	for building: Dictionary in values["factory"]["buildings"]:
		if JsonFile.to_cell(building["cell"]) in cells:
			added.append(int(building["id"]))
	var is_kept: Callable = func(entry: Dictionary) -> bool: return not int(entry["id"]) in added
	values["factory"]["buildings"] = values["factory"]["buildings"].filter(is_kept)
	values["village"]["houses"] = values["village"]["houses"].filter(is_kept)
	values["network"]["links"] = values["network"]["links"].filter(
			func(link: Dictionary) -> bool: return not int(link["from"]) in added and not int(link["to"]) in added)
	values["works"]["works"] = values["works"]["works"].filter(func(entry: Dictionary) -> bool: return entry["id"] != "glasshouse")
	values.erase("craft")
	values["chapter"] -= 1.0
