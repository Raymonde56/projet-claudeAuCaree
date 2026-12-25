extends Node
## Garde la partie en cours et la fait avancer à chaque image. Seul lien entre le moteur et la simulation.
##
## Si un fichier de réglages est abîmé, rien ne démarre et `errors` dit quoi corriger : une usine
## sans bâtiments ni recettes n'aurait pas de valeurs de secours sensées.

const AUTOSAVE_SECONDS: float = 60.0

var config: SimulationConfig
## Version démo : le premier chapitre seul.
var is_demo: bool = Demo.is_requested()
## Le temps ne passe que pendant qu'une scène de jeu est affichée.
var running: bool = false
var errors: Array[String] = []
var save_path: String = SaveFile.DEMO_PATH if is_demo else SaveFile.DEFAULT_PATH
## Le mode libre a son propre fichier : il ne touche jamais à la partie de l'histoire.
var free_save_path: String = SaveFile.DEMO_FREE_PATH if is_demo else SaveFile.FREE_PATH

var simulation: Simulation
var factory: FactorySystem
var network: NetworkSystem
var mistrust: MistrustSystem
var sabotage: SabotageSystem
var blackout: BlackoutSystem
var infiltration: InfiltrationSystem
var logic: LogicSystem
var village: VillageSystem
var craft: CraftSystem
var union: UnionSystem
var inspection: InspectionSystem
var works: WorksSystem
var militia: MilitiaSystem
var offensive: OffensiveSystem
var orders: OrderSystem
var transport: TransportSystem
var roadblocks: RoadblockSystem
var upgrades: UpgradeSystem
var stats: ProductionStats
var story: StorySystem
var challenges: ChallengeSystem

## La partie reprise vient d'anciennes cartes : le dehors a été remboursé. Le jeu le dit une fois.
var has_map_changed: bool = false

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
	return _game != null and not is_demo and _game.has_next_chapter()


## Bilan de la partie en cours, en texte. Seulement avec l'histoire.
func write_report() -> String:
	return PlayReport.write(_game, ProjectSettings.get_setting("application/config/version"))


func get_chapter() -> int:
	return _game.chapter


func get_chapter_title() -> String:
	return _game.chapters[_game.chapter - 1].title


## Carte du chapitre d'avant, pour montrer ce que le nouveau ajoute. Celle du premier chapitre est la sienne.
func get_previous_zone() -> Zone:
	return Zone.load_from_file(_game.chapters[maxi(_game.chapter - 2, 0)].zone_path)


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
	for path: String in [save_path, save_path + SaveFile.BACKUP_SUFFIX]:
		if not FileAccess.file_exists(path):
			continue
		var found: Array[String] = []
		var values: Dictionary = SaveFile.read(path, Game.SAVE_SCHEMA, found)
		if found.is_empty():
			return int(values["chapter"])
	return 1


## Nouvelle partie libre, sur la carte `map_id` de data/free_mode.json.
func start_free(map_id: StringName) -> void:
	var found: Array[String] = []
	var map: FreeMap = FreeMap.find(map_id, found)
	if map == null:
		errors = found
		return
	_use(Game.new(config, randi(), false, {}, map))


func has_free_save() -> bool:
	return SaveFile.exists(free_save_path)


func is_free() -> bool:
	return _game != null and _game.free_map != null


## La salle d'essai est la seule partie sans sauvegarde.
func can_save() -> bool:
	return story != null or is_free()


## Reprend la dernière partie, ou la précédente si le fichier est abîmé. Renvoie false si aucune des
## deux n'est lisible : la partie en cours ne change pas.
func start_saved() -> bool:
	var is_open: bool = _start_from(save_path, Game.SAVE_SCHEMA, func(values: Dictionary, _found: Array[String]) -> Game:
		has_map_changed = values.has(MapUpgrade.CHANGED)
		return Game.new(config, randi(), true, values))
	has_map_changed = has_map_changed and is_open
	return is_open


## Reprend la partie libre, avec la même règle.
func start_free_saved() -> bool:
	return _start_free_from(free_save_path)


## La région déjà en marche, avec un train et trois camions : le raccourci de la démo.
func start_demo_region() -> bool:
	return _start_free_from(Demo.REGION_PATH)


func _start_free_from(path: String) -> bool:
	return _start_from(path, Game.FREE_SAVE_SCHEMA, func(values: Dictionary, found: Array[String]) -> Game:
		var map: FreeMap = FreeMap.find(StringName(values["map"]), found)
		return null if map == null else Game.new(config, randi(), false, values, map))


# `create` : fonction(contenu, erreurs) -> Game, ou null si la partie est impossible.
func _start_from(saved_path: String, schema: Dictionary, create: Callable) -> bool:
	for path: String in [saved_path, saved_path + SaveFile.BACKUP_SUFFIX]:
		if not FileAccess.file_exists(path):
			continue
		var found: Array[String] = []
		var values: Dictionary = SaveFile.read(path, schema, found)
		if found.is_empty():
			var game: Game = create.call(values, found)
			if game != null:
				found = game.errors
			if found.is_empty():
				_use(game)
				return true
		push_warning("Sauvegarde illisible : %s" % ", ".join(found))
	return false


## Renvoie false si la partie n'a pas pu être écrite. La salle d'essai n'est jamais enregistrée.
func save_game() -> bool:
	_autosave_left = AUTOSAVE_SECONDS
	return can_save() and SaveFile.write(_game.save_state(), free_save_path if is_free() else save_path)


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
	craft = game.craft
	union = game.union
	inspection = game.inspection
	works = game.works
	militia = game.militia
	offensive = game.offensive
	orders = game.orders
	transport = game.transport
	roadblocks = game.roadblocks
	upgrades = game.upgrades
	stats = game.stats
	story = game.story
	challenges = game.challenges
	_autosave_left = AUTOSAVE_SECONDS
