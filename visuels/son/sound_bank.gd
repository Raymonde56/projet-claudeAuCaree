class_name SoundBank
extends RefCounted
## Les fichiers sonores du jeu et leur réglage (data/sounds.json). Un son peut avoir plusieurs versions, tirées au hasard.

const SETTINGS_PATH: String = "res://data/sounds.json"
const SCHEMA: Dictionary = {
	"buses": {JsonFile.ANY: {"volume": TYPE_FLOAT, "db": TYPE_FLOAT}},
	"loops": {"machines_db": TYPE_FLOAT, "trucks_db": TYPE_FLOAT},
	"machines": {JsonFile.ANY: TYPE_STRING},
	"placed": {JsonFile.ANY: TYPE_STRING},
	"events": {JsonFile.ANY: TYPE_DICTIONARY},
	"music": {JsonFile.ANY: TYPE_FLOAT},
}
const SOUNDS: String = "res://assets/audio/sons/%s.ogg"
const MUSIC: String = "res://assets/audio/musique/%s.ogg"
const MOST_VARIANTS: int = 6

var settings: Dictionary = {}
var errors: Array[String] = []

var _variants: Dictionary[StringName, Array] = {}
var _last: Dictionary[StringName, int] = {}
var _random: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	settings = JsonFile.load_dictionary(SETTINGS_PATH, SCHEMA, errors)


## Une version du son, jamais deux fois la même de suite. Null s'il n'existe pas.
func pick(id: StringName) -> AudioStream:
	var variants: Array = get_variants(id)
	if variants.is_empty():
		return null
	var index: int = _random.randi_range(0, variants.size() - 1)
	if variants.size() > 1 and index == _last.get(id, -1):
		index = (index + 1) % variants.size()
	_last[id] = index
	return variants[index]


func get_variants(id: StringName) -> Array:
	if not _variants.has(id):
		_variants[id] = _find_variants(id)
	return _variants[id]


## Son qui tourne en boucle, ou null.
func get_loop(id: StringName) -> AudioStream:
	return _make_loop(SOUNDS % id)


func get_music(id: StringName, is_looping: bool = true) -> AudioStream:
	return _make_loop(MUSIC % id) if is_looping else _load(MUSIC % id)


## Réglage d'un évènement : « gap », « db » ou « duck ».
func get_value(id: StringName, key: String, default: float) -> float:
	var entry: Dictionary = settings.get("events", {}).get(String(id), {})
	return float(entry.get(key, default))


## Volume des boucles : « machines_db » ou « trucks_db ».
func get_loop_db(key: String) -> float:
	return float(settings.get("loops", {}).get(key, 0.0))


## Son associé à un type de bâtiment dans la table `table`, ou un nom vide.
func find(table: String, type_id: StringName) -> StringName:
	return StringName(str(settings.get(table, {}).get(String(type_id), "")))


func get_music_value(key: String, default: float) -> float:
	return float(settings.get("music", {}).get(key, default))


func _find_variants(id: StringName) -> Array:
	var single: AudioStream = _load(SOUNDS % id)
	if single != null:
		return [single]
	var found: Array = []
	for i: int in range(1, MOST_VARIANTS + 1):
		var stream: AudioStream = _load(SOUNDS % ("%s_%d" % [id, i]))
		if stream == null:
			break
		found.append(stream)
	if found.is_empty():
		push_warning("Son introuvable : %s" % id)
	return found


func _make_loop(path: String) -> AudioStream:
	var stream: AudioStreamOggVorbis = _load(path) as AudioStreamOggVorbis
	if stream != null:
		stream.loop = true
	return stream


func _load(path: String) -> AudioStream:
	return load(path) as AudioStream if ResourceLoader.exists(path) else null
