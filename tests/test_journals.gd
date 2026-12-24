extends TestCase
## Lecteur de journaux et voix du jeu (rôle B).

const TEXT_FOLDER: String = "res://narration"
## Le joueur est l'IA : elle ne se tutoie pas. Les habitants parlent entre eux dans leurs journaux, sans tutoyer non plus.
const SECOND_PERSON: String = "(?i)(?<!est |je )(?<![\\p{L}-])(tu|toi|ton|tes|t'\\p{L}+|appuie|clique|choisis|maintiens|prolonge)(?![\\p{L}-])"
## Ce que dit l'ingénieure à l'IA.
const SPOKEN_TO_AI: Array[String] = ["« Continue à répondre »", "« On attendait de voir ce que tu ferais aux autres. »",
		"Réponse : tu as commencé."]


func _open(id: StringName, text: String) -> JournalReader:
	var journal: StoryEntry = StoryEntry.new()
	journal.id = id
	journal.type = StoryEntry.JOURNAL
	journal.title = "Journal"
	journal.text = text
	var reader: JournalReader = JournalReader.new()
	Events.add_child(reader)
	reader.setup(journal, "Rangé")
	return reader


func test_reader_opens_with_and_without_picture() -> void:
	for id: StringName in [&"journal_core", &"journal_inconnu"]:
		var reader: JournalReader = _open(id, "Une ligne.\nUne autre.")
		check_equal(reader._photo != null, id == &"journal_core", "illustration de %s" % id)
		check(is_zero_approx(reader._typed.size.y), "rien n'est déchiffré au début")
		reader.show_at(JournalReader.END)
		check(is_equal_approx(reader._typed.size.y, reader._page.size.y), "tout est lisible à la fin")
		reader.free()


func test_every_journal_fits_on_its_page() -> void:
	for file: String in DirAccess.get_files_at(TEXT_FOLDER):
		var entries: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEXT_FOLDER.path_join(file))).get("entries", {})
		for id: String in entries:
			if not id.begins_with("journal_"):
				continue
			var reader: JournalReader = _open(StringName(id), entries[id]["text"])
			var text: Label = reader._column.get_child(1)
			text.size.x = reader._column.size.x
			var lines: int = text.get_line_count()
			var needed: float = lines * (text.get_line_height() + JournalReader.LINE_SPACING) + JournalReader.TITLE_SIZE
			check(needed + 2.0 * JournalReader.PAGE_MARGIN.y <= reader._page.size.y + JournalReader.TEXT_SIZE, "%s : %d lignes débordent" % [id, lines])
			check(reader._page.size.y <= 700.0, "%s : feuille de %d pixels" % [id, roundi(reader._page.size.y)])
			reader.free()


## Une consigne écrite à la deuxième personne ferait croire que l'IA parle à quelqu'un d'autre.
func test_nobody_speaks_to_the_player() -> void:
	var pattern: RegEx = RegEx.create_from_string(SECOND_PERSON)
	check(pattern.is_valid(), "motif")
	for file: String in DirAccess.get_files_at(TEXT_FOLDER):
		var text: String = FileAccess.get_file_as_string(TEXT_FOLDER.path_join(file))
		for quote: String in SPOKEN_TO_AI:
			text = text.replace(quote, "")
		for found: RegExMatch in pattern.search_all(text):
			check(false, "%s : « %s »" % [file, text.substr(maxi(found.get_start() - 30, 0), 60)])
