extends TestCase
## La salle grise relie toutes les vues : un appel qui ne correspond plus l'empêche de démarrer.

const GAME_SCENES: Array[String] = ["res://gameplay/proto/prototype.tscn", "res://gameplay/proto/proto_title.tscn",
		"res://gameplay/proto/proto_chapter.tscn"]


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


# Une fusion peut donner le même numéro à deux ressources : un nœud reçoit alors le script d'un autre.
func test_resource_ids_are_unique() -> void:
	var pattern: RegEx = RegEx.create_from_string("\\[ext_resource[^\\n]* id=\"([^\"]+)\"\\]")
	for path: String in GAME_SCENES:
		var seen: Dictionary[String, bool] = {}
		for found: RegExMatch in pattern.search_all(FileAccess.get_file_as_string(path)):
			check(not seen.has(found.get_string(1)), "%s : numéro %s utilisé deux fois" % [path, found.get_string(1)])
			seen[found.get_string(1)] = true
		check(not seen.is_empty(), "%s ne contient aucune ressource" % path)
