extends TestCase

const FRAME: float = 0.05
const TICK: float = 0.1
const MAX_TICKS: int = 2000
const CORE_CELL: Vector2i = Vector2i(2, 2)

var _factory: FactorySystem
var _network: NetworkSystem
var _sabotage: SabotageSystem
var _blackout: BlackoutSystem
var _effects: ThreatEffects
var _lamp_calls: int = 0


func _init() -> void:
	var zone: Zone = Zone.new()
	zone.size = Vector2i(20, 10)
	zone.start_credits = 100000
	zone.buildings.append({"type": &"core", "cell": CORE_CELL, "rotation": 0})
	zone.districts.append(District.new(&"west", "Ouest", Rect2i(0, 0, 10, 10)))
	_factory = FactorySystem.new(FactoryCatalog.load_from_file(), zone)
	_network = NetworkSystem.new(_factory)
	var mistrust: MistrustSystem = MistrustSystem.new()
	_sabotage = SabotageSystem.new(_factory, _network, mistrust, 1)
	_blackout = BlackoutSystem.new(_factory, _network, mistrust, 1)


func _show() -> void:
	_effects = ThreatEffects.new()
	_effects.feel = EffectsFeel.new()
	_effects.setup(_factory, _network, _sabotage, _blackout)


func _play(seconds: float, speed: float = 1.0) -> void:
	for i: int in roundi(seconds / FRAME):
		_effects.refresh(FRAME, speed)


func _wait_for_blackout(phase: BlackoutSystem.Phase) -> void:
	for i: int in MAX_TICKS:
		if _blackout.phase == phase:
			return
		_blackout.step(0, TICK)
	check(false, "la phase %d n'arrive jamais" % phase)


func test_wreck_spits_until_repaired() -> void:
	var smelter: Building = _factory.place(&"smelter", Vector2i(5, 2), 0)
	_show()
	_play(6.0)
	check_equal(_effects.sparks.launched, 0, "rien sur une machine en état")
	_factory.break_building(smelter.id)
	check(_effects.sparks.launched > 0 and _effects.debris.launched > 0 and _effects.dust.launched > 0, "éclat à la casse")
	_play(2.0)
	var after_break: int = _effects.sparks.launched
	_play(12.0)
	check(_effects.sparks.launched > after_break, "l'épave crache encore")
	var dust: int = _effects.dust.launched
	_factory.repair_building(smelter.id)
	check(_effects.dust.launched > dust, "la poussière tombe à la réparation")
	check_equal(_effects.machines.count_wrecks(), 0, "plus d'épave")
	_effects.free()


func test_removed_wreck_is_forgotten() -> void:
	var smelter: Building = _factory.place(&"smelter", Vector2i(5, 2), 0)
	_factory.break_building(smelter.id)
	_show()
	check_equal(_effects.machines.count_wrecks(), 1, "épave déjà là au chargement")
	_factory.remove(smelter.id)
	_play(8.0)
	check_equal(_effects.machines.count_wrecks(), 0, "épave démontée")
	_effects.free()


func test_hits_follow_the_saboteur() -> void:
	var smelter: Building = _factory.place(&"smelter", Vector2i(5, 2), 0)
	_show()
	var saboteur: Saboteur = Saboteur.new(1, Vector2i(4, 2))
	saboteur.state = Saboteur.BREAKING
	saboteur.building = smelter
	saboteur.work_left = 5.0
	_sabotage.saboteurs.append(saboteur)
	var hits: int = 0
	while saboteur.work_left > 0.0:
		var before: int = _effects.sparks.launched
		_effects.refresh(FRAME, 1.0)
		hits += 1 if _effects.sparks.launched > before else 0
		saboteur.work_left -= FRAME
	check_equal(hits, 6, "un coup toutes les 0,8 s pendant 5 s")
	_effects.free()


# Un milicien frappe comme un saboteur : mêmes étincelles, au point que donne sa vue.
func test_hits_follow_the_militia() -> void:
	var smelter: Building = _factory.place(&"smelter", Vector2i(5, 2), 0)
	_show()
	var militia: MilitiaSystem = Game.new(SimulationConfig.load_from_file(), 3, false).militia
	var man: Militiaman = Militiaman.new(9, Vector2i(4, 2))
	man.state = Militiaman.BREAKING
	man.building = smelter
	man.work_left = 5.0
	militia.squad.append(man)
	var asked: Array[int] = []
	_effects.machines.militia = militia
	_effects.machines.find_militia_hit_point = func(id: int, fallback: Vector3) -> Vector3:
		asked.append(id)
		return fallback
	var hits: int = 0
	while man.work_left > 0.0:
		var before: int = _effects.sparks.launched
		_effects.refresh(FRAME, 1.0)
		hits += 1 if _effects.sparks.launched > before else 0
		man.work_left -= FRAME
	check_equal(hits, 6, "un coup toutes les 0,8 s pendant 5 s")
	check_equal(asked, [9, 9, 9, 9, 9, 9] as Array[int], "point demandé à la vue de la milice")
	_effects.free()


