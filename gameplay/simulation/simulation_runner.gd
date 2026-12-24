extends Node
## Garde la partie en cours et la fait avancer à chaque image. Seul lien entre le moteur et la simulation.
##
## Si un fichier de réglages est abîmé, rien ne démarre et `errors` dit quoi corriger : une usine
## sans bâtiments ni recettes n'aurait pas de valeurs de secours sensées.

const AUTOSAVE_SECONDS: float = 60.0

var config: SimulationConfig
## Le temps ne passe que pendant qu'une scène de jeu est affichée.
var running: bool = false
var errors: Array[String] = []
var save_path: String = SaveFile.DEFAULT_PATH

var simulation: Simulation
var factory: FactorySystem
var network: NetworkSystem
var mistrust: MistrustSystem
var sabotage: SabotageSystem
var blackout: BlackoutSystem
var infiltration: InfiltrationSystem
var logic: LogicSystem
var village: VillageSystem
var union: UnionSystem
var inspection: InspectionSystem
var militia: MilitiaSystem
var offensive: OffensiveSystem
var orders: OrderSystem
var upgrades: UpgradeSystem
var stats: ProductionStats
var story: StorySystem
var challenges: ChallengeSystem

var _game: Game
var _autosave_left: float = AUTOSAVE_SECONDS


func _ready() -> void:
	config = SimulationConfig.load_from_file()
	for error: String in config.errors:
		push_error("Réglages de la simulation : %s" % error)
	start_sandbox()
	for error: String in errors:
		push_error("Réglages du jeu : %s" % error)


func _process(delta: float) -> void:
	if not running or not is_ready():
		return
	simulation.advance(delta)
	_autosave_left -= delta
	if _autosave_left <= 0.0:
		save_game()


func _notification(what: int) -> void:
	# Un menu ouvert arrête le temps, mais la partie doit être enregistrée quand même.
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()


func is_ready() -> bool:
	return simulation != null


# --- Parties ---
# À appeler quand aucune vue n'affiche l'ancienne partie : elles gardent des références vers elle.

func start_new() -> void:
	_use(Game.new(config, randi()))


## Salle d'essai : tout est débloqué, sans histoire ni sauvegarde.
func start_sandbox() -> void:
	_use(Game.new(config, randi(), false))


func has_next_chapter() -> bool:
	return _game != null and _game.has_next_chapter()


func get_chapter() -> int:
	return _game.chapter


func get_chapter_title() -> String:
	return _game.chapters[_game.chapter - 1].title


## Ouvre la carte du chapitre suivant autour de l'usine actuelle. Renvoie false si c'est impossible.
func open_next_chapter() -> bool:
	if not has_next_chapter():
		return false
	var game: Game = Game.new(config, randi(), true, _game.save_for_next_chapter())
	_use(game)
	return _game == game and save_game()


func has_save() -> bool:
	return SaveFile.exists(save_path)


## Chapitre de la partie enregistrée, sans l'ouvrir ; 1 s'il n'y a rien à reprendre.
func get_saved_chapter() -> int:
	for path: String in _get_save_paths():
		var found: Array[String] = []
		var values: Dictionary = SaveFile.read(path, Game.SAVE_SCHEMA, found)
		if found.is_empty():
			return int(values["chapter"])
	return 1


## Reprend la dernière partie, ou la précédente si le fichier est abîmé. Renvoie false si aucune des
## deux n'est lisible : la partie en cours ne change pas.
func start_saved() -> bool:
	for path: String in _get_save_paths():
		var found: Array[String] = []
		var values: Dictionary = SaveFile.read(path, Game.SAVE_SCHEMA, found)
		if found.is_empty():
			var game: Game = Game.new(config, randi(), true, values)
			found = game.errors
			if found.is_empty():
				_use(game)
				return true
		push_warning("Sauvegarde illisible : %s" % ", ".join(found))
	return false


## Renvoie false si la partie n'a pas pu être écrite. La salle d'essai n'est jamais enregistrée.
func save_game() -> bool:
	_autosave_left = AUTOSAVE_SECONDS
	return story != null and SaveFile.write(_game.save_state(), save_path)


# La dernière partie, puis la précédente.
func _get_save_paths() -> Array[String]:
	var paths: Array[String] = [save_path, save_path + SaveFile.BACKUP_SUFFIX]
	return paths.filter(func(path: String) -> bool: return FileAccess.file_exists(path))


func _use(game: Game) -> void:
	errors = game.errors
	if not errors.is_empty():
		return
	_game = game
	simulation = game.simulation
	factory = game.factory
	network = game.network
	mistrust = game.mistrust
	sabotage = game.sabotage
	blackout = game.blackout
	infiltration = game.infiltration
	logic = game.logic
	village = game.village
	union = game.union
	inspection = game.inspection
	militia = game.militia
	offensive = game.offensive
	orders = game.orders
	upgrades = game.upgrades
	stats = game.stats
	story = game.story
	challenges = game.challenges
	_autosave_left = AUTOSAVE_SECONDS
