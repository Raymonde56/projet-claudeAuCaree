extends TestCase
## Commandes des habitants et améliorations du noyau.

const TICK: float = 0.1
const PATH: String = "user://test_commandes.json"

var _config: SimulationConfig = SimulationConfig.load_from_file()
var _game: Game
var _orders: OrderSystem


# Chapitre demandé, usine vide.
func _start(chapter: int) -> void:
	_game = Game.new(_config, 3)
	var values: Dictionary = _game.save_for_next_chapter()
	values["chapter"] = float(chapter)
	_use(Game.new(_config, 4, true, values))
	check_equal(_game.errors, [] as Array[String], "ouverture")
	_game.factory.credits = 50000


func _use(game: Game) -> void:
	_game = game
	_orders = game.orders


func _run(seconds: float) -> void:
	for i: int in roundi(seconds / TICK):
		_game.simulation.advance(TICK)


func _wait_offer() -> void:
	for i: int in 2000:
		if _orders.phase == OrderSystem.OFFERED:
			return
		_game.simulation.advance(TICK)
	check(false, "aucune commande proposée")


func _give(amount: int) -> void:
	_game.factory.shared[_orders.item] = _game.factory.shared.get(_orders.item, 0) + amount


func test_no_market_no_order() -> void:
	_use(Game.new(_config, 3))
	_run(200.0)
	check_equal(_orders.phase, OrderSystem.PAUSE, "rien au chapitre 1")
	check(_game.upgrades.get_offered().is_empty(), "aucune amélioration non plus")


func test_offer_asks_for_something_known() -> void:
	_start(2)
	for i: int in 12:
		_wait_offer()
		check_equal(_orders.item, &"plate", "seules les plaques sont débloquées")
		var id: StringName = _orders.offer_id
		_run(66.0)
		check(_orders.offer_id != id, "pas deux fois de suite la même demande")


func test_ignored_offer_costs_nothing() -> void:
	_start(2)
	_wait_offer()
	var credits: int = _game.factory.credits
	_run(46.0)
	check_equal(_orders.phase, OrderSystem.PAUSE, "l'offre est partie")
	check_equal(_orders.kept + _orders.missed, 0, "sans trace")
	check_equal(_game.factory.credits, credits, "sans frais")
	check(not _orders.accept(), "trop tard pour accepter")


func test_kept_order_pays_and_calms() -> void:
	_start(2)
	_game.mistrust.value = 50.0
	_give(30)
	_wait_offer()
	check(_orders.accept(), "acceptée")
	check_equal(_orders.get_progress(), 0, "les livraisons d'avant ne comptent pas")
	var credits: int = _game.factory.credits
	var reward: int = _orders.get_reward()
	var mistrust: float = _game.mistrust.value
	_give(_orders.amount - 1)
	_run(1.0)
	check_equal(_orders.kept, 0, "il en manque une")
	_give(1)
	_run(0.2)
	check_equal(_orders.kept, 1, "tenue")
	check_equal(_game.factory.credits, credits + reward, "prime")
	check(_game.mistrust.value < mistrust - 2.0, "habitants rassurés")


func test_variety_pays_more() -> void:
	_start(4)
	_wait_offer()
	var plain: float = float(_orders.get_reward()) / _orders.amount / _game.factory.catalog.prices[_orders.item]
	check(absf(plain - 0.5) < 0.05, "première commande (%.2f)" % plain)
	_orders.last_item = _orders.item
	var first: StringName = _orders.item
	check(_orders.ask_another(), "autre demande")
	check(_orders.item != first and _orders.is_varied(), "autre ressource")
	check_equal(_orders.get_reward(), roundi(1.0 * _orders.amount * _game.factory.catalog.prices[_orders.item]), "prime de variété")
	_orders.accept()
	check(not _orders.ask_another(), "une commande acceptée ne s'échange plus")


func test_missed_order_disappoints() -> void:
	_start(2)
	_wait_offer()
	_orders.accept()
	var mistrust: float = _game.mistrust.value
	_run(_orders.get_duration() + 0.2)
	check_equal(_orders.missed, 1, "manquée")
	check(_game.mistrust.value > mistrust, "habitants déçus")


func test_orders_grow_up_to_a_limit() -> void:
	_start(2)
	_orders.kept = 100
	_wait_offer()
	check(_orders.amount in [36, 54, 72], "trois fois la demande de départ, pas plus (%d)" % _orders.amount)


