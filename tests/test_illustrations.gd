extends TestCase
## Illustrations de l'histoire (rôle B).

const STORY_PATH: String = "res://data/story.json"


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
