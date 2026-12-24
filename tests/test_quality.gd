extends TestCase
## Qualité d'image : réglage automatique, portée des ombres, maillages allégés.

const FRAME: float = 1.0 / 30.0


func test_window_scale() -> void:
	var level: QualityLevel = GraphicsQuality.LEVELS[1]
	check_equal(level.get_scale(1080), 1.0, "un écran 1080p garde sa définition")
	check(absf(level.get_scale(2160) - 0.5) < 0.001, "un écran 4K est calculé à moitié")
	check_equal(GraphicsQuality.LEVELS[0].get_scale(4320), 1.0, "la qualité haute n'a pas de limite")


func test_auto_steps_down_only_when_the_image_is_slow() -> void:
	var kept: int = GraphicsQuality.choice
	GraphicsQuality.choose(GraphicsQuality.AUTO, false)
	var start: QualityLevel = GraphicsQuality.level
	_play(10.0, FRAME, 0.001)
	check_equal(GraphicsQuality.level, start, "le processeur est lent : baisser l'image ne sert à rien")
	_play(10.0, 1.0 / 60.0, 1.0 / 62.0)
	check_equal(GraphicsQuality.level, start, "60 images par seconde suffisent")
	_play(10.0, 1.0, 1.0)
	check_equal(GraphicsQuality.level, start, "un chargement n'est pas une lenteur")
	_play(5.5, FRAME, FRAME)
	check_equal(GraphicsQuality.level, GraphicsQuality.LEVELS[GraphicsQuality.LEVELS.find(start) + 1], "un cran de moins")
	_play(60.0, FRAME, FRAME)
	check_equal(GraphicsQuality.level, GraphicsQuality.LEVELS.back(), "s'arrête au dernier palier")
	GraphicsQuality._found.clear()
	GraphicsQuality.choose(kept, false)


func test_choice_loops() -> void:
	var kept: int = GraphicsQuality.choice
	var kept_path: String = PlayerOptions.path
	PlayerOptions.path = "user://test_qualite.cfg"
	GraphicsQuality.choose(GraphicsQuality.AUTO)
	for i: int in GraphicsQuality.LEVELS.size():
		GraphicsQuality.choose_next()
		check_equal(GraphicsQuality.level, GraphicsQuality.LEVELS[i], "palier %d" % i)
		check_equal(PlayerOptions.get_quality(), i, "choix retenu")
	GraphicsQuality.choose_next()
	check_equal(GraphicsQuality.choice, GraphicsQuality.AUTO, "retour à l'automatique")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PlayerOptions.path))
	PlayerOptions.path = kept_path
	GraphicsQuality.choose(kept, false)


func test_shadow_distance() -> void:
	check_equal(SceneQuality.choose_distance(INF, 30.0), 100.0, "horizon visible")
	check_equal(SceneQuality.choose_distance(35.0, 100.0), 40.0, "vue du jeu")
	check_equal(SceneQuality.choose_distance(36.5, 54.0), 54.0, "ne change pas pour un petit écart")
	var down: Transform3D = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3.UP * 20.0)
	check(absf(SceneQuality.get_far_ground(down, 45.0) - 20.0) < 0.001, "à la verticale, le sol est à la hauteur de la caméra")
	check_equal(SceneQuality.get_far_ground(Transform3D(Basis.IDENTITY, Vector3.UP), 45.0), INF, "regard à l'horizon")


func test_lods_are_lighter_and_ordered() -> void:
	var lods: FigureLods = FigureLods.get_for(&"worker")
	check_equal(lods.meshes.size(), lods.distances.size(), "une distance par maillage")
	check_equal(lods.distances[0], 0.0, "le premier sert de tout près")
	for i: int in range(1, lods.meshes.size()):
		check(lods.distances[i] > lods.distances[i - 1], "distances croissantes")
		check(lods.meshes[i].get_faces().size() < lods.meshes[i - 1].get_faces().size(), "maillages de plus en plus légers")


func test_report_line() -> void:
	var line: String = SmoothnessTest.describe("haute", PackedFloat32Array([0.02, 0.02, 0.02, 0.02]), 12.34)
	check_equal(line, "haute : 50 images/s, saccades 20.0 ms, carte graphique 12.3 ms", "ligne du bilan")


func _play(seconds: float, delta: float, render_time: float) -> void:
	for i: int in ceili(seconds / delta):
		GraphicsQuality.watch(delta, render_time)