func test_upgrade_is_paid_once() -> void:
	_start(2)
	_game.factory.credits = 450
	var speed: float = _game.factory.catalog.operator_speeds[Building.HUMAN]
	check(not _game.upgrades.buy(&"wide_coils"), "trop chère")
	check(not _game.upgrades.buy(&"deep_core"), "chapitre 4 seulement")
	check(_game.upgrades.buy(&"new_tools"), "achetée")
	check_equal(_game.factory.credits, 50, "payée")
	check_equal(_game.factory.catalog.operator_speeds[Building.HUMAN], speed * 1.25, "ouvriers plus rapides")
	_game.factory.credits = 5000
	check(not _game.upgrades.buy(&"new_tools"), "une seule fois")
	check_equal(FactoryCatalog.load_from_file().operator_speeds[Building.HUMAN], speed, "une nouvelle partie repart de zéro")


func test_every_upgrade_changes_something() -> void:
	_start(5)
	_run(0.2)
	var energy: int = _game.network.energy_produced
	var reach: float = _game.network.get_range(&"relay")
	for upgrade: Upgrade in _game.upgrades.upgrades:
		check(_game.upgrades.buy(upgrade.id), "achat de %s" % upgrade.id)
	_run(0.2)
	check_equal(_game.network.energy_produced, energy + 30, "noyau profond")
	check(_game.network.get_range(&"relay") > reach, "câbles plus longs")
	check_equal(_game.factory.catalog.repair_share, 0.25, "réparations")
	check(_game.mistrust.scar >= 3.0, "une part de l'inquiétude reste")


# Un câble plus long que la portée d'origine doit survivre à une reprise.
func test_orders_and_upgrades_are_saved() -> void:
	_start(3)
	_game.upgrades.buy(&"long_cables")
	check(_game.factory.place(&"relay", Vector2i(10, 6), 0) != null, "relais près du noyau")
	check(_game.factory.place(&"relay", Vector2i(18, 6), 0) != null, "relais à 8 cellules")
	_wait_offer()
	_orders.accept()
	_give(3)
	_run(1.0)
	SaveFile.write(_game.save_state(), PATH)
	var errors: Array[String] = []
	var copy: Game = Game.new(_config, 1, true, SaveFile.read(PATH, Game.SAVE_SCHEMA, errors))
	SaveFile.remove(PATH)
	check_equal(errors + copy.errors, [] as Array[String], "lecture")
	check_equal(copy.network.links.size(), _game.network.links.size(), "mêmes câbles")
	check_equal(copy.network.get_range(&"relay"), _game.network.get_range(&"relay"), "même portée")
	check_equal(copy.orders.get_progress(), 3, "même avancement")
	_run(300.0)
	for i: int in 3000:
		copy.simulation.advance(TICK)
	for key: String in ["orders", "upgrades"]:
		check_equal(JSON.stringify(copy.save_state()[key]), JSON.stringify(_game.save_state()[key]), "même suite : %s" % key)


# Une partie de la version 5 garde son objectif, même si d'autres ont été ajoutés avant lui.
func test_older_saves_keep_their_objective() -> void:
	var expected: Dictionary[int, StringName] = {
		4: &"first_circuits", 5: &"village_shift", 6: &"whole_village", 7: &"village_circuits",
	}
	_start(2)
	for old_index: int in expected:
		check_equal(_upgrade_from_five(old_index).story.get_objective().id, expected[old_index], "ancien rang %d" % old_index)
	check(_upgrade_from_five(8).story.is_finished(), "un chapitre terminé le reste")


func _upgrade_from_five(old_index: int) -> Game:
	var values: Dictionary = _game.save_state()
	values["story"]["objective"] = old_index
	values.erase("orders")
	values.erase("upgrades")
	values["version"] = 5
	var file: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(values))
	file.close()
	var errors: Array[String] = []
	var copy: Game = Game.new(_config, 1, true, SaveFile.read(PATH, Game.SAVE_SCHEMA, errors))
	SaveFile.remove(PATH)
	check_equal(errors + copy.errors, [] as Array[String], "lecture")
	return copy


func test_streak_restarts_after_a_missed_order() -> void:
	_start(2)
	for kept: bool in [true, true, false, true]:
		_wait_offer()
		_orders.accept()
		if kept:
			_give(_orders.amount)
		_run(1.0 if kept else _orders.get_duration() + 0.2)
	check_equal(_orders.kept, 3, "trois tenues")
	check_equal(_orders.streak, 1, "la série repart de zéro")
