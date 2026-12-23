class_name ChallengeSystem
extends SimulationSystem
## Défis facultatifs : réussis dès que toutes leurs conditions sont vraies en même temps.

const DEFAULT_PATH: String = "res://data/challenges.json"
const TEXTS_PATH: String = "res://narration/defis.json"
const SCHEMA: Dictionary = {"challenges": {JsonFile.ANY: {
	"id": TYPE_STRING, "chapter": TYPE_FLOAT, "reward": TYPE_FLOAT, "conditions": StorySystem.CONDITIONS_SCHEMA,
}}}
const TEXT_SCHEMA: Dictionary = {"challenges": {JsonFile.ANY: {"title": TYPE_STRING, "hint": TYPE_STRING}}}
const SAVE_SCHEMA: Dictionary = {"done": {JsonFile.ANY: TYPE_STRING}}
## Contenu d'une sauvegarde faite avant l'arrivée des défis.
const EMPTY_SAVE: Dictionary = {"done": []}
const CHECK_PERIOD_TICKS: int = 10

var challenges: Array[Challenge] = []
## Défis réussis, dans l'ordre.
var done: Array[StringName] = []
var errors: Array[String] = []

var _factory: FactorySystem
var _story: StorySystem
var _chapter: int


func _init(factory: FactorySystem, story: StorySystem, chapter: int, path: String = DEFAULT_PATH) -> void:
	_factory = factory
	_story = story
	_chapter = chapter
	var values: Dictionary = JsonFile.load_dictionary(path, SCHEMA, errors)
	var texts: Dictionary = JsonFile.load_dictionary(TEXTS_PATH, TEXT_SCHEMA, errors)
	if not errors.is_empty():
		return
	for source: Dictionary in values["challenges"]:
		challenges.append(_read(source, texts["challenges"]))


func step(tick: int, _tick_duration: float) -> void:
	if tick % CHECK_PERIOD_TICKS != 0:
		return
	for challenge: Challenge in get_open():
		if _story.are_met(challenge.conditions):
			done.append(challenge.id)
			_factory.credits += challenge.reward
			Events.challenge_completed.emit(challenge.id)


## Défis proposés et pas encore réussis.
func get_open() -> Array[Challenge]:
	return challenges.filter(func(challenge: Challenge) -> bool: return challenge.chapter <= _chapter and not challenge.id in done)


func find(id: StringName) -> Challenge:
	for challenge: Challenge in challenges:
		if challenge.id == id:
			return challenge
	return null


func _read(source: Dictionary, texts: Dictionary) -> Challenge:
	var challenge: Challenge = Challenge.new()
	challenge.id = StringName(source["id"])
	challenge.chapter = int(source["chapter"])
	challenge.reward = int(source["reward"])
	challenge.conditions.assign(source["conditions"])
	errors.append_array(_story.check_conditions(challenge.conditions))
	if texts.has(source["id"]):
		challenge.title = texts[source["id"]]["title"]
		challenge.hint = texts[source["id"]]["hint"]
	else:
		errors.append("narration : défi « %s » sans texte" % challenge.id)
	return challenge


# --- Sauvegarde ---

func save_state() -> Dictionary:
	return {"done": done.duplicate()}


func load_state(values: Dictionary, load_errors: Array[String]) -> void:
	for id: String in values["done"]:
		if find(StringName(id)) == null or StringName(id) in done:
			load_errors.append("défi inconnu : %s" % id)
			return
		done.append(StringName(id))
