class_name NetworkLink
extends RefCounted
## Câble entre deux bâtiments. Lecture seule en dehors de NetworkSystem.

## Relié au noyau, énergie suffisante.
const ACTIVE: StringName = &"active"
## Relié au noyau, mais le réseau est surchargé : il manque de l'énergie.
const SLOWED: StringName = &"slowed"
## Intact, mais sans liaison avec le noyau : il y a un câble à réparer ou à tirer plus haut.
const ISOLATED: StringName = &"isolated"
## Câble coupé, à réparer.
const CUT: StringName = &"cut"
const STATES: Array[StringName] = [ACTIVE, SLOWED, ISOLATED, CUT]

var id: int
var from: Building
var to: Building
## Un câble naît isolé ; son premier vrai état est annoncé au tick suivant.
var state: StringName = ISOLATED


func get_other(building: Building) -> Building:
	return to if building == from else from
