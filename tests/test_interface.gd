extends TestCase
## HUD, jauge de méfiance et menu circulaire (rôle B).

## Marge gardée entre le contenu d'une case et son bord, en pixels.
const CASE_MARGIN: float = 7.0
const TAIL: float = 4.0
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
	check_equal(layout.get_sector(Vector2(20, -150)), 0, "juste à droite du haut")
	check_equal(layout.get_sector(Vector2(-20, -150)), 9, "juste à gauche du haut")
	check_equal(layout.get_sector(Vector2(-20, 900)), 5, "en bas, loin")
	for i: int in layout.count:
		check_equal(layout.get_sector(layout.get_direction(i) * 150.0), i, "case %d" % i)


func test_menu_offers_every_building() -> void:
	var offered: Array = [RadialMenu.DOCK]
	for family: String in RadialMenu.FAMILIES:
		offered.append_array(RadialMenu.FAMILIES[family])
	for group: StringName in RadialMenu.GROUPS:
		for column: Array in RadialMenu.GROUPS[group]:
			offered.append_array(column)
	for type_id: StringName in RadialMenu.SWITCHES:
		check(offered.has(type_id), "%s dans le second anneau" % type_id)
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
	menu.aim(Vector2(20, -150))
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


func test_conveyor_case_opens_its_variants() -> void:
	var catalog: FactoryCatalog = FactoryCatalog.load_from_file()
	for id: StringName in RadialMenu.SWITCHES:
		if not id in [&"merger_2", &"merger_3", &"splitter_2"]:
			catalog.types.erase(id)
	var menu: RadialMenu = _make_menu(catalog)
	var chosen: Array[StringName] = []
	menu.tool_chosen.connect(func(type_id: StringName) -> void: chosen.append(type_id))
	var direction: Vector2 = menu.get_cell(menu._tools.find(&"conveyor")).direction
	check(direction.is_equal_approx(Vector2.RIGHT), "le second anneau s'ouvre bien à l'horizontale")
	menu.aim(direction * RadialMenu.CONTENT_RADIUS)
	menu.confirm()
	check_equal(chosen, [&"conveyor"] as Array[StringName], "le convoyeur se prend sans étape de plus")
	var ring: RadialRing = RadialRing.new(direction, [2, 1, 1] as Array[int])
	for slot: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(2, 0)]:
		check_equal(ring.get_slot(ring.get_point(slot)), slot, "pièce %s" % slot)
	menu.aim(ring.get_point(Vector2i(0, 1)))
	menu.confirm()
	check_equal(chosen, [&"conveyor", &"merger_3"] as Array[StringName], "taille triple")
	menu.free()


## Au début, le convoyeur est là mais pas ses variantes : le second anneau attend la première.
func test_ring_waits_for_its_first_unlocked_piece() -> void:
	var menu: RadialMenu = _make_menu()
	var sector: int = menu._tools.find(&"conveyor")
	var locked: Dictionary[StringName, bool] = {&"gate": true}
	for id: StringName in RadialMenu.SWITCHES:
		locked[id] = true
	menu.show_state(500, locked)
	check(not menu._can_open(sector), "tout est verrouillé")
	menu.aim(menu.get_cell(sector).direction * RadialMenu.CONTENT_RADIUS)
	check_equal(menu.get_hovered_tool(), &"conveyor", "le convoyeur reste offert")
	locked.erase(&"merger_3")
	menu.show_state(500, locked)
	check(menu._can_open(sector), "une pièce suffit")
	menu.free()


