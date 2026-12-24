extends TestCase
## HUD, jauge de méfiance et menu circulaire (rôle B).

const THRESHOLDS: Array[float] = [20.0, 60.0, 85.0]


func test_village_matches_the_balance_file() -> void:
	var village: MistrustVillage = MistrustVillage.new(GameHud.read_thresholds())
	check(village.is_valid(), "une maison par palier de data/mistrust.json")


func test_windows_light_up_with_mistrust() -> void:
	var village: MistrustVillage = MistrustVillage.new(THRESHOLDS)
	check_equal(_count_lit(village, 0.0), 0, "fenêtres à 0 %")
	check_equal(_count_lit(village, 20.0), 4, "fenêtres à 20 %")
	check_equal(_count_lit(village, 60.0), 12, "fenêtres à 60 %")
	check_equal(_count_lit(village, 85.0), 17, "fenêtres à 85 %")
	check_equal(_count_lit(village, 100.0), 20, "fenêtres à 100 %")
	check_equal(village.get_light(0, 0, 5.0), 1.0, "fenêtre pleine")
	check(village.get_light(0, 0, 0.1) >= MistrustVillage.FIRST_GLOW, "une fenêtre entamée se voit")


func test_level_changes_at_each_threshold() -> void:
	var village: MistrustVillage = MistrustVillage.new(THRESHOLDS)
	for row: Array in [[0.0, 0], [19.9, 0], [20.0, 1], [60.0, 2], [84.9, 2], [85.0, 3], [100.0, 3]]:
		check_equal(village.get_level(row[0]), row[1], "palier à %s %%" % row[0])


func test_scar_marks_the_first_windows() -> void:
	var village: MistrustVillage = MistrustVillage.new(THRESHOLDS)
	check(not village.is_scarred(0, 0, 0.0), "aucune marque sans part définitive")
	check(village.is_scarred(0, 1, 8.0) and not village.is_scarred(0, 2, 8.0), "8 % marquent deux fenêtres")


func test_missing_threshold_is_refused() -> void:
	check(not MistrustVillage.new([20.0, 60.0]).is_valid(), "deux seuils ne suffisent pas")


func test_sectors_follow_the_mouse() -> void:
	var layout: RadialLayout = RadialLayout.new(10)
	check_equal(layout.get_sector(Vector2(0, -10)), RadialLayout.NONE, "moyeu")
	check_equal(layout.get_sector(Vector2(0, -150)), 0, "en haut")
	check_equal(layout.get_sector(Vector2(-20, -150)), 0, "juste à gauche du haut")
	check_equal(layout.get_sector(Vector2(0, 900)), 5, "en bas, loin")
	for i: int in layout.count:
		check_equal(layout.get_sector(layout.get_direction(i) * 150.0), i, "case %d" % i)


func test_menu_offers_every_building() -> void:
	var offered: Array = []
	for family: String in RadialMenu.FAMILIES:
		offered.append_array(RadialMenu.FAMILIES[family])
	offered.append_array(RadialMenu.SWITCHES)
	var catalog: FactoryCatalog = FactoryCatalog.load_from_file()
	for type_id: StringName in catalog.types:
		check_equal(offered.has(type_id), catalog.types[type_id].buildable, "%s dans le menu" % type_id)
	for type_id: StringName in offered:
		check(UiTexts.NAMES.has(type_id) and UiTexts.DESCRIPTIONS.has(type_id), "textes de %s" % type_id)
		check(UiPalette.get_icon(type_id) != null, "icône de %s" % type_id)


func test_confirm_chooses_the_aimed_tool() -> void:
	var menu: RadialMenu = _make_menu()
	var chosen: Array[StringName] = []
	menu.tool_chosen.connect(func(type_id: StringName) -> void: chosen.append(type_id))
	menu.aim(Vector2(0, -150))
	menu.confirm()
	check_equal(chosen, [&"extractor"] as Array[StringName], "outil choisi")
	# Un second choix du même outil ne doit pas le ranger.
	menu.current_tool = &"extractor"
	menu.confirm()
	check_equal(chosen.size(), 1, "outil déjà en main")
	menu.current_tool = &""
	menu.show_state(500, {&"extractor": true})
	menu.confirm()
	check_equal(chosen.size(), 1, "outil verrouillé")
	menu.aim(Vector2.ZERO)
	menu.confirm()
	check_equal(chosen.size(), 1, "moyeu")
	menu.free()


