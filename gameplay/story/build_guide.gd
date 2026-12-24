class_name BuildGuide
extends RefCounted
## Guide du premier chapitre : lit l'usine telle qu'elle est et propose le prochain geste. Ne construit jamais rien.
##
## Si la personne pose les choses ailleurs, le guide repart de là. Si elle bâtit à sa façon (répartiteurs, plusieurs
## lignes), il se tait plutôt que de donner un mauvais conseil.

const TEXTS_PATH: String = "res://narration/guide.json"
const TEXTS_SCHEMA: Dictionary = {"steps": {JsonFile.ANY: TYPE_STRING}}
const EXTRACTOR: StringName = &"extractor"
const SMELTER: StringName = &"smelter"
const RELAY: StringName = &"relay"
const CONVEYOR: StringName = &"conveyor"
const NO_CELL: Vector2i = Vector2i(-1, -1)
const QUARTERS: int = 4

# Prix d'un tracé, en cellules : un virage de moins vaut un petit détour, et l'on évite de retourner une pièce déjà posée.
const STEP_PRICE: int = 1
const TURN_PRICE: int = 3
const RETURN_PRICE: int = 12
const DEPOSIT_PRICE: int = 4

var errors: Array[String] = []

var _story: StorySystem
var _factory: FactorySystem
var _network: NetworkSystem
var _texts: Dictionary = {}
# Objectif -> fonction() -> GuideStep, ou null quand il n'y a rien à montrer.
var _finders: Dictionary[StringName, Callable] = {
	&"wake_extractor": _guide_extractor,
	&"first_metal": _guide_line,
	&"first_plates": _guide_smelter,
	&"first_robot": _guide_robot,
}


## Ligne qui part d'un extracteur, suivie de pièce en pièce.
class Line:
	var parts: Array[Building] = []
	var is_complete: bool = false
	## Vrai si elle passe par une pièce que le guide ne sait pas suivre.
	var is_custom: bool = false

	func has_type(type_id: StringName) -> bool:
		return parts.any(func(part: Building) -> bool: return part.type.id == type_id)


func _init(story: StorySystem, factory: FactorySystem, network: NetworkSystem) -> void:
	_story = story
	_factory = factory
	_network = network
	_texts = JsonFile.load_dictionary(TEXTS_PATH, TEXTS_SCHEMA, errors).get("steps", {})


## Vrai pendant les objectifs que le guide accompagne.
func is_active() -> bool:
	var objective: Objective = _story.get_objective()
	return objective != null and _finders.has(objective.id)


## Prochain geste, ou null : guide terminé, ou plus rien à faire qu'attendre.
func get_step() -> GuideStep:
	if not is_active():
		return null
	var step: GuideStep = _finders[_story.get_objective().id].call()
	return null if step == null else _check_price(step)


func get_text(step: GuideStep) -> String:
	return _texts.get(String(step.id), "")


func _check_price(step: GuideStep) -> GuideStep:
	var price: int = 0
	if step.id == GuideStep.ROBOT:
		price = _factory.catalog.operator_costs[Building.ROBOT]
	elif step.id == GuideStep.MAKE_ROOM:
		price = _factory.catalog.types[SMELTER].cost
	elif step.type_id != &"":
		price = _factory.catalog.types[step.type_id].cost
	if price <= _factory.credits:
		return step
	var wait: GuideStep = GuideStep.new(GuideStep.SAVE_UP)
	wait.price = price
	return wait


# --- Un guide par objectif ---

func _guide_extractor() -> GuideStep:
	var deposits: Array[Vector2i] = _find_free_deposits()
	var best: GuideStep = null
	var best_distance: float = INF
	for cell: Vector2i in deposits:
		var target: Building = _network.find_link_target(EXTRACTOR, cell)
		var turn: int = _find_free_turn(cell)
		if target == null or not _network.is_online(target) or turn < 0:
			continue
		var distance: float = cell.distance_to(target.cell)
		if distance < best_distance:
			best_distance = distance
			best = GuideStep.new(GuideStep.EXTRACTOR, EXTRACTOR).add(cell, turn)
	return best if best != null else _guide_relay(deposits)


func _guide_line() -> GuideStep:
	var line: Line = _find_line()
	if line == null:
		return _guide_extractor()
	return null if line.is_complete or line.is_custom else _continue_line(line)


