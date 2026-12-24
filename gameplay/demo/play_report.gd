class_name PlayReport
extends RefCounted
## Bilan d'une partie, en texte à copier : il sert à régler le jeu d'après de vraies personnes.
## Rien n'est envoyé : la personne le colle où elle veut.

const QUESTIONS: Array[String] = ["Ce qui m'a plu : ", "Ce qui m'a bloqué ou ennuyé : ", "Envie de la suite (oui / non) : "]


static func write(game: Game, version: String) -> String:
	var factory: FactorySystem = game.factory
	var story: StorySystem = game.story
	var found: int = story.unlocked.filter(func(entry: StoryEntry) -> bool: return entry.type == StoryEntry.JOURNAL).size()
	var lines: PackedStringArray = [
		"Bilan de partie, L'IA Dominatrice %s" % version,
		"Temps de jeu : %s" % format_time(_to_seconds(game, game.simulation.tick)),
		"Méfiance : %d %%, dont %d %% pour toujours" % [roundi(game.mistrust.value), roundi(game.mistrust.scar)],
		"Robots : %d   Ouvriers : %d   Crédits : %d   Journaux : %d sur %d" % [
				factory.count_operators(Building.ROBOT), factory.count_operators(Building.HUMAN), factory.credits,
				found, found + story.hidden_journals.size()],
		"Dégâts en attente : %d" % (game.network.count_cut_links() + factory.count_wrecks()),
		"",
		"Objectifs, avec l'heure de jeu où ils ont été atteints, et le temps que chacun a pris :",
	]
	var last_tick: int = 0
	for past: Chapter in game.chapters.slice(0, game.chapter - 1):
		last_tick = _add_past_chapter(lines, game, past, last_tick)
	if game.chapter > 1:
		lines.append(_name_chapter(game.chapters[game.chapter - 1], game.chapter))
	for objective: Objective in story.objectives:
		if objective == story.get_objective():
			lines.append("- en cours : %s (%d / %d)" % [objective.title, floori(story.get_progress()), roundi(objective.amount)])
			break
		last_tick = _add_objective(lines, game, objective.id, objective.title, last_tick)
	lines.append("")
	lines.append_array(QUESTIONS)
	return "\n".join(lines)


# Un chapitre fini, relu dans ses fichiers : ses objectifs ne sont plus chargés. Renvoie le moment du dernier.
static func _add_past_chapter(lines: PackedStringArray, game: Game, chapter: Chapter, last_tick: int) -> int:
	var objectives: Array = JSON.parse_string(FileAccess.get_file_as_string(chapter.story_path))["objectives"]
	var texts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(chapter.texts_path))["objectives"]
	var start: int = last_tick
	var rank: int = lines.size()
	for entry: Dictionary in objectives:
		last_tick = _add_objective(lines, game, entry["id"], texts[entry["id"]]["title"], last_tick)
	lines.insert(rank, "%s, %s" % [_name_chapter(chapter, game.chapters.find(chapter) + 1), format_time(_to_seconds(game, last_tick - start))])
	return last_tick


# Le moment, le titre, puis le temps passé depuis l'objectif d'avant. Renvoie le moment de cet objectif.
static func _add_objective(lines: PackedStringArray, game: Game, id: StringName, title: String, last_tick: int) -> int:
	var tick: int = game.story.completed_ticks.get(id, -1)
	if tick < 0:
		lines.append("- ? : %s" % title)
		return last_tick
	lines.append("- %s : %s (+ %s)" % [format_time(_to_seconds(game, tick)), title, format_time(_to_seconds(game, maxi(tick - last_tick, 0)))])
	return maxi(tick, last_tick)


static func _name_chapter(chapter: Chapter, number: int) -> String:
	return "Chapitre %d, %s" % [number, chapter.title]


static func format_time(seconds: int) -> String:
	return "%d min %02d s" % [floori(seconds / 60.0), seconds % 60]


static func _to_seconds(game: Game, tick: int) -> int:
	return roundi(tick * game.simulation.tick_duration)
