class_name TrialFloor
extends RefCounted
## Fausse simulation de la version test « Aiguillage » : juste de quoi voir les pièces travailler.
## Rien ici n'est destiné au jeu, la vraie logique est celle de l'Issue 62.

const DIRECTIONS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const SIZE: Vector2i = Vector2i(26, 16)
## Cellules par seconde.
const SPEED: float = 1.8
const SPACING: float = 0.42
## Écart entre deux objets à la sortie d'une source, en cellules.
const SOURCE_SPACING: float = 0.65
const STEP_SECONDS: float = 1.0 / 60.0
const MAX_STEPS: int = 40

var pieces: Dictionary[Vector2i, TrialPiece] = {}
## Augmente à chaque construction, démolition ou réglage.
var version: int = 0

var _time: float = 0.0
var _passes: int = 0


static func has_cell(cell: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, SIZE).has_point(cell)


## Une cellule vide, un tapis que la pièce remplace, ou la même pièce dans l'autre taille. Rien d'autre ne s'écrase.
func can_place(id: StringName, cell: Vector2i) -> bool:
	if not has_cell(cell) or not pieces.has(cell):
		return has_cell(cell)
	var old: TrialPiece = pieces[cell]
	if old.is_fixed or old.id == id:
		return false
	return old.id == TrialPiece.CONVEYOR or old.id.left(-1) == id.left(-1)


func can_remove(cell: Vector2i) -> bool:
	return pieces.has(cell) and not pieces[cell].is_fixed


func place(id: StringName, cell: Vector2i, steps: int) -> TrialPiece:
	var piece: TrialPiece = TrialPiece.new(id, cell, steps)
	pieces[cell] = piece
	_update_layout()
	return piece


func remove(cell: Vector2i) -> void:
	pieces.erase(cell)
	_update_layout()


func turn(piece: TrialPiece, steps: int) -> void:
	piece.steps = steps
	piece.items.clear()
	_update_layout()


func set_rule(piece: TrialPiece, side: int, rule: StringName) -> void:
	piece.rules[side] = rule
	version += 1


func advance(delta: float) -> void:
	_time += delta
	var count: int = 0
	while _time >= STEP_SECONDS and count < MAX_STEPS:
		_time -= STEP_SECONDS
		count += 1
		_step(STEP_SECONDS * SPEED)
	if count == MAX_STEPS:
		_time = 0.0


## Fait tourner l'essai d'avance : les tapis sont déjà remplis au premier regard.
func advance_all(seconds: float) -> void:
	for i: int in roundi(seconds / STEP_SECONDS):
		_step(STEP_SECONDS * SPEED)


# Un tapis droit prend par l'arrière. Sans rien derrière et un seul voisin de côté, il devient un virage.
func _update_layout() -> void:
	version += 1
	for piece: TrialPiece in pieces.values():
		if piece.id != TrialPiece.CONVEYOR:
			continue
		var side: int = JunctionMesh.BACK
		if not _is_fed(piece, side):
			var is_left: bool = _is_fed(piece, JunctionMesh.LEFT)
			if is_left != _is_fed(piece, JunctionMesh.RIGHT):
				side = JunctionMesh.LEFT if is_left else JunctionMesh.RIGHT
		if piece.inputs[0] != side:
			piece.inputs = [side]
			for item: TrialItem in piece.items:
				item.turn = piece.get_belt_turn()


func _is_fed(piece: TrialPiece, side: int) -> bool:
	var toward: int = piece.get_steps(side)
	var other: TrialPiece = pieces.get(piece.cell + DIRECTIONS[toward])
	return other != null and posmod(toward + 2 - other.steps, 4) in other.outputs


func _step(distance: float) -> void:
	# Cellule visée -> pièces dont un objet attend d'y entrer.
	var waiting: Dictionary[Vector2i, Array] = {}
	for piece: TrialPiece in pieces.values():
		if piece.id == TrialPiece.SOURCE:
			_feed(piece)
		var limit: float = 1.0
		for item: TrialItem in piece.items:
			var next: float = clampf(item.progress + distance, item.progress, maxf(limit, item.progress))
			item.is_moving = next > item.progress
			item.progress = next
			limit = next - SPACING
		if piece.items.is_empty() or piece.items[0].is_moving:
			piece.belt_offset = fposmod(piece.belt_offset + distance, 1.0)
		if not piece.items.is_empty() and piece.items[0].progress >= 1.0:
			var target: Vector2i = piece.cell + DIRECTIONS[piece.items[0].exit_steps]
			if not waiting.has(target):
				waiting[target] = []
			waiting[target].append(piece)
	for cell: Vector2i in waiting:
		if pieces.has(cell):
			_admit(pieces[cell], waiting[cell])


func _feed(source: TrialPiece) -> void:
	if not source.items.is_empty():
		return
	var item: TrialItem = TrialItem.new(source.cargo[source.cargo_index])
	item.exit_steps = source.steps
	item.progress = 1.0 - SOURCE_SPACING
	source.cargo_index = (source.cargo_index + 1) % source.cargo.size()
	source.items.append(item)


# Fait entrer un objet : celui du côté qui attend son tour depuis le plus longtemps.
func _admit(target: TrialPiece, givers: Array) -> void:
	if not _has_room(target):
		return
	var best: TrialPiece
	var best_side: int = 0
	for giver: TrialPiece in givers:
		var item: TrialItem = giver.items[0]
		var side: int = posmod(item.exit_steps + 2 - target.steps, 4)
		if not side in target.inputs or (not target.is_splitter() and not target.allows(side, item.resource)):
			continue
		if best == null or target.served.get(side, 0) < target.served.get(best_side, 0):
			best = giver
			best_side = side
	if best == null:
		return
	var moved: TrialItem = best.items[0]
	if target.id == TrialPiece.BIN:
		best.items.pop_front()
		return
	var exit_side: int = JunctionMesh.FRONT
	if target.is_splitter():
		exit_side = _choose_exit(target, moved.resource)
		if exit_side < 0:
			return
	_passes += 1
	target.served[exit_side if target.is_splitter() else best_side] = _passes
	best.items.pop_front()
	var heading: int = moved.exit_steps
	moved.exit_steps = target.get_steps(exit_side)
	moved.turn = ConveyorPath.get_turn(heading, moved.exit_steps)
	moved.progress = 0.0
	target.turns = Vector2i(moved.turn, target.turns.x)
	target.items.append(moved)


# Sortie permise et libre, servie il y a le plus longtemps. -1 : l'objet attend.
func _choose_exit(splitter: TrialPiece, resource: StringName) -> int:
	var best: int = -1
	for side: int in splitter.outputs:
		if not splitter.allows(side, resource) or not _is_exit_free(splitter, side):
			continue
		if best < 0 or splitter.served.get(side, 0) < splitter.served.get(best, 0):
			best = side
	return best


func _is_exit_free(splitter: TrialPiece, side: int) -> bool:
	var toward: int = splitter.get_steps(side)
	var next: TrialPiece = pieces.get(splitter.cell + DIRECTIONS[toward])
	if next == null or not posmod(toward + 2 - next.steps, 4) in next.inputs:
		return false
	return _has_room(next) or next.items.back().is_moving


func _has_room(piece: TrialPiece) -> bool:
	return piece.items.is_empty() or piece.items.back().progress >= SPACING
