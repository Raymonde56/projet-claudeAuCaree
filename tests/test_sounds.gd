extends TestCase
## Sons et musiques : fichiers présents, volumes gardés, musique qui suit l'usine.

const SOURCES: Array[String] = ["res://visuels/son/world_sounds.gd", "res://visuels/son/sounds.gd", "res://visuels/effets/machine_effects.gd",
		"res://gameplay/proto/prototype.gd", "res://ui/son/sound_panel.gd"]


func test_every_sound_exists() -> void:
	var bank: SoundBank = SoundBank.new()
	check(bank.errors.is_empty(), "réglages lisibles : %s" % [bank.errors])
	var asked: Dictionary[String, bool] = {}
	for id: String in bank.settings["events"]:
		asked[id] = true
	for id: String in bank.settings["placed"].values():
		asked[id] = true
	var finder: RegEx = RegEx.create_from_string("(?:_play|_play_on|_play_at|Sounds\\.play|Sounds\\.play_at)\\(&\"(\\w+)\"(?: if [^,)]*(?:\\([^)]*\\))? else &\"(\\w+)\")?")
	for path: String in SOURCES:
		for found: RegExMatch in finder.search_all(FileAccess.get_file_as_string(path)):
			asked[found.get_string(1)] = true
			if found.get_string(2) != "":
				asked[found.get_string(2)] = true
	check(asked.size() > 40, "sons demandés par le jeu : %d" % asked.size())
	for id: String in asked:
		check(not bank.get_variants(id).is_empty(), "son manquant : %s" % id)
	for id: String in bank.settings["machines"].values() + ["ambiance_dehors", "ambiance_usine", String(WorldSounds.TRUCK), String(WorldSounds.TRAIN)]:
		check(bank.get_loop(id) != null and (bank.get_loop(id) as AudioStreamOggVorbis).loop, "boucle manquante : %s" % id)


func test_every_working_machine_has_a_voice() -> void:
	var bank: SoundBank = SoundBank.new()
	for type: BuildingType in SimulationRunner.factory.catalog.types.values():
		if type.kind == BuildingType.Kind.MACHINE:
			check(bank.find("machines", type.id) != &"", "machine muette : %s" % type.id)


func test_factory_layers_last_the_same_time() -> void:
	var bank: SoundBank = SoundBank.new()
	var seconds: float = bank.get_music(&"usine_base").get_length()
	for layer: StringName in MusicDirector.LAYERS:
		check(absf(bank.get_music(StringName("usine_" + layer)).get_length() - seconds) < 0.001, "couche décalée : %s" % layer)


func test_volume_is_kept() -> void:
	var kept_path: String = PlayerOptions.path
	PlayerOptions.path = "user://test_sons.cfg"
	Sounds.set_volume(&"Musique", 3)
	check_equal(Sounds.get_volume(&"Musique"), 3, "volume retenu")
	Sounds.set_volume(&"Musique", 0)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Musique")), "zéro coupe la musique")
	var panel: SoundPanel = SoundPanel.new()
	check_equal(panel.get_child_count(), Sounds.BUSES.size(), "un curseur par groupe")
	panel.free()
	DirAccess.remove_absolute(PlayerOptions.path)
	PlayerOptions.path = kept_path
	Sounds.apply_volumes()
	check(not AudioServer.is_bus_mute(AudioServer.get_bus_index(&"Musique")), "le choix d'avant revient")


func test_music_follows_the_factory() -> void:
	var music: MusicDirector = _make_music()
	check_equal(music.piece, MusicDirector.FACTORY, "l'usine ouvre la partie")
	music.wanted[&"machines"] = 1.0
	_play(music, 3.0)
	check(music.levels[&"machines"] > 0.3 and music.levels[&"machines"] < 0.7, "une couche entre peu à peu")
	music.is_attacked = true
	_play(music, 0.1)
	check_equal(music.piece, MusicDirector.THREAT, "une attaque change la musique")
	_play(music, 400.0)
	check_equal(music.piece, MusicDirector.THREAT, "tant qu'elle dure")
	music.is_attacked = false
	_play(music, 0.1)
	check_equal(music.piece, MusicDirector.FACTORY, "puis l'usine reprend")
	music.free()


