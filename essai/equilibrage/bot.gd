extends Node
# Joue le chapitre 1 et y construit les 8 lignes possibles, un geste toutes les PAS secondes.
var g: Game
var f: FactorySystem
var pas := float(OS.get_environment("PAS")) if OS.get_environment("PAS") != "" else 4.0
var robots := OS.get_environment("ROBOTS") != "0"
var clock := 0.0
var earned := {}
var gen := [Vector2i(8,0),Vector2i(9,0),Vector2i(11,0),Vector2i(12,0),Vector2i(5,0),Vector2i(6,0),Vector2i(5,6),Vector2i(8,6),Vector2i(8,7),Vector2i(12,6),Vector2i(12,7)]
var last_log := 0
var spent_wait := 0.0
var bilan := []
func run(s: float) -> void:
	for i in roundi(s * 10):
		g.simulation.advance(0.1)
		if g.simulation.tick % 100 == 0:
			for l in g.network.links.values(): g.network.repair_link(l.id)
			for b in f.buildings.values(): if b.is_broken(): f.repair_building(b.id)
		if g.simulation.tick % 1200 == 0:
			bilan.append("%d min: %d cr, %d plaques/min, mef %d, %d mach" % [g.simulation.tick / 600, f.credits, g.stats.get_delivered(&"plate"), roundi(g.mistrust.value), f.count_operators(&"human") + f.count_operators(&"robot")])
func pay(cost: int) -> bool:
	var n := 0
	while f.credits < cost:
		run(0.5); spent_wait += .5; n += 1
		if n > 7200: print("BLOQUE cout ", cost, " cr ", f.credits, " tick ", g.simulation.tick); return false
	return true
func put(t: StringName, c: Vector2i, r := 0) -> void:
	var n := 0
	while f.locked.has(t):
		run(0.5); n += 1
		if n > 7200: print("VERROU ", t); return
	if not pay(f.catalog.types[t].cost): return
	if f.place(t, c, r) == null: print("refus ", t, c, f.check_placement(t, c))
	run(pas)
func belt(a: Vector2i, n: int, r: int) -> void:
	pay(n * f.catalog.types[&"conveyor"].cost)
	for i in n: if f.place(&"conveyor", a + Building.DIRECTIONS[r] * i, r) == null: print("refus tapis ", a + Building.DIRECTIONS[r] * i)
	run(pas)
func energy(need: int) -> void:
	g.network.update_network()
	while g.network.energy_produced < g.network.energy_used + need and not gen.is_empty(): put(&"generator", gen.pop_front()); g.network.update_network()
func robot(c: Vector2i) -> void:
	if not robots: return
	energy(1); pay(f.catalog.operator_costs[&"robot"]); f.set_operator(f.get_building_at(c).id, &"robot"); run(pas)
func goal_reached(id: StringName) -> void:
	var n := 0
	while g.story.completed_ticks.get(id, -1) < 0 and n < 7200: run(0.5); n += 1
	if n >= 7200: print("jamais ", id)
func _ready() -> void:
	seed(3)
	g = Game.new(SimulationConfig.load_from_file(), 11); f = g.factory
	put(&"relay", Vector2i(7,2)); put(&"extractor", Vector2i(3,4))
	belt(Vector2i(4,4), 9, 0); belt(Vector2i(13,4),3,0); belt(Vector2i(16,4), 2, 1); belt(Vector2i(16,6), 5, 0)
	goal_reached(&"first_metal")
	f.remove(f.get_building_at(Vector2i(9,4)).id); put(&"smelter", Vector2i(9,4))
	goal_reached(&"first_plates"); 
	if robots: robot(Vector2i(3,4)); robot(Vector2i(9,4))
	# ligne 2
	line(Vector2i(3,9), 0, 9); belt(Vector2i(10,9), 11, 0); belt(Vector2i(21,9), 3, 3)
	robot(Vector2i(3,9)); robot(Vector2i(9,9))
	line(Vector2i(3,3), 0, 3); belt(Vector2i(10,3), 11, 0); belt(Vector2i(21,3), 3, 1)
	robot(Vector2i(3,3)); robot(Vector2i(9,3))
	line(Vector2i(3,10), 0, 10); belt(Vector2i(10,10), 12, 0); belt(Vector2i(22,10), 4, 3); belt(Vector2i(22,6), 1, 2)
	robot(Vector2i(3,10)); robot(Vector2i(9,10))
	for row in [[2,3,2,3,3],[2,4,5,1,4],[2,9,8,3,9],[2,10,11,1,10]]:
		var y: int = row[2]
		energy(3); put(&"extractor", Vector2i(row[0], row[1]), row[3])
		if y == 2:
			belt(Vector2i(2,2), 5, 0); belt(Vector2i(7,1), 1, 0)
		else: belt(Vector2i(2,y), 7, 0)
		if y == 2:
			# le relais (7,2) barre la rangee : on passe par la rangee 1
			f.remove(f.get_building_at(Vector2i(6,2)).id); belt(Vector2i(6,2),1,3); belt(Vector2i(6,1),1,0); belt(Vector2i(8,1),1,1); belt(Vector2i(8,2),1,0)
		put(&"smelter", Vector2i(9,y))
		belt(Vector2i(10,y), 3, 0)
		belt(Vector2i(13,y), 1, 1 if y < row[4] else 3)
		f.remove(f.get_building_at(Vector2i(13,row[4])).id); put(&"merger_3", Vector2i(13,row[4]))
		robot(Vector2i(row[0],row[1])); robot(Vector2i(9,y))
	var fini := g.simulation.tick
	if g.story.is_finished(): print("chapitre 1 fini AVANT l'usine pleine")
	run(300)
	var last := 0
	for id in g.story.completed_ticks: print("  %-14s %.1f min" % [id, g.story.completed_ticks[id] / 600.0])
	print("PAS ", pas, " robots ", robots, " usine pleine a %.1f min" % (fini / 600.0), " attente argent %.1f min" % (spent_wait / 60), " fini ", g.story.is_finished(), " energie ", g.network.energy_used, "/", g.network.energy_produced)
	print("\n".join(bilan))
	get_tree().quit()
func line(c: Vector2i, r: int, y: int) -> void:
	if y > 6 and f.get_building_at(Vector2i(6,7)) == null: 
		energy(1); put(&"relay", Vector2i(6,7))
	energy(3); put(&"extractor", c, r); belt(Vector2i(4,y), 5, 0); put(&"smelter", Vector2i(9,y))
