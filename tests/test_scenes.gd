extends TestCase
## La salle grise relie toutes les vues : un appel qui ne correspond plus l'empêche de démarrer.

const GAME_SCENES: Array[String] = ["res://gameplay/proto/prototype.tscn", "res://gameplay/proto/proto_title.tscn"]


func test_main_scene_is_checked() -> void:
	check(ProjectSettings.get_setting("application/run/main_scene") in GAME_SCENES, "scène principale absente de la liste")


func test_scene_scripts_compile() -> void:
	for path: String in GAME_SCENES:
		var scene: PackedScene = load(path) as PackedScene
		check(scene != null, "%s introuvable" % path)
		if scene == null:
			continue
		var script: GDScript = _get_root_script(scene.get_state())
		check(script != null and script.can_instantiate(), "le script de %s ne compile pas" % path)


func _get_root_script(state: SceneState) -> GDScript:
	for i: int in state.get_node_property_count(0):
		if state.get_node_property_name(0, i) == &"script":
			return state.get_node_property_value(0, i) as GDScript
	return null