func test_village_waltz_comes_only_in_calm() -> void:
	var music: MusicDirector = _make_music()
	music.is_village_welcome = true
	_play(music, 280.0)
	check_equal(music.piece, MusicDirector.VILLAGE, "la valse après deux tours")
	music.is_village_welcome = false
	_play(music, 0.1)
	check_equal(music.piece, MusicDirector.FACTORY, "une alerte la chasse")
	_play(music, 280.0)
	check_equal(music.piece, MusicDirector.SILENCE, "sans village, un silence")
	_play(music, 30.0)
	check_equal(music.piece, MusicDirector.FACTORY, "puis on reprend")
	music.play_ending()
	_play(music, 60.0)
	check(music.piece in [MusicDirector.SILENCE, MusicDirector.FACTORY], "la fin ne boucle pas")
	music.free()


## La licence CC BY oblige à nommer chaque auteur dans le jeu : le tableau des sources et la page doivent dire la même chose.
func test_credits_name_every_author() -> void:
	var shown: Dictionary[String, String] = {}
	for section: Dictionary in CreditsPanel.load_sections():
		for entry: Dictionary in section["entries"]:
			shown[entry["name"]] = "\n".join(PackedStringArray(entry["links"]))
	var recordings: int = 0
	for line: String in FileAccess.get_file_as_string("res://assets/audio/CREDITS.md").split("\n"):
		var cells: PackedStringArray = line.split("|")
		if line.begins_with("| `") and cells.size() == 7 and cells[3].strip_edges() == "CC BY 3.0":
			recordings += 1
			var author: String = cells[2].strip_edges()
			check(shown.get(author, "").contains(cells[4].strip_edges()), "crédit manquant : %s" % author)
	check(recordings > 30, "enregistrements CC BY lus : %d" % recordings)


## Un train chargé peut attendre que la voie unique se libère : pas de corne avant qu'il bouge.
func test_a_train_sounds_its_horn_when_it_really_leaves() -> void:
	var before: Game = SimulationRunner._game
	var errors: Array[String] = []
	SimulationRunner._use(Game.new(SimulationConfig.load_from_file(), 3, false, {}, FreeMap.find(&"region", errors)))
	var factory: FactorySystem = SimulationRunner.factory
	factory.credits = 20000
	var line: TransportLine = SimulationRunner.transport.add_line(
			factory.place(TransportSystem.STATION, Vector2i(70, 15), 0), factory.place(TransportSystem.STATION, Vector2i(4, 15), 0))
	var world: WorldSounds = WorldSounds.new()
	var placed: Array[Truck] = []
	world._find_truck = func(truck: Truck) -> Transform3D:
		placed.append(truck)
		return Transform3D.IDENTITY
	world._on_truck_state_changed(line.id, line.trucks[0].id, Truck.LOADED)
	check_equal(world.sound_departures(), 0, "chargé mais retenu en gare : silence")
	line.trucks[0].position = 0.5
	check_equal(world.sound_departures(), 1, "il part : la corne")
	check_equal(world.sound_departures(), 0, "une seule fois")
	check(placed.size() == 1 and placed[0] == line.trucks[0], "la corne sonne à la place du train")
	world.free()
	if before != null:
		SimulationRunner._use(before)


func _make_music() -> MusicDirector:
	var music: MusicDirector = MusicDirector.new()
	Sounds.add_child(music)
	music.set_process(false)
	music.setup(Sounds.bank)
	music.open_game()
	return music


func _play(music: MusicDirector, seconds: float) -> void:
	for i: int in int(seconds / 0.1):
		music.advance(0.1)
