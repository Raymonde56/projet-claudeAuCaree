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
		"Objectifs, avec l'heure de jeu où ils ont été atteints :",
	]
	for objective: Objective in story.objectives:
		if objective == story.get_objective():
			lines.append("- en cours : %s (%d / %d)" % [objective.title, floori(story.get_progress()), roundi(objective.amount)])
			break
		var tick: int = story.completed_ticks.get(objective.id, -1)
		lines.append("- %s : %s" % [format_time(_to_seconds(game, tick)) if tick >= 0 else "?", objective.title])
	lines.append("")
	lines.append_array(QUESTIONS)
	return "\n".join(lines)


static func format_time(seconds: int) -> String:
	return "%d min %02d s" % [floori(seconds / 60.0), seconds % 60]


static func _to_seconds(game: Game, tick: int) -> int:
	return roundi(tick * game.simulation.tick_duration)
