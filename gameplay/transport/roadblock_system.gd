class_name RoadblockSystem
extends SimulationSystem
## Barrages routiers de la milice, à partir du chapitre de la ville.
##
## Un barrage ferme une cellule de la route d'une ligne : les camions attendent devant, dans les deux sens. Le joueur
## attend son départ, paie ou force. Un pylône armé garde les cellules à sa portée. Pendant une vague de
## l'offensive, la route reste fermée jusqu'à la fin de la vague, sauf si le joueur force.

const DEFAULT_PATH: String = "res://data/roadblocks.json"
const SCHEMA: Dictionary = {
	"first_seconds": TYPE_FLOAT,
	"rest_seconds": TYPE_FLOAT,
	"hold_seconds": TYPE_FLOAT,
	"dock_margin": TYPE_FLOAT,
	"truck_margin": TYPE_FLOAT,
	"tight_margin": TYPE_FLOAT,
	"crowded_seconds": TYPE_FLOAT,
	"price": TYPE_FLOAT,
	"price_per_mistrust": TYPE_FLOAT,
	"price_growth": TYPE_FLOAT,
	"paid_mistrust": TYPE_FLOAT,
	"forced_mistrust": TYPE_FLOAT,
	"forced_scar": TYPE_FLOAT,
}
const SAVE_SCHEMA: Dictionary = {
	"is_active": TYPE_BOOL, "phase": TYPE_STRING, "time_left": TYPE_FLOAT, "cell": JsonFile.CELL,
	"ended": TYPE_FLOAT, "paid": TYPE_FLOAT, "forced": TYPE_FLOAT, "waves": TYPE_FLOAT,
	"is_wave_forced": TYPE_BOOL, "random": TYPE_STRING,
}

## Route libre, barrage de la milice, ou route fermée par une vague.
const OPEN: StringName = &"open"
const BLOCKED: StringName = &"blocked"
const WAVE: StringName = &"wave"
const PHASES: Array[StringName] = [OPEN, BLOCKED, WAVE]
## Plus large que cela, une route est une cour : les camions y tourneraient autour du barrage.
const WIDEST_ROAD: int = 2
const DOCKED_ROOM: float = 0.5

## Fins d'un barrage. AVOIDED : les pylônes gardaient toute la route, personne n'est venu.
## CROWDED : trop de camions à la file, aucun endroit où poser une barrière.
const LEFT: StringName = &"left"
const PAID: StringName = &"paid"
const FORCED: StringName = &"forced"
const AVOIDED: StringName = &"avoided"
const CROWDED: StringName = &"crowded"

var phase: StringName = OPEN
## Secondes avant le prochain barrage, ou avant que celui-ci s'en aille. Négatif : il cherche une place depuis ce temps.
var time_left: float = 0.0
## Cellule fermée, ou TransportSystem.NO_CELL.
var cell: Vector2i = TransportSystem.NO_CELL
## Vrai une fois que l'histoire a lancé les barrages.
var is_active: bool = false
## Barrages finis, de n'importe quelle façon. Les routes fermées par une vague n'en sont pas.
var ended: int = 0
var paid: int = 0
var forced: int = 0
## Vagues qui ont fermé la route.
var waves: int = 0
var errors: Array[String] = []

var _factory: FactorySystem
var _transport: TransportSystem
var _mistrust: MistrustSystem
var _militia: MilitiaSystem
var _offensive: OffensiveSystem
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _values: Dictionary
# Une route forcée le reste jusqu'à la fin de la vague.
var _is_wave_forced: bool = false


func _init(factory: FactorySystem, transport: TransportSystem, mistrust: MistrustSystem, militia: MilitiaSystem,
		offensive: OffensiveSystem, random_seed: int, path: String = DEFAULT_PATH) -> void:
	_factory = factory
	_transport = transport
	_mistrust = mistrust
	_militia = militia
	_offensive = offensive
	_random.seed = random_seed
	_values = JsonFile.load_dictionary(path, SCHEMA, errors)
	if errors.is_empty():
		time_left = _values["first_seconds"]


func step(_tick: int, tick_duration: float) -> void:
	if not _militia.is_present():
		return
	if _offensive.phase == OffensiveSystem.WAVE:
		_close_for_wave()
		return
	_is_wave_forced = false
	if phase == WAVE:
		_reopen()
	elif phase == BLOCKED and not _is_on_a_line(cell):
		# La ligne a été fermée ou déplacée : il n'y a plus rien à barrer.
		_end(LEFT)
	elif phase == BLOCKED or (is_active and _has_road_line()):
		time_left -= tick_duration
		if time_left <= 0.0:
			_change()


## Lance les barrages. Sans effet s'ils ont déjà commencé.
func start() -> void:
	if not is_active:
		is_active = true
		time_left = _values["first_seconds"]


func is_blocked() -> bool:
	return phase != OPEN


## Crédits demandés pour laisser passer : la peur les fait monter, et chaque paiement aussi.
func get_price() -> int:
	return roundi(_values["price"] + _values["price_per_mistrust"] * _mistrust.value + _values["price_growth"] * paid)


func get_forced_mistrust() -> float:
	return _values["forced_mistrust"]


## Paie le passage. Renvoie false sans barrage, sans argent, ou pendant une vague : personne n'y négocie.
func pay() -> bool:
	if phase != BLOCKED or not _factory.spend(get_price()):
		return false
	paid += 1
	_mistrust.add(_values["paid_mistrust"])
	_end(PAID)
	return true


