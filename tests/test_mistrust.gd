extends TestCase

var _crossings: Array[Array] = []


func _record(threshold: float, rising: bool) -> void:
	_crossings.append([threshold, rising])


func test_project_data_is_valid() -> void:
	check_equal(MistrustSystem.new().errors, [] as Array[String], "mistrust.json")


func test_haste_costs_more() -> void:
	var mistrust: MistrustSystem = MistrustSystem.new()
	var start: float = mistrust.value
	mistrust.on_worker_replaced()
	var first: float = mistrust.value - start
	mistrust.on_worker_replaced()
	var hasty: float = mistrust.value - start - first
	check(hasty > first, "enchaîner coûte plus : %f puis %f" % [first, hasty])
	mistrust.step(1, 1000.0)
	var before: float = mistrust.value
	mistrust.on_worker_replaced()
	check(is_equal_approx(mistrust.value - before, first), "retour au coût normal après une pause")


func test_scar_never_heals() -> void:
	var mistrust: MistrustSystem = MistrustSystem.new()
	mistrust.on_worker_replaced()
	mistrust.on_worker_rehired()
	mistrust.add(-100.0)
	check(mistrust.scar > 0.0, "une trace reste")
	check_equal(mistrust.value, mistrust.scar, "la jauge s'arrête à la part définitive")


func test_habit_has_a_floor() -> void:
	var mistrust: MistrustSystem = MistrustSystem.new()
	mistrust.value = 50.0
	mistrust.on_goods_delivered(100000)
	check_equal(mistrust.value, 18.0, "les livraisons ne suffisent pas à gagner la confiance")
	mistrust.add(-10.0)
	mistrust.on_goods_delivered(10)
	check_equal(mistrust.value, 8.0, "et ne la font pas remonter")


func test_stays_in_bounds() -> void:
	var mistrust: MistrustSystem = MistrustSystem.new()
	for i: int in 200:
		mistrust.on_worker_replaced()
	check_equal(mistrust.value, 100.0, "maximum")


func test_thresholds_are_reported_once_each_way() -> void:
	var mistrust: MistrustSystem = MistrustSystem.new()
	Events.mistrust_threshold_crossed.connect(_record)
	while mistrust.value < 65.0:
		mistrust.on_worker_replaced()
	while mistrust.value >= 55.0:
		mistrust.on_goods_delivered(1)
	Events.mistrust_threshold_crossed.disconnect(_record)
	check_equal(_crossings, [[20.0, true], [60.0, true], [60.0, false]] as Array[Array], "seuils franchis")


func test_factory_actions_reach_mistrust() -> void:
	var zone: Zone = Zone.load_from_file()
	zone.start_credits = 1000
	var factory: FactorySystem = FactorySystem.new(FactoryCatalog.load_from_file(), zone)
	var mistrust: MistrustSystem = MistrustSystem.new()
	mistrust.watch(factory)
	var start: float = mistrust.value
	var id: int = factory.place(&"extractor", Vector2i(2, 3), 0).id
	check_equal(mistrust.value, start, "construire n'inquiète pas")
	factory.set_operator(id, Building.ROBOT)
	check(mistrust.value > start, "remplacer un ouvrier inquiète")


## Remplacer tous les ouvriers ne doit pas interdire à lui seul la fin secrète (moins de 20 %).
func test_worker_scar_is_capped() -> void:
	var mistrust: MistrustSystem = MistrustSystem.new()
	for i: int in 200:
		mistrust.on_worker_replaced()
	mistrust.on_goods_delivered(100000)
	check(mistrust.scar > 0.0 and mistrust.value < 20.0, "plancher : %f" % mistrust.value)
