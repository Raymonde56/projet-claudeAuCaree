extends TestCase
## Outil « Démonter » : il faut tenir le clic, et le noyau reste intouchable.

const CELL: Vector2i = Vector2i(4, 4)
const CORE: Vector2i = Vector2i(1, 1)

var _factory: FactorySystem
var _demolisher: Demolisher = Demolisher.new()
var _layer: CanvasLayer = CanvasLayer.new()


func _init() -> void:
	var zone: Zone = Zone.new()
	zone.size = Vector2i(10, 10)
	zone.start_credits = 1000
	zone.buildings = [{"type": &"core", "cell": CORE, "rotation": 0}]
	_factory = FactorySystem.new(FactoryCatalog.load_from_file(), zone)
	_factory.place(&"conveyor", CELL, 0)
	_factory.place(&"conveyor", CELL + Vector2i.RIGHT, 0)
	_demolisher.setup(_factory, _layer)


func test_a_short_click_removes_nothing() -> void:
	_demolisher.press(CELL)
	_demolisher.advance(CELL, 0.3, true)
	_demolisher.release()
	_demolisher.advance(CELL, 1.0, true)
	check(_factory.get_building_at(CELL) != null, "clic trop court")
	_free()


func test_holding_removes_then_goes_faster() -> void:
	_demolisher.press(CELL)
	_demolisher.advance(CELL, 0.5, true)
	check(_factory.get_building_at(CELL) == null, "démonté")
	var next: Vector2i = CELL + Vector2i.RIGHT
	_demolisher.advance(next, 0.1, true)
	check(_factory.get_building_at(next) != null, "le suivant attend aussi")
	_demolisher.advance(next, 0.15, true)
	check(_factory.get_building_at(next) == null, "mais moins longtemps")
	_free()


func test_core_and_put_away_tool_are_safe() -> void:
	_demolisher.press(CORE)
	_demolisher.advance(CORE, 5.0, true)
	check(_factory.get_building_at(CORE) != null, "noyau")
	_demolisher.press(CELL)
	_demolisher.advance(CELL, 5.0, false)
	check(_factory.get_building_at(CELL) != null, "outil rangé")
	_free()


func _free() -> void:
	_demolisher.free()
	_layer.free()
