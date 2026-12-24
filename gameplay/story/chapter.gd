class_name Chapter
extends RefCounted
## Chapitre du jeu : sa zone, ses objectifs et ses textes. Chaque zone contient celle du chapitre
## d'avant, aux mêmes cellules : l'usine déjà construite reste en place quand la carte s'ouvre.

const DEFAULT_PATH: String = "res://data/chapters.json"
const SCHEMA: Dictionary = {"chapters": {JsonFile.ANY: {
	"title": TYPE_STRING, "zone": TYPE_STRING, "story": TYPE_STRING, "texts": TYPE_STRING,
	"newcomers_mistrust": TYPE_FLOAT,
}}}

## Liste lue par défaut. Seul l'essai des camions en change (voir TruckTrial).
static var list_path: String = DEFAULT_PATH

var title: String
var zone_path: String
var story_path: String
var texts_path: String
## Méfiance ajoutée à l'ouverture : ces habitants-là ne connaissent pas encore l'usine.
var newcomers_mistrust: float


static func load_all(errors: Array[String], path: String = list_path) -> Array[Chapter]:
	var chapters: Array[Chapter] = []
	var values: Dictionary = JsonFile.load_dictionary(path, SCHEMA, errors)
	for entry: Dictionary in values.get("chapters", []):
		var chapter: Chapter = Chapter.new()
		chapter.title = entry["title"]
		chapter.zone_path = entry["zone"]
		chapter.story_path = entry["story"]
		chapter.texts_path = entry["texts"]
		chapter.newcomers_mistrust = entry["newcomers_mistrust"]
		chapters.append(chapter)
	if errors.is_empty() and chapters.is_empty():
		errors.append("chapters.json : il faut au moins un chapitre")
	return chapters
