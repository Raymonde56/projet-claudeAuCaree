class_name PlayerOptions
extends RefCounted
## Choix de la personne qui joue, communs à toutes ses parties.

const DEFAULT_PATH: String = "user://options.cfg"
const SECTION: String = "jeu"
const GUIDE: String = "guide"
const QUALITY: String = "image"
const VOLUME: String = "volume_%s"

static var path: String = DEFAULT_PATH


## Le guide du premier chapitre est affiché tant que personne ne l'a masqué.
static func shows_guide() -> bool:
	return _load().get_value(SECTION, GUIDE, true) == true


static func set_shows_guide(is_shown: bool) -> void:
	_save(GUIDE, is_shown)


## Palier de qualité d'image choisi, ou -1 pour le réglage automatique (GraphicsQuality.AUTO).
static func get_quality() -> int:
	var value: Variant = _load().get_value(SECTION, QUALITY, -1)
	return value if value is int else -1


static func set_quality(quality: int) -> void:
	_save(QUALITY, quality)


## Volume d'un groupe de sons (Musique, Effets, Ambiance, Interface), en crans.
static func get_volume(bus: String, default: int) -> int:
	var value: Variant = _load().get_value(SECTION, VOLUME % bus.to_lower(), default)
	return value if value is int else default


static func set_volume(bus: String, steps: int) -> void:
	_save(VOLUME % bus.to_lower(), steps)


static func _save(option: String, value: Variant) -> void:
	var file: ConfigFile = _load()
	file.set_value(SECTION, option, value)
	if file.save(path) != OK:
		push_warning("Options : le disque refuse l'écriture")


# Un fichier absent ou abîmé donne les choix de départ.
static func _load() -> ConfigFile:
	var file: ConfigFile = ConfigFile.new()
	return file if file.load(path) == OK else ConfigFile.new()
