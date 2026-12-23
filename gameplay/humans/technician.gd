class_name Technician
extends Visitor
## Un technicien venu désactiver le noyau.

const DISABLING: StringName = &"disabling"
const LEAVING: StringName = &"leaving"
const STATES: Array[StringName] = [APPROACHING, DISABLING, LEAVING]

## Secondes de travail avant l'arrêt du noyau.
var work_left: float = 0.0
