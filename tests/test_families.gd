extends TestCase
## Familles de verriers à l'écran : le chemin, la charrette tenue par les brancards, la maison noire jusqu'au retour.

const DELTA: float = 0.05
const TOO_LONG: float = 200.0

var _game: Game
var _figures: FiguresView
var _families: FamiliesView
var _time: float = 0.0


func _start(chapter: float = 5.0) -> void:
	var config: SimulationConfig = SimulationConfig.load_from_file()
	var values: Dictionary = Game.new(config, 3).save_for_next_chapter()
	values["chapter"] = chapter
	_game = Game.new(config, 5, true, values)
	_figures = FiguresView.new()
	_figures.effects_feel = EffectsFeel.new()
	_figures.setup(_game.factory, _game.network, _game.sabotage, _game.infiltration)
	_families = _figures.families
	_time = 0.0


func _get_homes() -> Array:
	return _game.factory.buildings.values().filter(func(building: Building) -> bool: return _game.craft.is_home(building))


func _step() -> void:
	_time += DELTA
	_families.refresh(_time)


func test_every_family_finds_a_dry_way_out() -> void:
	_start()
	var zone: Zone = _game.factory.zone
	check(_get_homes().size() > 0, "aucune maison de verriers")
	for house: Building in _get_homes():
		var route: PackedVector2Array = _families.find_route(house)
		check(route[0].distance_to(house.cell) < 1.0, "part de sa porte")
		check(not Rect2(Vector2.ZERO, zone.size).has_point(route[-1]), "sort de la carte")
		for point: Vector2 in route:
			var cell: Vector2i = Vector2i(point.round())
			check(not zone.roads.has(cell), "marche sur la voie des camions en %s" % cell)
			var building: Building = _game.factory.get_building_at(cell)
			check(building == null or building == house, "traverse un bâtiment en %s" % cell)
	_figures.free()


func test_hands_stay_on_the_shafts() -> void:
	_start()
	var house: Building = _get_homes()[0]
	for is_leaving: bool in [true, false]:
		Events.family_moved.emit(house.id, is_leaving)
		check_equal(_families.count_troops(), 1, "une famille en route")
		var troop: FamiliesView.Troop = _families._troops[0]
		var worst: float = 0.0
		var start: float = _time
		while _families.count_troops() > 0 and _time - start < TOO_LONG:
			_step()
			# À la porte, les tailles changent encore.
			if _families.count_troops() == 0 or troop.puller.size < FamiliesView.SIZE or troop.cart.scale.x < FamiliesView.SIZE - 0.001:
				continue
			var person: Transform3D = Transform3D(Basis(Vector3.UP, troop.puller.heading).scaled(Vector3.ONE * troop.puller.size),
					Vector3(troop.puller.point.x, troop.puller.height, troop.puller.point.y))
			for side: float in [-1.0, 1.0]:
				var fist: Vector3 = person * (FigureClips.CART_GRIP * Vector3(1.0, 1.0, side))
				var shaft: Vector3 = troop.cart.transform * Vector3(FamiliesView.SHAFT, FigureClips.CART_GRIP.y, FigureClips.CART_GRIP.z * side)
				worst = maxf(worst, fist.distance_to(shaft))
		check(worst < 0.02, "un poing à %.3f m du brancard" % worst)
		check_equal(_families.count_troops(), 0, "la famille est arrivée")
		check_equal(_families.people.get_count(), 0, "personne ne reste sur la route")
	_figures.free()


func test_house_waits_for_its_family() -> void:
	_start()
	var house: Building = _get_homes()[0]
	Events.family_moved.emit(house.id, true)
	check(not _families.is_awaited(house.id), "on n'attend pas une famille qui part")
	Events.family_moved.emit(house.id, false)
	check(_families.is_awaited(house.id), "attendue")
	while _families.is_awaited(house.id) and _time < TOO_LONG:
		_step()
	check(_time < TOO_LONG, "elle finit par arriver")
	_figures.free()


# Une carte sans route, ou une usine qui barre tout, ne bloque pas l'affichage.
func test_crowded_departures_are_limited() -> void:
	_start()
	for i: int in FamiliesView.MAX_TROOPS + 3:
		Events.family_moved.emit(_get_homes()[i % _get_homes().size()].id, true)
	check_equal(_families.count_troops(), FamiliesView.MAX_TROOPS, "familles en route")
	_figures.free()
