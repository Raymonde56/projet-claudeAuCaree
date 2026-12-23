class_name SimulationSystem
extends RefCounted
## Base d'un système de la simulation (production, réseau, méfiance…).
## Un système ne référence jamais un nœud visuel : il change son état et émet des signaux.


## Avance le système d'un pas fixe. `tick_duration` est en secondes de jeu.
func step(_tick: int, _tick_duration: float) -> void:
	pass