func _guide_smelter() -> GuideStep:
	var line: Line = _find_line()
	if line == null:
		return _guide_extractor()
	if line.is_custom:
		return null
	if line.has_type(SMELTER):
		return null if line.is_complete else _continue_line(line)
	if not line.is_complete:
		return _continue_line(line, true)
	var place: Building = _find_smelter_place(line)
	if place != null:
		return GuideStep.new(GuideStep.MAKE_ROOM).add(place.cell, place.rotation_steps)
	var cells: Array[Vector2i] = []
	for part: Building in line.parts:
		if part.is_belt():
			cells.append(part.cell)
	return _guide_relay(cells)


func _guide_robot() -> GuideStep:
	for building: Building in _factory.buildings.values():
		if building.is_machine() and building.operator == Building.HUMAN and not building.type.human_only and _network.is_online(building):
			return GuideStep.new(GuideStep.ROBOT).add(building.cell, building.rotation_steps)
	return null


# --- Réseau ---

# Relais qui met une des cellules à portée, à mi-chemin du réseau ; sinon, celui qui s'en approche le plus.
func _guide_relay(goals: Array[Vector2i]) -> GuideStep:
	if goals.is_empty():
		return null
	var best: Vector2i = NO_CELL
	var best_score: float = INF
	var reach: float = _network.get_range(RELAY)
	for y: int in _factory.zone.size.y:
		for x: int in _factory.zone.size.x:
			var cell: Vector2i = Vector2i(x, y)
			if not _is_free(cell) or _factory.zone.get_deposit(cell) != &"":
				continue
			var target: Building = _network.find_link_target(RELAY, cell)
			if target == null or not _network.is_online(target):
				continue
			var gap: float = INF
			for goal: Vector2i in goals:
				gap = minf(gap, cell.distance_to(goal))
			var score: float = maxf(gap, cell.distance_to(target.cell)) if gap <= reach else gap + reach * reach
			if score < best_score:
				best_score = score
				best = cell
	return null if best == NO_CELL else GuideStep.new(GuideStep.RELAY, RELAY).add(best)


func _is_free(cell: Vector2i) -> bool:
	return _factory.zone.contains(cell) and _factory.get_building_at(cell) == null


func _find_free_deposits() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y: int in _factory.zone.size.y:
		for x: int in _factory.zone.size.x:
			var cell: Vector2i = Vector2i(x, y)
			if _is_free(cell) and _factory.zone.get_deposit(cell) == _factory.catalog.types[EXTRACTOR].deposit:
				cells.append(cell)
	return cells


# Sens dans lequel la sortie donne sur une cellule libre, hors du gisement ; -1 s'il n'y en a pas.
func _find_free_turn(cell: Vector2i) -> int:
	for turn: int in QUARTERS:
		var front: Vector2i = cell + Building.DIRECTIONS[turn]
		if _is_free(front) and _factory.zone.get_deposit(front) == &"":
			return turn
	return -1


# --- Ligne ---

# La ligne la plus avancée : complète, puis avec fonderie, puis la plus longue. Null sans extracteur branché.
func _find_line() -> Line:
	_factory.update_layout()
	var best: Line = null
	var best_score: int = -1
	for building: Building in _factory.buildings.values():
		if building.type.id != EXTRACTOR or not _network.is_online(building):
			continue
		var line: Line = _trace(building)
		var longest: int = _factory.zone.size.x * _factory.zone.size.y
		var score: int = line.parts.size() + longest * (int(line.is_complete) + 2 * int(line.has_type(SMELTER)))
		if score > best_score:
			best_score = score
			best = line
	return best


func _trace(start: Building) -> Line:
	var line: Line = Line.new()
	var part: Building = start
	while part != null and part not in line.parts:
		line.parts.append(part)
		if part.type.output_sides.size() > 1 or part.is_gate() or part.is_refused:
			line.is_custom = true
			return line
		part = part.exits.get(Building.FRONT)
		if part != null and part.type.kind == BuildingType.Kind.DELIVERY:
			line.is_complete = true
			return line
	# Une boucle ne mène nulle part.
	line.is_custom = part != null
	return line


