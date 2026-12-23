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
