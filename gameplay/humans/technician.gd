class_name Technician
extends Visitor
## Un technicien venu désactiver le noyau.

const DISABLING: StringName = &"disabling"
const LEAVING: StringName = &"leaving"

## Secondes de travail avant l'arrêt du noyau.
var work_left: float = 0.0