## Icônes au pixel près, noms et prix : tout garde sa marge avec le bord de sa case.
func test_everything_fits_in_its_case() -> void:
	var menu: RadialMenu = _make_menu()
	for sector: int in menu._tools.size():
		_check_fits(menu._tools[sector], menu.get_cell(sector), menu.place_sector(sector))
	for group: StringName in RadialMenu.GROUPS:
		var sector: int = menu._tools.find(group)
		# Le quai n'est offert que sur une carte à routes.
		if sector < 0:
			continue
		var ring: RadialRing = menu._make_ring(sector)
		for column: int in ring.rows.size():
			for row: int in ring.rows[column]:
				var type_id: StringName = menu._variants[sector][column][row]
				var cell: RadialCell = ring.get_cell(Vector2i(column, row))
				_check_fits(type_id, cell, menu.place_variant(type_id, cell))
	menu.free()


func test_the_station_opens_under_the_dock() -> void:
	var menu: RadialMenu = _make_menu(FactoryCatalog.load_from_file(), true)
	var sector: int = menu._tools.find(RadialMenu.DOCK)
	check_equal(menu._variants[sector], [[TransportSystem.STATION]] as Array, "la gare, seule variante")
	var cell: RadialCell = menu._make_ring(sector).get_cell(Vector2i.ZERO)
	_check_fits(TransportSystem.STATION, cell, menu.place_variant(TransportSystem.STATION, cell))
	menu.free()


## Le mât s'ouvre sous le relais : l'explication s'écarte au lieu de le cacher.
func test_detail_does_not_cover_the_second_ring() -> void:
	var menu: RadialMenu = _make_menu()
	for group: StringName in RadialMenu.GROUPS:
		var sector: int = menu._tools.find(group)
		# Le quai n'est offert que sur une carte à routes.
		if sector < 0:
			continue
		menu._open_ring(sector)
		var ring: RadialRing = menu._make_ring(sector)
		var panel: Rect2 = Rect2(menu.get_detail_left(), RadialMenu.OUTER_RADIUS + RadialMenu.SCREEN_MARGIN, RadialMenu.DETAIL_WIDTH, RadialMenu.DETAIL_HEIGHT)
		for column: int in ring.rows.size():
			for row: int in ring.rows[column]:
				var type_id: StringName = menu._variants[sector][column][row]
				for place: Rect2 in menu.place_variant(type_id, ring.get_cell(Vector2i(column, row))):
					check(not panel.intersects(place), "%s caché par l'explication" % type_id)
	menu.free()


## Entre deux plaques voisines, le vide mesuré est partout RadialCell.GAP.
func test_gaps_are_equal() -> void:
	var menu: RadialMenu = _make_menu()
	var ring: RadialRing = menu._make_ring(menu._tools.find(&"conveyor"))
	var pairs: Array[Array] = []
	for sector: int in menu._tools.size():
		pairs.append([menu.get_cell(sector), menu.get_cell((sector + 1) % menu._tools.size())])
	for slot: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)]:
		pairs.append([ring.get_cell(slot), ring.get_cell(slot + Vector2i(1, 0))])
	for pair: Array in pairs:
		var between: Vector2 = (pair[0].direction + pair[1].direction).normalized()
		for radius: float in [pair[0].inner + 20.0, pair[0].outer - 20.0]:
			var gap: float = -pair[0].get_margin(between * radius) - pair[1].get_margin(between * radius)
			check(absf(gap - RadialCell.GAP) < 0.01, "vide de %.2f" % gap)
	check_equal(RadialMenu.INNER_RADIUS - RadialMenu.HUB_RADIUS, RadialCell.GAP, "autour du moyeu")
	check_equal(RadialRing.INNER - RadialMenu.OUTER_RADIUS, RadialCell.GAP, "entre les deux anneaux")
	check_equal(ring.get_cell(Vector2i(0, 1)).inner - ring.get_cell(Vector2i(0, 0)).outer, RadialCell.GAP, "entre les deux rangs")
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


