extends TestCase
## Vieille veine : une cellule donne une quantité fixe, puis une petite part de son débit, jamais rien.

const TICK: float = 0.1
const VEIN_CELL: Vector2i = Vector2i(3, 3)
const QUARRY_CELL: Vector2i = Vector2i(58, 2)

var _config: SimulationConfig = SimulationConfig.load_from_file()
var _game: Game
var _factory: FactorySystem
var _depleted: Array[Vector2i] = []


func _start(map_id: StringName = &"vein") -> void:
	var errors: Array[String] = []
	_game = Game.new(_config, 3, false, {}, FreeMap.find(map_id, errors))
	check_equal(errors + _game.errors, [] as Array[String], "ouverture")
	_factory = _game.factory
	_depleted.clear()


# Seule la machine avance, à la vitesse d'un ouvrier, et sa sortie est vidée.
func _dig(cell: Vector2i, seconds: float) -> int:
	var machine: Building = _factory.get_building_at(cell)
	if machine == null:
		_factory.credits = 1000
		machine = _factory.place(&"extractor", cell, 0)
	machine.network_speed = 1.0
	var before: int = _factory.produced.get(&"metal", 0)
	for i: int in roundi(seconds / TICK):
		_factory._work(machine, TICK)
		machine.stock_out.clear()
	return _factory.produced[&"metal"] - before


func test_a_vein_runs_dry_but_never_stops() -> void:
	_start()
	var note: Callable = func(cell: Vector2i) -> void: _depleted.append(cell)
	Events.deposit_depleted.connect(note)
	check_equal(_factory.get_vein_left(VEIN_CELL), 600, "pleine")
	check(absi(_dig(VEIN_CELL, 60.0) - 60) <= 1, "débit normal")
	check(_factory.get_vein_left(VEIN_CELL) in [539, 540, 541], "elle baisse")
	_dig(VEIN_CELL, 600.0)
	check(_factory.is_vein_empty(VEIN_CELL), "épuisée en dix minutes")
	check(absi(_dig(VEIN_CELL, 60.0) - 12) <= 1, "un cinquième du débit")
	check_equal(_depleted, [VEIN_CELL] as Array[Vector2i], "annoncée une seule fois")
	Events.deposit_depleted.disconnect(note)
	check_equal(_factory.get_vein_left(Vector2i(2, 3)), 600, "la cellule voisine est intacte")


func test_the_quarry_never_runs_dry() -> void:
	_start()
	_dig(QUARRY_CELL, 900.0)
	check(not _factory.is_vein_empty(QUARRY_CELL), "carrière")
	check(absi(_dig(QUARRY_CELL, 60.0) - 60) <= 1, "même débit")


func test_rebuilding_does_not_refill_a_vein() -> void:
	_start()
	_dig(VEIN_CELL, 660.0)
	_factory.remove(_factory.get_building_at(VEIN_CELL).id)
	check(absi(_dig(VEIN_CELL, 60.0) - 12) <= 1, "toujours épuisée")


func test_veins_are_saved() -> void:
	_start()
	_dig(VEIN_CELL, 300.0)
	var left: int = _factory.get_vein_left(VEIN_CELL)
	var errors: Array[String] = []
	var values: Dictionary = JSON.parse_string(JSON.stringify(_game.save_state(), "", false, true))
	var copy: Game = Game.new(_config, 1, false, values, FreeMap.find(&"vein", errors))
	check_equal(errors + copy.errors, [] as Array[String], "reprise")
	check_equal(copy.factory.get_vein_left(VEIN_CELL), left, "ce qui reste")
	values["factory"]["dug"] = [["a", 3]]
	check(not Game.new(_config, 1, false, values, FreeMap.find(&"vein", errors)).errors.is_empty(), "contenu abîmé refusé")


func test_other_maps_have_no_vein() -> void:
	_start(&"factory")
	check(_factory.zone.veins.is_empty(), "l'histoire et les autres cartes ne changent pas")
	_dig(VEIN_CELL, 660.0)
	check(not _factory.is_vein_empty(VEIN_CELL) and not _factory.save_state().has("dug"), "rien à enregistrer")


# La veine seule paie la première ligne : deux quais, un camion, un extracteur et la fonderie de l'usine.
func test_the_vein_pays_for_the_first_line() -> void:
	_start()
	var plates: float = _factory.zone.vein_amount * _factory.zone.veins.size() / 2.0
	var income: float = plates * _factory.catalog.prices[&"plate"]
	var types: Dictionary[StringName, BuildingType] = _factory.catalog.types
	var line: int = 2 * types[&"dock"].cost + _game.transport.truck_cost + types[&"extractor"].cost + types[&"smelter"].cost
	check(income > 5 * line, "%.0f crédits de plaques contre %d pour la ligne" % [income, line])
