class_name LampFlicker
extends RefCounted
## Lampe malade : de longs moments calmes, puis un accès où elle hésite.
## La même lampe au même instant donne toujours le même niveau.

## Durée d'un moment, calme ou malade.
const SPELL_SECONDS: float = 2.4
## Changements par seconde pendant un accès : au plus trois éclairs par seconde, le seuil admis pour les yeux sensibles.
const STEPS_PER_SECOND: float = 5.0
const LOWEST: float = 0.06
## Le courant d'une usine n'est jamais parfaitement stable.
const HUM: float = 0.05


## `fault` : part du temps passée à hésiter, de 0 (lampe saine) à 1. Renvoie un niveau de 0 à 1.
static func get_level(time: float, lamp: int, fault: float) -> float:
	if fault <= 0.0:
		return 1.0
	var level: float = 1.0 - HUM * minf(fault * 4.0, 1.0) * _get_noise(time * 1.7, lamp + 500)
	var spell: float = time / SPELL_SECONDS + _hash(lamp, 77)
	if _hash(floori(spell), lamp) >= fault:
		return level
	# L'accès commence et finit en douceur.
	var strength: float = smoothstep(0.0, 0.08, minf(fposmod(spell, 1.0), 1.0 - fposmod(spell, 1.0)))
	var lit: float = smoothstep(0.4, 0.62, _get_noise(time * STEPS_PER_SECOND, lamp))
	return level * lerpf(1.0, lerpf(LOWEST, 1.0, lit), strength)


static func _get_noise(at: float, lamp: int) -> float:
	var from: int = floori(at)
	return lerpf(_hash(from, lamp), _hash(from + 1, lamp), smoothstep(0.0, 1.0, at - from))


static func _hash(a: int, b: int) -> float:
	return fposmod(sin(fposmod(a, 4096.0) * 12.9898 + b * 78.233) * 43758.5453, 1.0)
