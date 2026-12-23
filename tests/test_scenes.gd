extends TestCase
## La salle grise relie toutes les vues : un appel qui ne correspond plus l'empêche de démarrer.


func test_main_scene_script_compiles() -> void:
	var scene: PackedScene = load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	check(scene != null, "scène principale introuvable")
	if scene == null:
		return
	var script: GDScript = scene.get_state().get_node_property_value(0, 0) as GDScript
	check(script != null and script.can_instantiate(), "le script de la scène principale ne compile pas")