func test_second_ring_offers_the_pieces_of_a_group() -> void:
	var catalog: FactoryCatalog = FactoryCatalog.load_from_file()
	for id: StringName in RadialMenu.SWITCHES:
		if not id in [&"merger_2", &"merger_3", &"splitter_2"]:
			catalog.types.erase(id)
	var menu: RadialMenu = _make_menu(catalog)
	var chosen: Array[StringName] = []
	menu.tool_chosen.connect(func(type_id: StringName) -> void: chosen.append(type_id))
	var slots: Array = []
	for family: String in RadialMenu.FAMILIES:
		slots.append_array(RadialMenu.FAMILIES[family])
	var group: Vector2 = RadialLayout.new(slots.size()).get_direction(slots.find(&"gate"))
	menu.aim(group * RadialMenu.ICON_RADIUS)
	menu.confirm()
	check_equal(chosen.size(), 0, "la case du groupe ne choisit rien")
	var ring: RadialRing = RadialRing.new(group, [2, 1, 1] as Array[int])
	for slot: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(2, 0)]:
		check_equal(ring.get_slot(ring.get_point(slot)), slot, "pièce %s" % slot)
	menu.aim(ring.get_point(Vector2i(0, 1)))
	menu.confirm()
	check_equal(chosen, [&"merger_3"] as Array[StringName], "taille triple")
	menu.free()
	# Sans ces pièces dans le catalogue, la porte garde sa case.
	for id: StringName in RadialMenu.SWITCHES:
		catalog.types.erase(id)
	menu = _make_menu(catalog)
	menu.aim(group * RadialMenu.ICON_RADIUS)
	check_equal(menu.get_hovered_tool(), &"gate", "case ordinaire")
	menu.free()


## Au début, la porte est verrouillée mais les fusionneurs non : la case doit déjà s'ouvrir.
func test_group_opens_with_its_first_unlocked_piece() -> void:
	var menu: RadialMenu = _make_menu()
	var sector: int = menu._tools.find(&"gate")
	var locked: Dictionary[StringName, bool] = {&"gate": true}
	for id: StringName in RadialMenu.SWITCHES:
		locked[id] = true
	menu.show_state(500, locked)
	check(menu._is_sector_locked(sector), "tout est verrouillé")
	locked.erase(&"merger_3")
	menu.show_state(500, locked)
	check(not menu._is_sector_locked(sector), "une pièce suffit")
	check_equal(menu._get_lowest_cost(sector), 6, "prix de la seule pièce offerte")
	menu.free()


func test_short_row_is_centered_on_the_ring() -> void:
	var ring: RadialRing = RadialRing.new(Vector2.LEFT, [2, 2, 2, 2, 1] as Array[int])
	var first: Vector2 = ring.get_point(Vector2i(0, 1))
	var last: Vector2 = ring.get_point(Vector2i(3, 1))
	check(is_equal_approx(first.y, -last.y), "autant de vide en haut qu'en bas")
	for column: int in ring.rows.size():
		for row: int in ring.rows[column]:
			var slot: Vector2i = Vector2i(column, row)
			check_equal(ring.get_slot(ring.get_point(slot)), slot, "case %s" % slot)
	check_equal(ring.get_slot(ring.get_point(Vector2i(4, 0)) * 1.4), Vector2i(4, 0), "grand geste vers la porte")


func test_key_names_follow_the_input_map() -> void:
	check_equal(UiTexts.get_key(&"build_place"), "Clic gauche", "souris")
	check_equal(UiTexts.get_key(&"toggle_pause"), "Espace", "espace")
	check_equal(UiTexts.get_key(&"cancel_tool"), "Échap", "échap")
	var lines: Array = HelpPanel.SANDBOX.duplicate()
	for title: String in HelpPanel.COLUMNS:
		lines.append_array(HelpPanel.COLUMNS[title])
	for line: Array in lines:
		check(InputMap.has_action(line[0]) and UiTexts.get_key(line[0]) != "?", "commande %s" % line[0])


func test_build_menu_key_is_free() -> void:
	for action: StringName in [&"build_menu", &"toggle_help"]:
		for event: InputEvent in InputMap.action_get_events(action):
			for other: StringName in InputMap.get_actions():
				if other != action and not other.begins_with("ui_"):
					check(not InputMap.event_is_action(event, other), "%s partage sa touche avec %s" % [action, other])


func test_numbers_are_grouped() -> void:
	check_equal(UiTexts.format_number(75), "75", "petit nombre")
	check_equal(UiTexts.format_number(12400), "12\u00a0400", "milliers")
	check_equal(UiTexts.format_number(-1234567), "-1\u00a0234\u00a0567", "négatif")


func test_repeated_message_is_shown_once() -> void:
	var alerts: AlertStack = AlertStack.new()
	for text: String in ["a", "a", "b", "c", "d"]:
		alerts.show_message(text, false)
	check_equal(alerts.get_message_count(), AlertStack.MAX_MESSAGES, "messages gardés")
	alerts.free()


func _count_lit(village: MistrustVillage, mistrust: float) -> int:
	var count: int = 0
	for house: int in MistrustVillage.HOUSES.size():
		for window: int in MistrustVillage.HOUSES[house].size():
			count += 1 if village.get_light(house, window, mistrust) > 0.0 else 0
	return count


func _make_menu(catalog: FactoryCatalog = FactoryCatalog.load_from_file()) -> RadialMenu:
	var menu: RadialMenu = RadialMenu.new()
	var actions: Dictionary[StringName, StringName] = {}
	for family: String in RadialMenu.FAMILIES:
		for type_id: StringName in RadialMenu.FAMILIES[family]:
			actions[type_id] = StringName("build_%s" % type_id)
	menu.setup(catalog, actions)
	return menu
