extends Node
func _ready() -> void:
	for dossier in [0]:
		var g := Game.new(SimulationConfig.load_from_file(), 11); var f := g.factory
		f.locked.clear(); f.credits = 9000
		f.place(&"relay", Vector2i(7,2), 0); f.place(&"relay", Vector2i(6,7), 0)
		for y in [3,4,9,10]:
			f.place(&"extractor", Vector2i(3,y), 0); f.place(&"smelter", Vector2i(9,y), 0)
		for b in f.buildings.values(): f.break_building(b.id) if b.is_machine() else null
		f.credits = 0
		for m in 6:
			for i in 600: g.simulation.advance(.1)
			print("min ", m + 1, " credits ", f.credits)
	get_tree().quit()
