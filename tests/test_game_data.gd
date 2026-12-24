extends TestCase
## Un fichier de réglages abîmé donne des erreurs claires, sans planter.

const TEMP_PATH: String = "user://test_reglages.json"
## Une carte peut se passer de routes, de sites et de veines, mais pas en avoir d'abîmés.
const OPTIONAL_KEYS: Array[String] = ["roads", "sites", "veins"]


func _write(text: String) -> void:
	var file: FileAccess = FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _load_all() -> Array[Array]:
	return [
		FactoryCatalog.load_from_file(TEMP_PATH).errors,
		Zone.load_from_file(TEMP_PATH).errors,
		MistrustSystem.new(TEMP_PATH).errors,
	]


func test_unreadable_files() -> void:
	for text: String in ["", "{", "[]", "null", "{}", '{"buildings": 3, "size": [1], "start": "dix"}']:
		_write(text)
		for errors: Array in _load_all():
			check(not errors.is_empty(), "erreur attendue pour « %s »" % text)
	DirAccess.remove_absolute(TEMP_PATH)


func _load_network() -> Array:
	var factory: FactorySystem = FactorySystem.new(FactoryCatalog.load_from_file(), Zone.load_from_file())
	return NetworkSystem.new(factory, TEMP_PATH).errors


func _load_sabotage() -> Array:
	var factory: FactorySystem = FactorySystem.new(FactoryCatalog.load_from_file(), Zone.load_from_file())
	return SabotageSystem.new(factory, NetworkSystem.new(factory), MistrustSystem.new(), 1, TEMP_PATH).errors


func _load_blackout() -> Array:
	var factory: FactorySystem = FactorySystem.new(FactoryCatalog.load_from_file(), Zone.load_from_file())
	return BlackoutSystem.new(factory, NetworkSystem.new(factory), MistrustSystem.new(), 1, TEMP_PATH).errors


func _load_infiltration() -> Array:
	var factory: FactorySystem = FactorySystem.new(FactoryCatalog.load_from_file(), Zone.load_from_file())
	var network: NetworkSystem = NetworkSystem.new(factory)
	var mistrust: MistrustSystem = MistrustSystem.new()
	return InfiltrationSystem.new(network, mistrust, SabotageSystem.new(factory, network, mistrust, 1), 1, TEMP_PATH).errors


func _load_logic() -> Array:
	var factory: FactorySystem = FactorySystem.new(FactoryCatalog.load_from_file(), Zone.load_from_file())
	return LogicSystem.new(factory, NetworkSystem.new(factory), TEMP_PATH).errors


## Retire ou remplace chaque valeur des vrais fichiers, une par une.
func test_each_value_is_checked() -> void:
	var loaders: Dictionary[String, Callable] = {
		FactoryCatalog.DEFAULT_PATH: func() -> Array: return FactoryCatalog.load_from_file(TEMP_PATH).errors,
		Zone.CENTRAL_PATH: func() -> Array: return Zone.load_from_file(TEMP_PATH).errors,
		MistrustSystem.DEFAULT_PATH: func() -> Array: return MistrustSystem.new(TEMP_PATH).errors,
		NetworkSystem.DEFAULT_PATH: _load_network,
		SabotageSystem.DEFAULT_PATH: _load_sabotage,
		BlackoutSystem.DEFAULT_PATH: _load_blackout,
		InfiltrationSystem.DEFAULT_PATH: _load_infiltration,
		LogicSystem.DEFAULT_PATH: _load_logic,
	}
	for path: String in loaders:
		var original: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		for key: String in original:
			var damaged: Dictionary = original.duplicate(true)
			damaged[key] = "abîmé"
			_write(JSON.stringify(damaged))
			check(not loaders[path].call().is_empty(), "%s : %s remplacé" % [path, key])
			if key in OPTIONAL_KEYS:
				continue
			damaged.erase(key)
			_write(JSON.stringify(damaged))
			check(not loaders[path].call().is_empty(), "%s : %s retiré" % [path, key])
	DirAccess.remove_absolute(TEMP_PATH)


func test_damaged_recipe() -> void:
	var values: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FactoryCatalog.DEFAULT_PATH))
	values["buildings"]["smelter"].erase("recipe")
	values["buildings"]["extractor"]["kind"] = "inconnu"
	_write(JSON.stringify(values))
	check_equal(FactoryCatalog.load_from_file(TEMP_PATH).errors.size(), 2, "recette absente et type inconnu")
	DirAccess.remove_absolute(TEMP_PATH)


func test_district_outside_zone() -> void:
	var values: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Zone.CENTRAL_PATH))
	values["districts"][0]["size"] = [100, 2]
	_write(JSON.stringify(values))
	check_equal(Zone.load_from_file(TEMP_PATH).errors.size(), 1, "quartier trop grand")
	DirAccess.remove_absolute(TEMP_PATH)


func test_unknown_breakable_building() -> void:
	var values: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SabotageSystem.DEFAULT_PATH))
	values["breakable"] = ["smelter", "conveyor", "inconnu", "core"]
	_write(JSON.stringify(values))
	check_equal(_load_sabotage().size(), 3, "convoyeur, type inconnu et noyau refusés")
	DirAccess.remove_absolute(TEMP_PATH)


func test_impossible_threat_values() -> void:
	var sabotage: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SabotageSystem.DEFAULT_PATH))
	for change: Array in [["break_share", 3.0], ["break_seconds", -1.0]]:
		var values: Dictionary = sabotage.duplicate(true)
		values[change[0]] = change[1]
		_write(JSON.stringify(values))
		check_equal(_load_sabotage().size(), 1, change[0])
	var blackout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BlackoutSystem.DEFAULT_PATH))
	blackout["duration_seconds"] = -5.0
	_write(JSON.stringify(blackout))
	check_equal(_load_blackout().size(), 1, "durée négative")
	DirAccess.remove_absolute(TEMP_PATH)


func test_missing_building() -> void:
	var values: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FactoryCatalog.DEFAULT_PATH))
	values["buildings"].erase("extractor")
	_write(JSON.stringify(values))
	check_equal(FactoryCatalog.load_from_file(TEMP_PATH).errors.size(), 1, "extracteur absent")
	DirAccess.remove_absolute(TEMP_PATH)


func test_missing_network_rules() -> void:
	var original: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(NetworkSystem.DEFAULT_PATH))
	for type_id: String in ["core", "extractor"]:
		var values: Dictionary = original.duplicate(true)
		values["nodes"].erase(type_id)
		_write(JSON.stringify(values))
		check_equal(_load_network().size(), 1, "%s absent" % type_id)
	DirAccess.remove_absolute(TEMP_PATH)