## Le plus long nom d'outil ne passe jamais sous le rappel des touches, à gauche.
func test_long_tool_slides_beside_the_reminder() -> void:
	var tools: ToolBar = ToolBar.new()
	Engine.get_main_loop().root.add_child(tools)
	tools.show_tool(&"sort_splitter_3", 20)
	var width: float = tools._tool_panel.get_combined_minimum_size().x
	var left: float = (1920.0 - width) / 2.0 + tools.get_shift(1920.0, 580.0)
	check(left < 580.0 + ToolBar.NEIGHBOR_GAP + 0.5 and left > 580.0 + ToolBar.NEIGHBOR_GAP - 0.5, "écart avec le rappel des touches")
	tools.free()
	tools = ToolBar.new()
	Engine.get_main_loop().root.add_child(tools)
	tools.show_tool(&"cable", 0)
	check_equal(tools.get_shift(1920.0, 580.0), 0.0, "un outil court reste au centre")
	tools.free()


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


func _check_fits(type_id: StringName, cell: RadialCell, places: Array[Rect2]) -> void:
	var margin: float = INF
	for place: Rect2 in places.slice(1):
		# Sous la ligne de base, la queue des « p ».
		for corner: Vector2 in [place.position, place.end + Vector2(0, TAIL), Vector2(place.end.x, place.position.y), Vector2(place.position.x, place.end.y + TAIL)]:
			margin = minf(margin, cell.get_margin(corner))
	check(margin >= CASE_MARGIN, "texte de %s : marge de %.1f" % [type_id, margin])
	margin = INF
	var path: String = UiPalette.get_icon(type_id).resource_path
	var image: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
	for y: int in range(0, image.get_height(), 2):
		for x: int in range(0, image.get_width(), 2):
			if image.get_pixel(x, y).a > 0.15:
				margin = minf(margin, cell.get_margin(places[0].position + Vector2(x, y) / Vector2(image.get_size()) * places[0].size))
	check(margin >= CASE_MARGIN, "icône de %s : marge de %.1f" % [type_id, margin])


func _count_lit(village: MistrustVillage, mistrust: float) -> int:
	var count: int = 0
	for house: int in MistrustVillage.HOUSES.size():
		for window: int in MistrustVillage.HOUSES[house].size():
			count += 1 if village.get_light(house, window, mistrust) > 0.0 else 0
	return count


func _make_menu(catalog: FactoryCatalog = FactoryCatalog.load_from_file(), has_dock: bool = false) -> RadialMenu:
	var menu: RadialMenu = RadialMenu.new()
	var actions: Dictionary[StringName, StringName] = {}
	for family: String in RadialMenu.FAMILIES:
		for type_id: StringName in RadialMenu.FAMILIES[family]:
			actions[type_id] = StringName("build_%s" % type_id)
	actions[RadialMenu.DEMOLISH] = RadialMenu.DEMOLISH
	if has_dock:
		actions[RadialMenu.DOCK] = &"build_dock"
	menu.setup(catalog, actions)
	return menu


func test_a_number_stays_with_its_unit() -> void:
	check_equal(UiTexts.keep_units("encore 220 s"), "encore 220\u00a0s", "secondes")
	check_equal(UiTexts.keep_units("modules 0 / 60 · 3 × fil"), "modules 0\u00a0/\u00a060 · 3\u00a0×\u00a0fil", "fraction et quantité")
	check_equal(UiTexts.keep_units("Barrage : 73 % ou 128 crédits"), "Barrage\u00a0: 73\u00a0% ou 128\u00a0crédits", "ponctuation")
	check_equal(UiTexts.keep_units("4 maisons, 3 silicium"), "4 maisons, 3 silicium", "un mot ordinaire peut passer à la ligne")


func test_the_line_panel_stays_small_until_asked() -> void:
	var panel: LinePanel = LinePanel.new()
	panel.setup(["Usine", "Carrière"], 120)
	panel.show_line("Carrière  >  Usine", "", false)
	check(not panel.is_open(), "repliée d'abord")
	panel.set_open(true)
	check(panel.is_open(), "les chiffres à la demande")
	panel.free()
