extends TestCase
## Guide du premier chapitre : une personne qui suit seulement ses conseils passe les quatre premiers objectifs.

const TICK: float = 0.1
const LIMIT_SECONDS: float = 1500.0
const OPTIONS_PATH: String = "user://test_options.cfg"

var _game: Game
var _factory: FactorySystem
var _guide: BuildGuide
var _seen: Array[StringName] = []


func _init() -> void:
	_restart()


func _restart() -> void:
	_game = Game.new(SimulationConfig.load_from_file(), 11)
	_factory = _game.factory
	_guide = BuildGuide.new(_game.story, _factory, _game.network)
	_seen.clear()


func _run(seconds: float) -> void:
	for i: int in roundi(seconds / TICK):
		_game.simulation.advance(TICK)


# Fait exactement ce que montre le guide, avec les mêmes règles que la souris.
func _obey(step: GuideStep) -> void:
	_seen.append(step.id)
	check(_guide.get_text(step) != "", "texte de « %s »" % step.id)
	for i: int in step.cells.size():
		var building: Building = _factory.get_building_at(step.cells[i])
		match step.id:
			GuideStep.TURN:
				_factory.rotate_building(building.id, step.turns[i])
			GuideStep.MAKE_ROOM:
				check(_factory.remove(building.id), "démonté en %s" % step.cells[i])
			GuideStep.ROBOT:
				check(_factory.set_operator(building.id, Building.ROBOT), "robot en %s" % step.cells[i])
			_:
				# Une ligne peut coûter plus que les crédits du moment : la suite attend.
				if _factory.check_placement(step.type_id, step.cells[i]) == FactorySystem.TOO_EXPENSIVE:
					return
				check(_factory.place(step.type_id, step.cells[i], step.turns[i]) != null, "%s posé en %s" % [step.type_id, step.cells[i]])


func _follow() -> void:
	for i: int in roundi(LIMIT_SECONDS):
		if not _guide.is_active():
			return
		var step: GuideStep = _guide.get_step()
		if step != null:
			_obey(step)
		_run(1.0)
	check(false, "guide bloqué sur « %s », gestes : %s" % [_game.story.get_objective().id, _seen])


func test_following_the_guide_is_enough() -> void:
	check(_guide.errors.is_empty(), str(_guide.errors))
	_follow()
	check_equal(_game.story.get_objective().id, &"steady_flow", "objectif après le guide")
	check_equal(_seen.filter(func(id: StringName) -> bool: return id != GuideStep.SAVE_UP), [GuideStep.RELAY, GuideStep.EXTRACTOR, GuideStep.LINE,
			GuideStep.MAKE_ROOM, GuideStep.SMELTER, GuideStep.ROBOT], "un seul geste de chaque")
	check(_guide.get_step() == null, "plus de conseil ensuite")


func test_guide_starts_from_what_is_built() -> void:
	# Extracteur du sud, tourné vers le haut, et un début de ligne qui part du mauvais côté.
	_factory.place(&"relay", Vector2i(6, 5), 0)
	_factory.place(&"extractor", Vector2i(3, 9), 3)
	_run(1.0)
	_factory.place(&"conveyor", Vector2i(3, 8), 2)
	_factory.place(&"conveyor", Vector2i(2, 8), 2)
	_factory.place(&"conveyor", Vector2i(1, 8), 2)
	_factory.place(&"conveyor", Vector2i(0, 8), 2)
	check_equal(_guide.get_step().id, GuideStep.TURN, "bout de ligne contre le mur")
	_follow()
	check_equal(_game.story.get_objective().id, &"steady_flow", "objectif après le guide")


func test_a_blocked_extractor_is_turned() -> void:
	_factory.place(&"relay", Vector2i(7, 2), 0)
	_factory.place(&"extractor", Vector2i(3, 4), 0)
	_run(1.0)
	_factory.place(&"relay", Vector2i(4, 4), 0)
	var step: GuideStep = _guide.get_step()
	check_equal(step.id, GuideStep.TURN, "la sortie donne sur un relais")
	check_equal(step.cells, [Vector2i(3, 4)] as Array[Vector2i], "l'extracteur")
	_follow()


func test_guide_stays_quiet_when_the_line_is_personal() -> void:
	_factory.place(&"relay", Vector2i(7, 2), 0)
	_factory.place(&"extractor", Vector2i(3, 4), 0)
	_run(1.0)
	_factory.locked.clear()
	_factory.place(&"splitter_2", Vector2i(4, 4), 0)
	check(_guide.get_step() == null, "un répartiteur : pas de conseil")


func test_guide_waits_for_credits() -> void:
	_run(TICK)
	_factory.credits = 10
	var step: GuideStep = _guide.get_step()
	check_equal(step.id, GuideStep.SAVE_UP, "pas assez pour un relais")
	check_equal(step.price, _factory.catalog.types[&"relay"].cost, "prix annoncé")
	check(step.cells.is_empty(), "rien à poser")


func test_guide_can_be_hidden_for_good() -> void:
	PlayerOptions.path = OPTIONS_PATH
	DirAccess.remove_absolute(OPTIONS_PATH)
	check(PlayerOptions.shows_guide(), "affiché au départ")
	PlayerOptions.set_shows_guide(false)
	check(not PlayerOptions.shows_guide(), "masqué, et gardé")
	DirAccess.remove_absolute(OPTIONS_PATH)
	PlayerOptions.path = PlayerOptions.DEFAULT_PATH


func test_smelter_keeps_the_direction_of_the_line() -> void:
	_follow()
	for building: Building in _factory.buildings.values():
		if building.type.id == &"smelter":
			var before: Building = building.feeders[0]
			check_equal(building.rotation_steps, before.rotation_steps, "fonderie dans le sens de la ligne")
			check(building.exits.has(Building.FRONT), "la suite de la ligne est rejointe")
