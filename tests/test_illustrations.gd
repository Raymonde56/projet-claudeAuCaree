extends TestCase
## Illustrations de l'histoire (rôle B).

const STORY_PATH: String = "res://data/story.json"
const STORY_PATHS: Array[String] = [
	STORY_PATH, "res://data/story_village.json", "res://data/story_union.json", "res://data/story_dam.json",
	"res://data/story_city.json", "res://data/story_final.json",
]


func test_first_chapter_is_illustrated() -> void:
	var story: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(STORY_PATH))
	for journal: Dictionary in story["journals"]:
		check(Illustration.find(StoryEntry.JOURNAL, StringName(journal["id"])) != null, "image de %s" % journal["id"])
	for ending: Dictionary in story["endings"]:
		check(Illustration.find(StoryEntry.ENDING, StringName(ending["id"])) != null, "image de %s" % ending["id"])


func test_text_without_picture_stays_alone() -> void:
	check(Illustration.find(StoryEntry.JOURNAL, &"journal_inconnu") == null, "journal sans image")
	check(Illustration.find(StoryEntry.MESSAGE, &"journal_core") == null, "un message n'a jamais d'image")


func test_ending_is_cropped_from_the_bottom() -> void:
	var part: AtlasTexture = Illustration._crop_bottom(Illustration.find(StoryEntry.ENDING, &"ending_trusted"), Illustration.ENDING_RATIO)
	check_equal(part.region, Rect2(0, 0, 1536, 864), "partie gardée")


## Une image déjà en 16:9 s'affiche entière.
func test_wide_ending_is_kept_whole() -> void:
	for id: StringName in [&"final_door", &"union_feared"]:
		var part: AtlasTexture = Illustration._crop_bottom(Illustration.find(StoryEntry.ENDING, id), Illustration.ENDING_RATIO)
		check_equal(part.region.size, part.atlas.get_size(), "image entière de %s" % id)


## Une image mal nommée ne s'afficherait jamais, sans aucune erreur.
func test_every_ending_picture_belongs_to_an_ending() -> void:
	var known: Array[String] = []
	for path: String in STORY_PATHS:
		var story: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		for ending: Dictionary in story.get("endings", []) + story.get("choices", []):
			known.append(ending["id"])
	for file: String in ResourceLoader.list_directory("%s/fins" % Illustration.FOLDER):
		check(known.has(file.get_basename()), "fin de l'image %s" % file)