func test_cut_cable_crackles_until_repaired() -> void:
	_factory.place(&"relay", Vector2i(5, 2), 0)
	_network.update_network()
	var link: NetworkLink = _network.links.values()[0]
	_show()
	_play(4.0)
	check_equal(_effects.sparks.launched, 0, "un câble intact est muet")
	_network.cut_link(link.id)
	var at_cut: int = _effects.sparks.launched
	_play(6.0)
	check(at_cut > 0 and _effects.sparks.launched > at_cut, "étincelles à la coupe, puis grésillement")
	_network.repair_link(link.id)
	_network.update_network()
	check_equal(_effects.cables.count_cuts(), 0, "réparé, il se tait")
	_effects.free()


func test_pause_freezes_effects() -> void:
	var smelter: Building = _factory.place(&"smelter", Vector2i(5, 2), 0)
	_show()
	_factory.break_building(smelter.id)
	var launched: int = _effects.sparks.launched
	_play(20.0, 0.0)
	check_equal(_effects.sparks.launched, launched, "rien ne part en pause")
	check_equal(_effects.sparks.speed_scale, 0.0, "les particules sont figées")
	_effects.free()


func test_district_goes_dark_lamp_by_lamp() -> void:
	var near: Building = _factory.place(&"relay", Vector2i(5, 2), 0)
	var outside: Building = _factory.place(&"relay", Vector2i(11, 2), 0)
	_network.update_network()
	_show()
	_effects.lamp_level_changed.connect(func(_id: int, _level: float) -> void: _lamp_calls += 1)
	check(_blackout.start_blackout(), "alerte lancée")
	_wait_for_blackout(BlackoutSystem.Phase.BLACKOUT)
	var districts: BlackoutEffects = _effects.districts
	_play(1.2)
	var dark: int = 0
	for value: float in districts._darkness:
		dark += 1 if value == 1.0 else 0
	check(dark > 0 and dark < districts._darkness.size(), "à mi-chemin, une partie seulement est éteinte : %d" % dark)
	_play(3.0)
	check_equal(districts.mode, BlackoutEffects.Mode.DARK, "quartier éteint")
	check_equal(districts.get_lamp_level(near.id), 0.0, "lampe éteinte")
	check_equal(districts.get_lamp_level(outside.id), 1.0, "hors du quartier, rien ne change")
	check_equal(districts.get_lamp_level(_factory.get_building_at(CORE_CELL).id), 1.0, "le noyau garde son courant")
	var newcomer: Building = _factory.place(&"relay", Vector2i(5, 5), 0)
	_play(FRAME)
	check_equal(districts.get_lamp_level(newcomer.id), 0.0, "un bâtiment posé dans le noir est éteint")
	_wait_for_blackout(BlackoutSystem.Phase.CALM)
	_play(3.0)
	check_equal(districts.mode, BlackoutEffects.Mode.LIT, "courant revenu")
	check_equal(districts.get_lamp_level(near.id), 1.0, "lampe rallumée")
	check(_lamp_calls > 1, "niveaux annoncés")
	_effects.free()


func test_previous_district_is_relit() -> void:
	_factory.zone.districts.append(District.new(&"east", "Est", Rect2i(10, 0, 10, 10)))
	var west: Building = _factory.place(&"relay", Vector2i(5, 2), 0)
	_factory.place(&"relay", Vector2i(11, 2), 0)
	_network.update_network()
	_show()
	_blackout.start_blackout()
	_blackout.district = _factory.zone.districts[0]
	_wait_for_blackout(BlackoutSystem.Phase.BLACKOUT)
	_play(4.0)
	check_equal(_effects.districts.get_lamp_level(west.id), 0.0, "ouest éteint")
	_wait_for_blackout(BlackoutSystem.Phase.CALM)
	_blackout.start_blackout()
	_blackout.district = _factory.zone.districts[1]
	_play(FRAME)
	check_equal(_effects.districts.get_lamp_level(west.id), 1.0, "ouest rallumé quand l'est est menacé")
	_effects.free()


func test_backup_generator_ends_the_warning() -> void:
	_factory.place(&"generator", Vector2i(5, 2), 0)
	_network.update_network()
	_show()
	_blackout.start_blackout()
	_play(FRAME)
	check_equal(_effects.districts.mode, BlackoutEffects.Mode.WARNING, "les lampes vacillent")
	_wait_for_blackout(BlackoutSystem.Phase.BLACKOUT)
	_play(FRAME)
	check_equal(_effects.districts.mode, BlackoutEffects.Mode.LIT, "le générateur tient le quartier")
	_effects.free()


func test_lamp_grid_covers_the_district() -> void:
	var feel: EffectsFeel = EffectsFeel.new()
	var grid: LampGrid = LampGrid.new(feel, Rect2i(8, 0, 8, 7), 3)
	var seen: Dictionary[int, bool] = {}
	for y: int in 7:
		for x: int in 8:
			seen[grid.find_patch(Vector2i(8 + x, y))] = true
	check_equal(seen.size(), grid.count(), "chaque parcelle couvre au moins une cellule")
	for patch: int in grid.count():
		check(grid.get_fall(patch, 0.0) == 0.0 and grid.get_fall(patch, grid.get_fall_duration()) == 1.0, "extinction complète, parcelle %d" % patch)
		check(grid.get_return(patch, 0.0) == 1.0 and grid.get_return(patch, grid.get_return_duration()) == 0.0, "retour complet, parcelle %d" % patch)
