class_name Challenge
extends RefCounted
## Un défi facultatif, lu dans data/challenges.json. Son texte est dans narration/defis.json.

var id: StringName
var title: String
var hint: String
## Chapitre à partir duquel il est proposé.
var chapter: int
## Crédits versés quand il est réussi.
var reward: int
## À remplir toutes en même temps : {"goal", "item", "at_least", "below"}, avec les mesures de StorySystem.
var conditions: Array[Dictionary] = []
