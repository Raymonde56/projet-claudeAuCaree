class_name StoryEntry
extends RefCounted
## Texte de l'histoire : message de l'IA, journal retrouvé ou fin de chapitre.

const MESSAGE: StringName = &"message"
const JOURNAL: StringName = &"journal"
const ENDING: StringName = &"ending"

var id: StringName
var type: StringName
var title: String
var text: String
## Réponse donnée à une question -> texte qui remplace le premier.
var variants: Dictionary[StringName, String] = {}
