class_name Dilemma
extends RefCounted
## Question posée en cours de chapitre. Rien ne presse : elle attend une réponse, sans arrêter l'usine.

## Une réponse possible. Le texte qui la suit est une StoryEntry du même identifiant.
class Option:
	var id: StringName
	var title: String
	## Ce que la réponse change tout de suite.
	var hint: String
	## Méfiance ajoutée une seule fois, au moment du choix.
	var mistrust: float
	## Effets qui durent : nom dans StoryEffects -> valeur.
	var effects: Dictionary[StringName, float] = {}

var id: StringName
var title: String
var text: String
## Mesure à atteindre pour que la question se pose.
var condition: Objective
## Dernier chapitre où elle peut encore recevoir une réponse.
var until_chapter: int
var options: Array[Option] = []


func find_option(option_id: StringName) -> Option:
	for option: Option in options:
		if option.id == option_id:
			return option
	return null
