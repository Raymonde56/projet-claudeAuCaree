extends TestCase
## Couloir de l'écran titre (rôle B).

const CHAPTERS_PATH: String = "res://data/chapters.json"
const SAVE_PATH: String = "user://test_couloir.json"


func test_every_chapter_has_its_look() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CHAPTERS_PATH))
	check_equal(TitleCorridor.LOOKS.looks.size(), (data["chapters"] as Array).size(), "un aspect par chapitre")
	check(TitleCorridor.LOOKS.for_chapter(99) == TitleCorridor.LOOKS.looks[-1], "chapitre inconnu : dernier aspect")


## La demande de Delixima : des lumières qui clignotent au début, stables ensuite, parfaites à la fin.
func test_lights_get_steadier() -> void:
	var before: CorridorLook = null
	for look: CorridorLook in TitleCorridor.LOOKS.looks:
		if before != null:
			check(look.sodium_fault <= before.sodium_fault and look.signal_fault <= before.signal_fault, "les lampes ne se dégradent jamais")
			check(look.held_left >= before.held_left and look.modern_left >= before.modern_left, "l'IA ne recule jamais")
		before = look
	check_equal(before.sodium_fault + before.signal_fault, 0.0, "plus aucun défaut au dernier chapitre")


## À tout moment, les travées se suivent sans trou, de derrière la caméra jusqu'à la brume.
func test_corridor_has_no_gap() -> void:
	var length: float = CorridorBay.LENGTH
	for travel: float in [0.0, 3.9, 8.0, 71.99, 80.0, 1234.5, TitleCorridor.RESET_DISTANCE - 0.01]:
		var places: Array[float] = []
		for i: int in TitleCorridor.BAY_COUNT:
			places.append(TitleCorridor.get_bay_position(i, travel) + travel)
		places.sort()
		for i: int in places.size() - 1:
			check(is_equal_approx(places[i + 1] - places[i], length), "travées jointives à %s m" % travel)
		check(places[-1] >= 0.0 and places[-1] <= length + 0.001, "une travée derrière la caméra à %s m" % travel)
	check(is_zero_approx(fposmod(TitleCorridor.RESET_DISTANCE, TitleCorridor.BAY_COUNT * length)), "le retour au départ tombe sur une boucle entière")


func test_sick_lamp_hesitates_without_strobing() -> void:
	var flashes: int = 0
	var most: int = 0
	var was_lit: bool = true
	for step: int in 60 * 60:
		var level: float = LampFlicker.get_level(step / 60.0, 3, 1.0)
		check(level >= 0.0 and level <= 1.0, "niveau entre 0 et 1")
		if level > 0.5 and not was_lit:
			flashes += 1
		was_lit = level > 0.5
		if step % 60 == 59:
			most = maxi(most, flashes)
			flashes = 0
	check(most >= 1, "une lampe malade clignote")
	check(most <= 3, "jamais plus de trois éclairs par seconde : %d" % most)
	check_equal(LampFlicker.get_level(12.3, 3, 0.0), 1.0, "une lampe saine ne bouge pas")


func test_arm_touches_its_parts_without_crossing_them() -> void:
	var pieces: CorridorPieces = CorridorPieces.new(TitleCorridor.LOOKS.for_chapter(6))
	var arm: CorridorArm = pieces.add_arm(null)
	var lowest: float = INF
	for step: int in 600:
		arm.show_time(CorridorArm.CYCLE_SECONDS * step / 600.0)
		lowest = minf(lowest, arm.get_tip_height())
	check(absf(lowest - CorridorArm.PART_TOP) < 0.001, "la pointe se pose sur la pièce : %.3f" % lowest)
	arm.free()


## Le menu montre les vrais modèles du jeu : aucun nom inventé.
func test_machines_come_from_the_game() -> void:
	for look: CorridorLook in TitleCorridor.LOOKS.looks:
		for type: StringName in look.machines:
			check(ModelLibrary.has_model(type), "modèle %s" % type)
	for rows: Array[Array] in [CorridorHorizon.VILLAGE, CorridorHorizon.UNION, CorridorHorizon.CITY]:
		for row: Array in rows:
			check(ModelLibrary.has_model(row[0]), "modèle %s" % row[0])


## Chaque chapitre a son lieu au bout du couloir, et ses bâtiments ne se traversent pas ni ne débordent de l'allée.
func test_buildings_at_the_end_stay_apart() -> void:
	const AISLE_HALF: float = 3.6
	var seen: Array[int] = []
	for look: CorridorLook in TitleCorridor.LOOKS.looks:
		check(not seen.has(look.horizon), "un lieu par chapitre")
		seen.append(look.horizon)
	for rows: Array[Array] in [CorridorHorizon.VILLAGE, CorridorHorizon.UNION, CorridorHorizon.CITY]:
		var boxes: Array[AABB] = []
		for row: Array in rows:
			var tier: Vector2 = CorridorHorizon.TIERS[row[2]]
			var turn: Basis = Basis(Vector3.UP, -PI / 2.0).scaled(Vector3.ONE * float(row[3]))
			var box: AABB = Transform3D(turn, Vector3(row[1], tier.y, tier.x)) * ModelLibrary.get_mesh(row[0]).get_aabb()
			check(absf(box.position.x) < AISLE_HALF and absf(box.end.x) < AISLE_HALF, "%s à %.2f dans l'allée" % [row[0], row[1]])
			for i: int in boxes.size():
				check(not box.grow(-0.02).intersects(boxes[i]), "%s à %.2f, gradin %d, touche %s à %.2f" % [row[0], row[1], row[2], rows[i][0], rows[i][1]])
			boxes.append(box)


func test_saved_chapter_is_read_without_opening_the_game() -> void:
	var runner: Node = load("res://gameplay/simulation/simulation_runner.gd").new()
	runner.config = SimulationConfig.load_from_file()
	runner.save_path = SAVE_PATH
	SaveFile.remove(SAVE_PATH)
	check_equal(runner.get_saved_chapter(), 1, "sans sauvegarde")
	runner.start_new()
	check(runner.open_next_chapter(), "chapitre suivant enregistré")
	runner.start_sandbox()
	check_equal(runner.get_saved_chapter(), 2, "chapitre de la sauvegarde")
	check(runner.story == null, "la partie en cours n'a pas changé")
	SaveFile.remove(SAVE_PATH)
	runner.free()
