class_name Militiaman
extends Visitor
## Un milicien de la ville : il casse des machines, puis rentre à la caserne.

const BREAKING: StringName = &"breaking"
const RETREATING: StringName = &"retreating"
const STATES: Array[StringName] = [APPROACHING, BREAKING, RETREATING]

## Bâtiment visé, ou null.
var building: Building
## Secondes de travail avant que le bâtiment cède.
var work_left: float = 0.0
## Venu d'ailleurs : il est entré par le bord et repart par le bord.
var is_outsider: bool = false
## Il marche droit sur le noyau pour l'arrêter.
var aims_core: bool = false
## Bâtiments qu'il compte encore casser.
var breaks_left: int = 0
## Décharges qu'il supporte encore avant de se replier.
var nerve: int = 0
