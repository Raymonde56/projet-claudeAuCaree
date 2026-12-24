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
## Bâtiments débloqués une fois l'étape franchie.
var unlocks: Array[StringName] = []
var title: String
var hint: String
