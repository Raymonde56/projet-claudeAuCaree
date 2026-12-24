class_name PlayerOptions
extends RefCounted
## Choix de la personne qui joue, communs à toutes ses parties.

const DEFAULT_PATH: String = "user://options.cfg"
const SECTION: String = "jeu"
const GUIDE: String = "guide"

static var path: String = DEFAULT_PATH


## Le guide du premier chapitre est affiché tant que personne ne l'a masqué.
static func shows_guide() -> bool:
	return _load().get_value(SECTION, GUIDE, true) == true


static func set_shows_guide(is_shown: bool) -> void:
	var file: ConfigFile = _load()
	file.set_value(SECTION, GUIDE, is_shown)
	if file.save(path) != OK:
		push_warning("Options : le disque refuse l'écriture")


# Un fichier absent ou abîmé donne les choix de départ.
static func _load() -> ConfigFile:
	var file: ConfigFile = ConfigFile.new()
	return file if file.load(path) == OK else ConfigFile.new()
