class_name Objective
extends RefCounted
## Étape de l'histoire, ou condition d'un message : une mesure de l'usine doit atteindre une quantité.

var id: StringName
var goal: StringName
## Bâtiment ou ressource à compter, si la mesure en demande un.
var item: StringName
var amount: float
## Temps pendant lequel la quantité doit être tenue, en secondes. Zéro : l'atteindre suffit.
var hold_seconds: float = 0.0
## Mesures à garder en même temps que la quantité (voir Measures). Vide : la quantité seule compte.
var conditions: Array[Dictionary] = []
## Nom de chacune de ces mesures, dans le même ordre.
var condition_labels: Array[String] = []
## Bâtiments débloqués une fois l'étape franchie.
var unlocks: Array[StringName] = []
var title: String
var hint: String
