class_name Saboteur
extends Visitor
## Un habitant venu couper un câble ou détruire une machine.

const CUTTING: StringName = &"cutting"
const BREAKING: StringName = &"breaking"
const FLEEING: StringName = &"fleeing"
const STATES: Array[StringName] = [APPROACHING, CUTTING, BREAKING, FLEEING]

## Câble visé, ou null.
var link: NetworkLink
## Machine ou générateur visé, ou null.
var building: Building
## Secondes de travail avant que le câble ou la machine cède.
var work_left: float = 0.0
