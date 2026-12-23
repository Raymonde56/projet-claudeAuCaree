class_name Upgrade
extends RefCounted
## Une amélioration du noyau, lue dans data/upgrades.json. Son texte est dans narration/ameliorations.json.

var id: StringName
var title: String
var hint: String
## Chapitre à partir duquel elle est proposée.
var chapter: int
var cost: int
## Ce que les habitants en pensent, sur le moment et pour toujours.
var mistrust: float
var scar: float
var effect: StringName
var value: float
