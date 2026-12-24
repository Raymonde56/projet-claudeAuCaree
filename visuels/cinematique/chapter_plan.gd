class_name ChapterPlan
extends RefCounted
## Ce que montre la cinématique d'ouverture d'un chapitre, déduit de l'ancienne et de la nouvelle carte. Que des calculs.
##
##   carte agrandie   le portail s'ouvre, vu du dehors ; la caméra recule et découvre le quartier qui s'allume lampe par
##                    lampe, passe devant son bâtiment principal, puis rejoint la vue du jeu pendant que le jour se lève
##   même carte       (dernier chapitre) la lumière part du noyau et gagne toute la région ; des feux s'allument au loin

## Bâtiment vedette du nouveau quartier, du plus au moins parlant.
const HEROES: Array[StringName] = [&"barracks", &"dam", &"hall", &"market"]
const CORE: StringName = &"core"

const HOLD_START: float = 1.0
const OPEN_START: float = 1.7
const OPEN_END: float = 4.0
const LAMPS_START: float = 3.4
const LAMPS_END: float = 7.6
const DAWN_START: float = 9.6
const SINK_START: float = 10.4
const GAME_VIEW: float = 13.6

const GATE_HEIGHT: float = 0.62
const GATE_DISTANCE: float = 5.4
const GATE_PITCH: float = 9.0
const GATE_SIDE: float = 24.0
## Terrain dégagé voulu devant le portail, en cellules : profondeur, puis largeur de chaque côté.
const GATE_DEPTH: float = 9.0
const GATE_ROOM: float = 3.5
## Un bâtiment dans ce terrain vaut ce détour, en cellules.
const BLOCKED_COST: float = 6.0
const DISTRICT_DISTANCE: float = 15.0
const DISTRICT_PITCH: float = 31.0
const HERO_HEIGHT: float = 0.5
const HERO_DISTANCE: float = 6.5
const HERO_PITCH: float = 27.0
const HERO_YAW: float = 26.0

const CORE_HEIGHT: float = 0.8
const CORE_DISTANCE: float = 5.5
const CORE_PITCH: float = 33.0
const RISE_DISTANCE: float = 24.0
const REGION_DISTANCE: float = 42.0
const REGION_PITCH: float = 25.0
const FIRES_START: float = 7.0
const FIRES_END: float = 9.4
## Un feu par ville. Place le long du bord nord (part de la largeur), distance au bord en cellules.
const FIRES: Array[Vector2] = [Vector2(0.12, 13.0), Vector2(0.34, 19.0), Vector2(0.55, 14.0), Vector2(0.74, 20.0), Vector2(0.93, 13.0)]

var old_size: Vector2i
var new_size: Vector2i
## Vers le nouveau quartier, ou zéro si la carte ne grandit pas.
var outward: Vector2i = Vector2i.ZERO
## Milieu du portail, au sol.
var gate: Vector2
## Bâtiment montré de près.
var hero: Vector2
var track: CameraTrack = CameraTrack.new()
## Cellule -> instant où ses lampes s'allument.
var lamp_times: Dictionary[Vector2i, float] = {}
var fires: Array[Vector2] = []

var _wave_from: Vector2
var _wave_start: float
var _wave_pace: float


## `game_pitch` et `game_distance` : vue de départ du jeu, où la cinématique se termine.
func _init(old_zone: Zone, zone: Zone, game_pitch: float, game_distance: float) -> void:
	old_size = old_zone.size
	new_size = zone.size
	if new_size.x > old_size.x:
		outward = Vector2i.RIGHT
	elif new_size.y > old_size.y:
		outward = Vector2i.DOWN
	if outward == Vector2i.ZERO:
		_plan_region(zone)
	else:
		_plan_gate(zone)
	var center: Vector2 = Vector2(new_size - Vector2i.ONE) / 2.0
	track.add_key(GAME_VIEW, Vector3(center.x, 0.0, center.y), 0.0, game_pitch, game_distance)


func has_gate() -> bool:
	return outward != Vector2i.ZERO


## Instant où la lumière atteint cette cellule, pour les bâtiments posés par le joueur.
func get_wave_time(cell: Vector2i) -> float:
	return _wave_start + _wave_pace * _wave_from.distance_to(cell)


