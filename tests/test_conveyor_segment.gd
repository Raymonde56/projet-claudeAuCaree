extends TestCase

const SPEED: int = 20
const SPACING: int = 40


func _make(cells: int) -> ConveyorSegment:
	var segment: ConveyorSegment = ConveyorSegment.new(1, SPEED, SPACING)
	segment.length = cells * ConveyorSegment.CELL_UNITS
	return segment


func test_item_reaches_exit_on_time() -> void:
	var segment: ConveyorSegment = _make(3)
	segment.push_back(&"metal")
	for i: int in 14:
		segment.advance()
	check(not segment.has_item_at_exit(), "trop tôt")
	segment.advance()
	check(segment.has_item_at_exit(), "300 unités à 20 par tick : 15 ticks")


## Compare le calcul par écarts à une simulation naïve, item par item, avec blocages aléatoires.
func test_matches_naive_simulation() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 42
	for run: int in 20:
		var cells: int = random.randi_range(1, 8)
		var segment: ConveyorSegment = _make(cells)
		var naive: Array[int] = []
		for tick: int in 300:
			var before: Array[int] = naive.duplicate()
			segment.advance()
			for i: int in naive.size():
				var limit: int = segment.length if i == 0 else naive[i - 1] - SPACING
				naive[i] = mini(naive[i] + SPEED, limit)
			check(Array(segment.get_positions()) == naive.map(func(p: int) -> float: return p), "positions, essai %d tick %d" % [run, tick])
			check(Array(segment.get_positions(0.0)) == before.map(func(p: int) -> float: return p), "interpolation, essai %d tick %d" % [run, tick])
			check(segment.has_item_at_exit() == (not naive.is_empty() and naive[0] == segment.length), "sortie")
			if segment.has_item_at_exit() and random.randf() < 0.3:
				segment.pop_front()
				naive.pop_front()
			var room: bool = naive.is_empty() or naive[-1] >= SPACING
			check(segment.has_room() == room, "place libre")
			if room and random.randf() < 0.5:
				segment.push_back(&"metal")
				naive.append(0)
