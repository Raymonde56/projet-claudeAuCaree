extends Node
# Retombee de la mefiance depuis 70 %, sans aucun geste, selon la taille de l'usine (lignes de robots deja en place).
func _ready() -> void:
	for n in [1, 2, 4]:
		var g := Game.new(SimulationConfig.load_from_file(), 11); var f := g.factory
		f.locked.clear(); f.credits = 9000
		f.place(&"relay", Vector2i(7,2), 0); f.place(&"relay", Vector2i(6,7), 0)
		for c in [Vector2i(8,0),Vector2i(9,0),Vector2i(11,0),Vector2i(12,0)]: f.place(&"generator", c, 0)
		var rows := [4, 9, 3, 10]
		for i in n:
			var y: int = rows[i]
			f.place(&"extractor", Vector2i(3,y), 0)
			for x in range(4, 23): 
				if x != 9: f.place(&"conveyor", Vector2i(x,y), 0)
			f.place(&"smelter", Vector2i(9,y), 0)
		var path := {4: [[16,4,1],[16,5,1],[16,6,0],[17,6,0],[18,6,0],[19,6,0],[20,6,0]], 9: [[21,9,3],[21,8,3],[21,7,3]], 3: [[21,3,1],[21,4,1],[21,5,1]], 10: [[22,10,3],[22,9,3],[22,8,3],[22,7,3],[22,6,2]]}
		for i in n:
			for c in path[rows[i]]:
				var b = f.get_building_at(Vector2i(c[0],c[1]))
				if b: f.remove(b.id)
				f.place(&"conveyor", Vector2i(c[0],c[1]), c[2])
		for b in f.buildings.values(): if b.is_machine(): f.set_operator(b.id, &"robot")
		for i in 1200: g.simulation.advance(.1)
		g.mistrust.scar = 4.0; g.mistrust.value = 70.0
		var t := 0; var s := []
		while g.mistrust.value > 26.0 and t < 36000:
			if t % 100 == 0:
				for l in g.network.links.values(): g.network.repair_link(l.id)
				for b in f.buildings.values(): if b.is_broken(): f.repair_building(b.id)
			g.simulation.advance(.1); t += 1
		print("lignes ", n, " plaques/min ", g.stats.get_delivered(&"plate"), " : 70 -> 26 en %.1f min" % (t / 600.0))
	get_tree().quit()