func _plan_gate(zone: Zone) -> void:
	var newcomers: Array[Vector2i] = []
	var rank: int = HEROES.size()
	var middle: Vector2 = Vector2.ZERO
	for entry: Dictionary in zone.buildings:
		var cell: Vector2i = entry["cell"]
		if Rect2i(Vector2i.ZERO, old_size).has_point(cell):
			continue
		newcomers.append(cell)
		middle += Vector2(cell)
		var place: int = HEROES.find(entry["type"])
		if place >= 0 and place < rank:
			rank = place
			hero = Vector2(cell)
	middle /= maxf(newcomers.size(), 1.0)
	if rank == HEROES.size() and not newcomers.is_empty():
		hero = Vector2(newcomers[0])
	gate = _place_gate((hero + middle) / 2.0, newcomers)
	_time_lamps(newcomers, gate, LAMPS_START, LAMPS_END)

	# Vu du dehors, le regard tourné vers l'usine.
	var facing: float = atan2(outward.x, outward.y)
	var side: float = deg_to_rad(GATE_SIDE)
	var target: Vector3 = Vector3(gate.x, GATE_HEIGHT, gate.y)
	track.add_key(0.0, target, facing - side, deg_to_rad(GATE_PITCH), GATE_DISTANCE)
	track.add_key(OPEN_START + 0.7, target, facing - side * 0.8, deg_to_rad(GATE_PITCH + 1.0), GATE_DISTANCE * 0.92)
	var district: Vector2 = gate.lerp(middle, 0.6)
	track.add_key(6.6, Vector3(district.x, 0.2, district.y), facing - side * 0.4, deg_to_rad(DISTRICT_PITCH), DISTRICT_DISTANCE)
	track.add_key(9.8, Vector3(hero.x, HERO_HEIGHT, hero.y), deg_to_rad(HERO_YAW), deg_to_rad(HERO_PITCH), HERO_DISTANCE)


# Au bord de l'ancienne carte, entre deux cellules, sans toucher aux coins : au plus près de la place voulue, là où
# aucune maison ne bouche la vue.
func _place_gate(wanted: Vector2, newcomers: Array[Vector2i]) -> Vector2:
	var along: int = 1 if outward.x != 0 else 0
	var best: Vector2 = Vector2.ZERO
	var best_cost: float = INF
	for step: int in range(4, old_size[along] - 5):
		var place: Vector2 = Vector2(old_size)
		place[along] = step + 0.5
		var cost: float = absf(place[along] - wanted[along])
		for cell: Vector2i in newcomers:
			var offset: Vector2 = Vector2(cell) - place
			if absf(offset[along]) < GATE_ROOM and offset[1 - along] < GATE_DEPTH:
				cost += BLOCKED_COST * (1.0 - offset[1 - along] / (GATE_DEPTH * 2.0))
		if cost < best_cost:
			best_cost = cost
			best = place
	return best


func _plan_region(zone: Zone) -> void:
	var cells: Array[Vector2i] = []
	var core: Vector2 = Vector2.ZERO
	for entry: Dictionary in zone.buildings:
		if entry["type"] == CORE:
			core = Vector2(entry["cell"])
		cells.append(entry["cell"])
	_time_lamps(cells, core, OPEN_START, LAMPS_END - 1.0)
	for fire: Vector2 in FIRES:
		fires.append(Vector2(fire.x * new_size.x, -fire.y))
	var center: Vector2 = Vector2(new_size) / 2.0
	track.add_key(0.0, Vector3(core.x, CORE_HEIGHT, core.y), -0.5, deg_to_rad(CORE_PITCH), CORE_DISTANCE)
	track.add_key(OPEN_START, Vector3(core.x, CORE_HEIGHT, core.y), -0.42, deg_to_rad(CORE_PITCH), CORE_DISTANCE * 0.95)
	# D'abord prendre de la hauteur au-dessus de l'usine, puis traverser la région.
	track.add_key(4.4, Vector3(lerpf(core.x, center.x, 0.25), 0.0, core.y + 4.0), -0.25, deg_to_rad(CORE_PITCH + 6.0), RISE_DISTANCE)
	track.add_key(7.4, Vector3(center.x, 0.0, center.y - 6.0), 0.0, deg_to_rad(REGION_PITCH + 5.0), REGION_DISTANCE)
	track.add_key(9.8, Vector3(center.x, 0.0, center.y - 8.0), 0.06, deg_to_rad(REGION_PITCH), REGION_DISTANCE * 0.94)


# La lumière gagne de proche en proche.
func _time_lamps(cells: Array[Vector2i], from: Vector2, start: float, end: float) -> void:
	var farthest: float = 1.0
	for cell: Vector2i in cells:
		farthest = maxf(farthest, from.distance_to(cell))
	_wave_from = from
	_wave_start = start
	_wave_pace = (end - start) / farthest
	for cell: Vector2i in cells:
		lamp_times[cell] = get_wave_time(cell)
