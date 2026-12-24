extends Node
## Lance tous les tests de la simulation, sans affichage :
##   godot --headless --path . res://tests/run_tests.tscn
## Un seul fichier : ajouter « -- test_save.gd » à la fin.
## Chaque fichier tests/test_*.gd étend TestCase ; chaque méthode test_* est un test.
## Code de sortie : 0 si tout passe, 1 sinon.

const TEST_DIR: String = "res://tests"


func _ready() -> void:
	var total: int = 0
	var failed: int = 0
	var chosen: PackedStringArray = OS.get_cmdline_user_args()
	for file: String in DirAccess.get_files_at(TEST_DIR):
		if not chosen.is_empty() and not file in chosen:
			continue
		if not (file.begins_with("test_") and file.ends_with(".gd")) or file == "test_case.gd":
			continue
		var script: GDScript = load(TEST_DIR.path_join(file)) as GDScript
		if script == null or not script.can_instantiate():
			total += 1
			failed += 1
			print("ECHEC  %s : le script ne compile pas" % file)
			continue
		for method: Dictionary in script.get_script_method_list():
			var method_name: String = method["name"]
			if not method_name.begins_with("test_"):
				continue
			var test: TestCase = script.new()
			test.call(method_name)
			if test.checks == 0:
				test.failures.append("aucune vérification exécutée")
			total += 1
			if test.failures.is_empty():
				print("ok     %s > %s" % [file, method_name])
			else:
				failed += 1
				print("ECHEC  %s > %s : %s" % [file, method_name, " ; ".join(test.failures)])
	print("%d tests, %d échec(s)" % [total, failed])
	get_tree().quit(0 if total > 0 and failed == 0 else 1)
