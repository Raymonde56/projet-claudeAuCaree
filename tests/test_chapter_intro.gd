extends TestCase
## Cinématique d'ouverture des chapitres : trajet de caméra, enceinte et lampes, sur les vraies cartes du jeu.

const PITCH: float = 0.94
const DISTANCE: float = 24.0
const STEP: float = 0.05
## Demi-largeur d'un bâtiment, et hauteur du plus haut (mât).
const HALF: float = 0.53
const TALLEST: float = 1.9
const ROOM: float = 0.5


func _load_chapters() -> Array[Chapter]:
	var errors: Array[String] = []
	return Chapter.load_all(errors)


func _make_plan(chapters: Array[Chapter], index: int) -> ChapterPlan:
	return ChapterPlan.new(Zone.load_from_file(chapters[index - 1].zone_path), Zone.load_from_file(chapters[index].zone_path), PITCH, DISTANCE)


func test_track_never_overshoots_and_stops_at_both_ends() -> void:
	var track: CameraTrack = CameraTrack.new()
	track.add_key(0.0, Vector3.ZERO, 0.0, 0.2, 5.0)
	track.add_key(2.0, Vector3(10.0, 0.0, 0.0), 0.0, 0.2, 5.0)
	track.add_key(3.0, Vector3(10.5, 0.0, 0.0), 0.0, 0.2, 5.0)
	var last: float = track.get_transform(0.0).origin.x
	for i: int in range(1, 61):
		var x: float = track.get_transform(i * STEP).origin.x
		check(x >= last - 0.0001 and x <= 10.5001, "la caméra dépasse ou recule à %.2f s" % (i * STEP))
		last = x
	check(track.get_transform(0.01).origin.x < 0.01, "départ brusque")
	check_equal(track.get_transform(99.0), track.get_transform(3.0), "après la fin")


# Une carte de même taille avec un nouveau village : ni portail, ni l'annonce du dernier chapitre.
func test_only_the_last_chapter_has_no_newcomers() -> void:
	var chapters: Array[Chapter] = _load_chapters()
	for i: int in range(1, chapters.size()):
		check_equal(_make_plan(chapters, i).has_newcomers, i < chapters.size() - 1, "chapitre %d" % (i + 1))


func test_intro_ends_on_the_game_view() -> void:
	var chapters: Array[Chapter] = _load_chapters()
	for i: int in range(1, chapters.size()):
		var plan: ChapterPlan = _make_plan(chapters, i)
		var center: Vector2 = Zone.load_from_file(chapters[i].zone_path).get_view_center()
		var view: Transform3D = plan.track.get_transform(plan.track.get_end())
		check(view.origin.is_equal_approx(Vector3(center.x, DISTANCE * sin(PITCH), center.y + DISTANCE * cos(PITCH))), "chapitre %d : la vue saute à la fin" % (i + 1))


func test_camera_never_touches_a_building() -> void:
	var chapters: Array[Chapter] = _load_chapters()
	for i: int in range(1, chapters.size()):
		var plan: ChapterPlan = _make_plan(chapters, i)
		var zone: Zone = Zone.load_from_file(chapters[i].zone_path)
		var place: float = 0.0
		while place < plan.track.get_end():
			var eye: Vector3 = plan.track.get_transform(place).origin
			# Dans l'ancienne carte, le joueur a pu construire n'importe où.
			if Rect2(Vector2(-1.5, -1.5), Vector2(plan.old_size) + Vector2.ONE * 2.0).has_point(Vector2(eye.x, eye.z)):
				check(eye.y > TALLEST + ROOM, "chapitre %d : caméra dans l'usine à %.2f s" % [i + 1, place])
			for entry: Dictionary in zone.buildings:
				var cell: Vector2i = entry["cell"]
				var box: AABB = AABB(Vector3(cell.x - HALF, 0.0, cell.y - HALF), Vector3(HALF * 2.0, TALLEST, HALF * 2.0)).grow(ROOM)
				check(not box.has_point(eye), "chapitre %d : caméra contre %s à %.2f s" % [i + 1, entry["type"], place])
			place += STEP


func test_perimeter_leaves_the_factory_and_the_district_alone() -> void:
	var chapters: Array[Chapter] = _load_chapters()
	for i: int in range(1, chapters.size()):
		var plan: ChapterPlan = _make_plan(chapters, i)
		if not plan.has_gate():
			continue
		var zone: Zone = Zone.load_from_file(chapters[i].zone_path)
		var perimeter: Perimeter = Perimeter.new()
		perimeter.setup(plan.old_size, plan.gate, plan.outward, null)
		var along: Vector2 = Vector2(plan.outward.y, plan.outward.x)
		for panel: Transform3D in perimeter.get_places():
			var place: Vector2 = Vector2(panel.origin.x, panel.origin.z)
			check(not Rect2(Vector2.ONE * -0.5, Vector2(plan.old_size)).has_point(place), "chapitre %d : grille dans l'usine en %s" % [i + 1, place])
			var is_front: bool = absf((place - plan.gate).dot(Vector2(plan.outward)) - Perimeter.GAP) < 0.1
			check(not is_front or absf((place - plan.gate).dot(along)) > Perimeter.GATE_HALF, "chapitre %d : grille dans le portail" % (i + 1))
			for entry: Dictionary in zone.buildings:
				check(place.distance_to(Vector2(entry["cell"] as Vector2i)) > 0.7, "chapitre %d : grille dans %s" % [i + 1, entry["type"]])
			for cell: Vector2i in zone.deposits.keys() + zone.silicon_deposits.keys():
				check(place.distance_to(Vector2(cell)) > 0.7, "chapitre %d : grille dans un gisement en %s" % [i + 1, cell])
		perimeter.free()


# Un ouvrier posté au bord de la carte tient entre sa machine et les vantaux ouverts.
func test_gate_clears_a_worker_at_the_edge() -> void:
	var worker: float = WorkStance.FRONT_AREA.end.y
	var leaf_thickness: float = 0.09
	check(1.0 + Perimeter.GAP - Perimeter.LEAF_BACK - leaf_thickness / 2.0 > worker, "le vantail traverse un ouvrier")


func test_every_new_lamp_is_lit_before_the_end() -> void:
	var chapters: Array[Chapter] = _load_chapters()
	for i: int in range(1, chapters.size()):
		var plan: ChapterPlan = _make_plan(chapters, i)
		check(not plan.lamp_times.is_empty(), "chapitre %d : rien ne s'allume" % (i + 1))
		for start: float in plan.lamp_times.values():
			check(start + ChapterIntro.FLICKER_SECONDS < ChapterPlan.DAWN_START, "chapitre %d : lampe trop tardive" % (i + 1))
	check_equal(ChapterIntro.get_lamp(0.0, 3), 0.0, "lampe avant son tour")
	check_equal(ChapterIntro.get_lamp(ChapterIntro.FLICKER_SECONDS, 3), 1.0, "lampe allumée")


func test_perimeter_is_gone_when_the_player_takes_over() -> void:
	check(ChapterPlan.SINK_START + Perimeter.get_sink_duration() <= ChapterPlan.GAME_VIEW, "l'enceinte est encore là à la fin")
