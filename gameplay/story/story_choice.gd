class_name StoryChoice
extends RefCounted
## Une fin proposée au joueur, avec ses conditions. Le texte de la fin est une StoryEntry du même identifiant.

var id: StringName
var title: String
## Ce que la fin demande.
var hint: String
## Une fin secrète ne se montre qu'une fois ses conditions remplies.
var is_secret: bool
## Toutes doivent être vraies : {goal, item, at_least, below}, avec les mesures de StorySystem.
var conditions: Array[Dictionary] = []
