class_name Simulation
extends RefCounted
## Boucle de simulation à pas fixe, indépendante du rendu : elle tourne aussi sans affichage.

## Vitesse de jeu (0 = pause).
var speed: float = 1.0:
	set(value):
		speed = maxf(value, 0.0)
## Nombre de ticks exécutés depuis le début.
var tick: int = 0
## Durée d'un tick en secondes de jeu.
var tick_duration: float:
	get:
		return 1.0 / _ticks_per_second

var _ticks_per_second: int
var _max_ticks_per_frame: int
# Temps en attente, compté en ticks : additionner des secondes ferait dériver le compte.
var _pending_ticks: float = 0.0
var _systems: Array[SimulationSystem] = []
var _held: Array[SimulationSystem] = []


func _init(config: SimulationConfig) -> void:
	_ticks_per_second = config.ticks_per_second
	_max_ticks_per_frame = config.max_ticks_per_frame


## Les systèmes sont exécutés dans leur ordre d'ajout, pour un résultat reproductible.
func add_system(system: SimulationSystem) -> void:
	_systems.append(system)


## Suspend ces systèmes, pendant que les autres continuent ; une liste vide les relance tous.
func hold(systems: Array[SimulationSystem]) -> void:
	_held = systems


## Consomme `delta` secondes réelles et renvoie le nombre de ticks exécutés.
## Après un gros ralentissement, le retard au-delà de `max_ticks_per_frame` est abandonné :
## le jeu ralentit au lieu de se figer en essayant de rattraper.
func advance(delta: float) -> int:
	_pending_ticks += delta * speed * _ticks_per_second
	var due: int = floori(_pending_ticks + 0.000001)
	_pending_ticks = maxf(_pending_ticks - due, 0.0)
	var executed: int = mini(due, _max_ticks_per_frame)
	for i: int in executed:
		_run_tick()
	return executed


## Position entre deux ticks (0 à 1), pour que le rendu interpole.
func get_interpolation() -> float:
	return clampf(_pending_ticks, 0.0, 1.0)


func _run_tick() -> void:
	tick += 1
	for system: SimulationSystem in _systems:
		if not system in _held:
			system.step(tick, tick_duration)
