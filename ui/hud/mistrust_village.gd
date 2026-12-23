class_name MistrustVillage
extends RefCounted
## Traduit la méfiance en fenêtres allumées. Une maison par palier : elle s'éveille entre deux seuils.

## Fenêtres de chaque maison, en (colonne, étage) depuis le sol, dans l'ordre où elles s'allument.
const HOUSES: Array[Array] = [
	[Vector2(1, 0), Vector2(0, 1), Vector2(0, 0), Vector2(1, 1)],
	[Vector2(2, 1), Vector2(0, 0), Vector2(3, 0), Vector2(1, 1), Vector2(2, 0), Vector2(0, 1), Vector2(1, 0), Vector2(3, 1)],
	[Vector2(0, 0), Vector2(1.5, 1), Vector2(2, 0), Vector2(1, 0), Vector2(0.5, 1)],
	[Vector2(0, 1), Vector2(0, 0), Vector2(0, 2)],
]
const MAXIMUM: float = 100.0
## Une fenêtre à peine entamée se voit déjà.
const FIRST_GLOW: float = 0.3

var _limits: Array[float] = [0.0]


## `thresholds` : les seuils de la simulation, un de moins que de maisons.
func _init(thresholds: Array[float]) -> void:
	_limits.append_array(thresholds)
	_limits.append(MAXIMUM)


func is_valid() -> bool:
	return _limits.size() == HOUSES.size() + 1


## Lumière d'une fenêtre, de 0 (éteinte) à 1.
func get_light(house: int, window: int, mistrust: float) -> float:
	var share: float = (mistrust - _get_start(house, window)) / _get_step(house)
	return 0.0 if share <= 0.0 else lerpf(FIRST_GLOW, 1.0, minf(share, 1.0))


## Vrai si la part définitive a gagné cette fenêtre : elle ne s'éteindra plus.
func is_scarred(house: int, window: int, scar: float) -> bool:
	return scar > _get_start(house, window)


## Numéro de la maison en train de s'éveiller : le nombre de seuils franchis.
func get_level(mistrust: float) -> int:
	var level: int = 0
	while level < HOUSES.size() - 1 and mistrust >= _limits[level + 1]:
		level += 1
	return level


## Méfiance à partir de laquelle cette maison s'éveille.
func get_threshold(house: int) -> float:
	return _limits[house]


func _get_step(house: int) -> float:
	return (_limits[house + 1] - _limits[house]) / HOUSES[house].size()


func _get_start(house: int, window: int) -> float:
	return _limits[house] + _get_step(house) * window
