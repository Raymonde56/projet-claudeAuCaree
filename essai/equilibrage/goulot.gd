extends Node
# Ce que rapporte un robot selon la machine où on le pose, sur une ligne extracteur + fonderie.
func _ready() -> void:
	for operators: String in ["HH", "RH", "HR", "RR"]:
		var g := Game.new(SimulationConfig.load_from_file(), 11); var f := g.factory
		f.locked.clear(); f.credits = 9000
		f.place(&"relay", Vector2i(7, 2), 0); f.place(&"generator", Vector2i(8, 0), 0)
		var a := f.place(&"extractor", Vector2i(3, 4), 0); var b := f.place(&"smelter", Vector2i(9, 4), 0)
		for x in range(4, 16): if x != 9: f.place(&"conveyor", Vector2i(x, 4), 0)
		for c in [[16,4,1],[16,5,1],[16,6,0],[17,6,0],[18,6,0],[19,6,0],[20,6,0]]: f.place(&"conveyor", Vector2i(c[0], c[1]), c[2])
		if operators[0] == "R": f.set_operator(a.id, &"robot")
		if operators[1] == "R": f.set_operator(b.id, &"robot")
		var plates := 0; var credits := 0
		for i in 9000:
			if i == 3000: plates = f.delivered.get(&"plate", 0); credits = f.credits
			g.mistrust.value = 10.0 # sans saboteur
			g.simulation.advance(.1)
		print("extracteur ", operators[0], " fonderie ", operators[1], " : %.1f plaques/min, %.0f credits/min net" % [(f.delivered[&"plate"] - plates) / 10.0, (f.credits - credits) / 10.0])
	get_tree().quit()
