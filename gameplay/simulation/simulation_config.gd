class_name SimulationConfig
extends RefCounted
## Réglages de la boucle de simulation, lus depuis un fichier JSON.
## Une valeur absente ou invalide est signalée puis remplacée par sa valeur de secours.

const DEFAULT_PATH: String = "res://data/simulation.json"

var ticks_per_second: int = 10
var max_ticks_per_frame: int = 5
var speed_steps: Array[float] = [0.0, 1.0, 2.0, 3.0]
## Problèmes rencontrés au chargement (vide si tout va bien).
var errors: PackedStringArray = []


static func load_from_file(path: String = DEFAULT_PATH) -> SimulationConfig:
	if not FileAccess.file_exists(path):
		var missing: SimulationConfig = SimulationConfig.new()
		missing.errors.append("fichier introuvable : %s" % path)
		return missing
	return from_text(FileAccess.get_file_as_string(path))


static func from_text(text: String) -> SimulationConfig:
	var config: SimulationConfig = SimulationConfig.new()
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		config.errors.append("JSON illisible, ligne %d : %s" % [json.get_error_line(), json.get_error_message()])
		return config
	if not json.data is Dictionary:
		config.errors.append("le fichier doit contenir un objet JSON")
		return config
	var values: Dictionary = json.data
	config.ticks_per_second = config._read_positive_int(values, "ticks_per_second", config.ticks_per_second)
	config.max_ticks_per_frame = config._read_positive_int(values, "max_ticks_per_frame", config.max_ticks_per_frame)
	config._read_speed_steps(values)
	return config


func _read_positive_int(values: Dictionary, key: String, fallback: int) -> int:
	var value: Variant = values.get(key)
	if not value is float or value < 1.0 or value != floorf(value):
		errors.append("%s doit être un entier supérieur ou égal à 1" % key)
		return fallback
	return int(value)


func _read_speed_steps(values: Dictionary) -> void:
	var raw: Variant = values.get("speed_steps")
	var steps: Array[float] = []
	if raw is Array:
		for step: Variant in raw:
			if step is float and step >= 0.0:
				steps.append(step)
	if not raw is Array or steps.is_empty() or steps.size() != raw.size():
		errors.append("speed_steps doit être une liste non vide de nombres positifs ou nuls")
		return
	speed_steps = steps
