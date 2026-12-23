class_name NetworkLink
extends RefCounted
## Câble entre deux bâtiments. Lecture seule en dehors de NetworkSystem.

## Relié au noyau, énergie suffisante.
const ACTIVE: StringName = &"active"
## Réseau surchargé, ou câble isolé du noyau par une coupure.
const SLOWED: StringName = &"slowed"
## Câble coupé, à réparer.
const CUT: StringName = &"cut"

var id: int
var from: Building
var to: Building
var state: StringName = SLOWED


func get_other(building: Building) -> Building:
	return to if building == from else from