# `with_smelter` : la fonderie prend la première place à portée du réseau.
func _continue_line(line: Line, with_smelter: bool = false) -> GuideStep:
	var tail: Building = line.parts.back()
	var route: GuideStep = _find_route(tail)
	if route == null:
		return null
	if route.turns[0] != tail.rotation_steps:
		return GuideStep.new(GuideStep.TURN).add(tail.cell, route.turns[0])
	var step: GuideStep = GuideStep.new(GuideStep.LINE, CONVEYOR)
	for i: int in range(1, route.cells.size()):
		if with_smelter and _can_power(route.cells[i]):
			if i == 1:
				return GuideStep.new(GuideStep.SMELTER, SMELTER).add(route.cells[i], route.turns[i])
			break
		step.add(route.cells[i], route.turns[i])
	return null if step.cells.is_empty() else step


func _can_power(cell: Vector2i) -> bool:
	var target: Building = _network.find_link_target(SMELTER, cell)
	return target != null and _network.is_online(target)


# Tapis droit, entre deux tapis du même sens, le plus près d'un relais ou du noyau.
func _find_smelter_place(line: Line) -> Building:
	var best: Building = null
	var best_distance: float = INF
	for i: int in range(1, line.parts.size() - 1):
		var part: Building = line.parts[i]
		var is_straight: bool = part.is_belt() and line.parts[i - 1].rotation_steps == part.rotation_steps \
				and line.parts[i + 1].rotation_steps == part.rotation_steps
		if not is_straight or not _can_power(part.cell):
			continue
		var distance: float = part.cell.distance_to(_network.find_link_target(SMELTER, part.cell).cell)
		if distance < best_distance:
			best_distance = distance
			best = part
	return best


# Tracé le moins cher de `tail` à la livraison : `tail` d'abord, puis chaque cellule à remplir, avec son sens.
# Null si rien ne passe. Un état est une cellule et le sens dans lequel on en sort.
func _find_route(tail: Building) -> GuideStep:
	var prices: Dictionary[Vector3i, int] = {}
	var origins: Dictionary[Vector3i, Vector3i] = {}
	var waiting: Array[Array] = []
	for turn: int in QUARTERS:
		var state: Vector3i = Vector3i(tail.cell.x, tail.cell.y, turn)
		prices[state] = 0 if turn == tail.rotation_steps else RETURN_PRICE
		_queue(waiting, prices[state], state)
	var price: int = 0
	while price < waiting.size():
		if waiting[price].is_empty():
			price += 1
			continue
		var state: Vector3i = waiting[price].pop_back()
		if prices[state] < price:
			continue
		var next: Vector2i = Vector2i(state.x, state.y) + Building.DIRECTIONS[state.z]
		var building: Building = _factory.get_building_at(next)
		if building != null and _can_end_at(building, state.z):
			return _read_route(state, origins)
		if not _is_free(next):
			continue
		for turn: int in QUARTERS:
			if (turn + 2) % QUARTERS == state.z:
				continue
			var after: Vector3i = Vector3i(next.x, next.y, turn)
			var total: int = price + STEP_PRICE + (0 if turn == state.z else TURN_PRICE) \
					+ (0 if _factory.zone.get_deposit(next) == &"" else DEPOSIT_PRICE)
			if total < prices.get(after, total + 1):
				prices[after] = total
				origins[after] = state
				_queue(waiting, total, after)
	return null


# Un point de livraison, ou un bout de ligne sans amont qui y mène déjà : après un démontage, on rejoint la suite.
func _can_end_at(building: Building, turn: int) -> bool:
	if building.type.kind == BuildingType.Kind.DELIVERY:
		return true
	return building.is_belt() and building.feeders.is_empty() and building.rotation_steps != (turn + 2) % QUARTERS \
			and _trace(building).is_complete


# `waiting` : une pile par prix.
func _queue(waiting: Array[Array], price: int, state: Vector3i) -> void:
	while waiting.size() <= price:
		waiting.append([])
	waiting[price].append(state)


func _read_route(last: Vector3i, origins: Dictionary[Vector3i, Vector3i]) -> GuideStep:
	var states: Array[Vector3i] = [last]
	while origins.has(states.back()):
		states.append(origins[states.back()])
	states.reverse()
	var route: GuideStep = GuideStep.new(GuideStep.LINE, CONVEYOR)
	for state: Vector3i in states:
		route.add(Vector2i(state.x, state.y), state.z)
	return route
