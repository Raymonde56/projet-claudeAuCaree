class_name ConveyorBelt
extends RefCounted
## État visuel d'un convoyeur. Il est gardé d'un tracé à l'autre, pour que rien ne saute quand on construit.

const NOT_PLACED: int = -1

var batch: InstanceBatch
var slot: int
## Décalage du motif ; pour un tapis arrêté, phase à laquelle il s'est figé.
var offset: float = 0.0
var moving: bool = true
## Trajet normal d'un item dans cette cellule : (virage, virage de la cellule précédente).
var entry: Vector2i = Vector2i.ZERO
## Sortie dessinée, en quarts de tour.
var exit_steps: int = NOT_PLACED
## Vrai si le trajet de chaque item est retenu : croisement, ou tracé modifié sous des items.
var tracked: bool = false
## Trajets retenus, du premier item de la cellule au dernier.
var paths: Array[Vector2i] = []
## Items dessinés dans cette cellule, et numéro de l'image où ils l'ont été.
var shown: int = 0
var shown_at: int = 0

# Trajet des items déjà présents quand le suivi a commencé, tant qu'ils n'ont pas été comptés.
var _older_entry: Vector2i = Vector2i.ZERO
var _older_pending: bool = false


## Donne le nouveau tracé. Les items déjà dans la cellule finissent le trajet qu'ils avaient commencé.
func set_layout(new_exit_steps: int, new_entry: Vector2i, is_junction: bool) -> void:
	if new_exit_steps != exit_steps:
		# Tapis neuf ou tourné : l'ancien trajet n'a plus de sens.
		exit_steps = new_exit_steps
		paths = []
		tracked = is_junction
		_older_entry = new_entry
		_older_pending = true
	elif not tracked and (is_junction or new_entry != entry):
		tracked = true
		_older_entry = entry
		_older_pending = true
	entry = new_entry


## Vrai tant qu'on ignore d'où viennent les items déjà présents.
func is_pending() -> bool:
	return _older_pending


## Met à jour les trajets retenus. `inside` : items dans la cellule, dont `entered` arrivés à ce tick.
func track(inside: int, entered: int, arrival: Vector2i) -> void:
	var kept: int = inside - entered
	# Les items sortent par l'avant de la file.
	if paths.size() > kept:
		paths = paths.slice(paths.size() - kept)
	while paths.size() < kept:
		paths.append(_older_entry if _older_pending else arrival)
	_older_pending = false
	for i: int in entered:
		paths.append(arrival)


## Arrête le suivi quand tous les items suivent de nouveau le trajet normal.
func release_if_settled() -> void:
	if paths.all(func(path: Vector2i) -> bool: return path == entry):
		tracked = false
		paths = []
