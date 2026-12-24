extends TestCase
## Fenêtres des maisons, drapeau du syndicat et lampe des pylônes, sur la carte de la ville.

const FRAME: float = 0.1
const SETTLED_FRAMES: int = 80

var _game: Game = Game.new(SimulationConfig.load_from_file(), 5, false)
var _machines: MachinesView = MachinesView.new()
var _view: VillageView = VillageView.new()


func _init() -> void:
	_machines.setup(_game.factory, _game.network)
	_view.setup(_game.factory, _machines, _game.village, _game.union, _game.militia, _game.inspection)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_view.free()
		_machines.free()


func _settle() -> void:
	for i: int in SETTLED_FRAMES:
		_view.refresh(FRAME)
		_machines.refresh(0.0, FRAME)


func _find(type_id: StringName) -> Building:
	for building: Building in _game.factory.buildings.values():
		if building.type.id == type_id:
			return building
	return null


func test_an_outage_darkens_the_windows() -> void:
	var house: Building = _game.village.get_houses()[0]
	var model: MachineModel = _machines.get_model(house.id)
	_settle()
	check(model._sent.get(&"old_lamp", 0.0) > 0.9, "vieilles lampes allumées avant l'usine")
	_game.village._states[house.id] = VillageSystem.OUTAGE
	_settle()
	check(model._sent.get(&"old_lamp", 0.0) < 0.01 and model._power < 0.01, "fenêtres noires pendant la panne")
	_game.village._states[house.id] = VillageSystem.SERVED
	_settle()
	check(model._sent.get(&"old_lamp", 0.0) > 0.9, "fenêtres rallumées")


func test_the_flag_tells_the_mood_of_the_union() -> void:
	var flag: MeshInstance3D = _machines.get_model(_find(UnionSystem.HALL).id).get_part(VillageView.FLAG)
	_settle()
	check(absf(flag.position.y - VillageView.FLAG_HIGH) < 0.01, "drapeau hissé")
	var colors: Dictionary[Color, bool] = {_view.get_flag_color(): true}
	_game.union.phase = UnionSystem.STRIKE
	_settle()
	check(absf(flag.position.y - VillageView.FLAG_LOW) < 0.01, "drapeau en berne pendant la grève")
	colors[_view.get_flag_color()] = true
	_game.union.phase = UnionSystem.CALM
	_game.union.is_signed = true
	colors[_view.get_flag_color()] = true
	check_equal(colors.size(), 3, "couleurs du drapeau")


func test_an_unarmed_pylon_is_dark() -> void:
	_game.factory.credits = 100000
	_game.factory.locked.clear()
	var core: Building = _game.network.get_core()
	var pylon: Building = null
	for x: int in range(-4, 5):
		if pylon == null:
			pylon = _game.factory.place(MilitiaSystem.PYLON, core.cell + Vector2i(x, 3), 0)
	check(pylon != null, "pylône posé près du noyau")
	_game.network.update_network()
	_settle()
	check_equal(_machines.get_model(pylon.id).is_dark, not _game.militia.is_armed(pylon), "lampe selon l'état")
	_game.network.set_core_enabled(false)
	_settle()
	check(_machines.get_model(pylon.id).is_dark, "pylône désarmé, lampe éteinte")