## Force le passage : immédiat, mais la méfiance augmente, en partie pour toujours.
func force() -> bool:
	if phase == OPEN:
		return false
	forced += 1
	_mistrust.add_scar(_values["forced_scar"])
	_mistrust.add(_values["forced_mistrust"])
	if phase == WAVE:
		_is_wave_forced = true
		_reopen()
		Events.roadblock_ended.emit(FORCED)
	else:
		_end(FORCED)
	return true


# --- Déroulement ---

func _change() -> void:
	if phase == BLOCKED:
		_end(LEFT)
		return
	var cells: Array[Vector2i] = _find_cells(true)
	if not cells.is_empty():
		_block(BLOCKED, cells)
		time_left = _values["hold_seconds"]
	elif not _find_cells(false).is_empty():
		_end(AVOIDED)
	elif time_left <= -_values["crowded_seconds"]:
		# Une file de camions arrêtés ne laisse jamais de creux : l'histoire ne doit pas l'attendre.
		_end(CROWDED)


func _close_for_wave() -> void:
	if phase == WAVE or _is_wave_forced:
		return
	var cells: Array[Vector2i] = [cell]
	if phase == OPEN:
		cells = _find_cells(true)
	if not cells.is_empty():
		waves += 1
		_block(WAVE, cells)


func _block(new_phase: StringName, cells: Array[Vector2i]) -> void:
	phase = new_phase
	cell = cells[_random.randi() % cells.size()]
	_transport.blocked_cell = cell
	Events.road_blocked_changed.emit(cell, true)


func _end(result: StringName) -> void:
	ended += 1
	if phase != OPEN:
		_reopen()
	time_left = _values["rest_seconds"]
	Events.roadblock_ended.emit(result)


func _reopen() -> void:
	var old_cell: Vector2i = cell
	phase = OPEN
	time_left = _values["rest_seconds"]
	cell = TransportSystem.NO_CELL
	_transport.blocked_cell = cell
	Events.road_blocked_changed.emit(old_cell, false)


# Cellules de route où un barrage peut se poser : loin des quais et des camions, hors des cours s'il y a le choix.
# `avoids_pylons` : hors de portée des pylônes armés. Sans lui, la liste compte aussi les cellules qu'ils gardent.
func _find_cells(avoids_pylons: bool) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for line: TransportLine in _transport.lines:
		# La milice ne barre que la route.
		if line.is_rail:
			continue
		# Une route courte se barre en son milieu.
		var margin: int = mini(int(_values["dock_margin"]), (line.road.size() - 1) / 2)
		for index: int in range(margin, line.road.size() - margin):
			var place: Vector2i = line.road[index]
			if not place in found and _is_clear(place, margin) and not (avoids_pylons and _militia.is_guarded(place)):
				found.append(place)
	var narrow: Array[Vector2i] = found.filter(_is_narrow)
	return found if narrow.is_empty() else narrow


func _is_narrow(place: Vector2i) -> bool:
	return [Vector2i.RIGHT, Vector2i.DOWN].any(func(way: Vector2i) -> bool:
		var width: int = 1
		for side: Vector2i in [way, -way]:
			var other: Vector2i = place + side
			while width <= WIDEST_ROAD and _factory.zone.roads.has(other):
				width += 1
				other += side
		return width <= WIDEST_ROAD)


# Un camion à quai est à `dock_margin` cellules : il ne doit pas compter comme trop près.
func _is_clear(place: Vector2i, dock_margin: int) -> bool:
	var margin: float = minf(_values["truck_margin"], dock_margin - DOCKED_ROOM)
	if phase == OPEN and time_left < 0.0:
		# Faute de mieux, entre deux camions qui se suivent.
		margin = minf(margin, _values["tight_margin"])
	return _transport.lines.all(func(line: TransportLine) -> bool: return line.is_clear(place, margin))


func _has_road_line() -> bool:
	return _transport.lines.any(func(line: TransportLine) -> bool: return not line.is_rail)


func _is_on_a_line(place: Vector2i) -> bool:
	return _transport.lines.any(func(line: TransportLine) -> bool: return line.road.has(place))


# --- Sauvegarde ---

func save_state() -> Dictionary:
	return {
		"is_active": is_active, "phase": phase, "time_left": time_left, "cell": [cell.x, cell.y],
		"ended": ended, "paid": paid, "forced": forced, "waves": waves,
		"is_wave_forced": _is_wave_forced, "random": str(_random.state),
	}


## À charger après les lignes de camions.
func load_state(values: Dictionary, load_errors: Array[String]) -> void:
	phase = StringName(values["phase"])
	cell = JsonFile.to_cell(values["cell"])
	if not phase in PHASES or (phase != OPEN and not _factory.zone.roads.has(cell)):
		load_errors.append("barrage impossible")
		return
	is_active = values["is_active"]
	time_left = maxf(values["time_left"], -_values["crowded_seconds"])
	ended = maxi(int(values["ended"]), 0)
	paid = maxi(int(values["paid"]), 0)
	forced = maxi(int(values["forced"]), 0)
	waves = maxi(int(values["waves"]), 0)
	_is_wave_forced = values["is_wave_forced"]
	_random.state = String(values["random"]).to_int()
	_transport.blocked_cell = cell
