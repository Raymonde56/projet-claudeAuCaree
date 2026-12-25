class_name WorldSounds
extends Node3D
## Ce qui s'entend dans l'usine : les machines proches de la vue, les camions, l'air, et chaque évènement de la partie.
##
## Une machine à l'arrêt se tait. C'est l'information la plus utile du son : une zone coupée devient silencieuse.
## Lit la simulation sans jamais la modifier.

const VOICES: int = 12
## Trois machines du même type suffisent à dire « il y en a beaucoup ».
const VOICES_PER_SOUND: int = 3
const TRUCK_VOICES: int = 2
const SCAN_SECONDS: float = 0.2
## Au-delà, une machine ne s'entend pas.
const REACH: float = 26.0
## Vitesse des fondus, en part de volume par seconde.
const FADE_SPEED: float = 3.0
const PAUSE_SPEED: float = 5.0
const PITCH_SPREAD: float = 0.05
## Une machine ralentie par une surcharge peine : plus grave.
const SLOWED_PITCH: float = 0.82
## Le temps accéléré s'entend un peu, sans dessin animé.
const HASTE_PITCH: float = 0.05
## L'oreille se tient entre le centre de la vue et la caméra : de haut, l'usine s'éloigne.
const EAR_SHARE: float = 0.35
## Distances de caméra où le vent commence à passer devant l'usine, puis la couvre.
const NEAR_VIEW: float = 10.0
const FAR_VIEW: float = 45.0
const LOUD_MACHINES: float = 5.0
## Rien ne se fait entendre pendant que la carte se remplit.
const QUIET_START: float = 0.6
const CORE: StringName = &"core"
const CONVEYOR: StringName = &"conveyor"
const GENERATOR: StringName = &"generator"
const TRUCK: StringName = &"camion"
const TRAIN: StringName = &"train"

## Une boucle posée sur une machine ou un camion.
class Voice extends RefCounted:
	var player: AudioStreamPlayer3D
	var target: Object
	var sound: StringName
	var pitch: float = 1.0
	var share: float = 0.0
	var is_wanted: bool = false


var _camera_pivot: Node3D
var _camera: Camera3D
var _find_truck: Callable
var _ear: AudioListener3D = AudioListener3D.new()
var _voices: Array[Voice] = []
var _outside: AudioStreamPlayer = AudioStreamPlayer.new()
var _inside: AudioStreamPlayer = AudioStreamPlayer.new()
var _presence: float = 0.0
var _scan_left: float = 0.0
var _age: float = 0.0
var _loud: float = 0.0
var _was_running: bool = true
# Bâtiment -> cellule et type : un bâtiment retiré n'est plus dans l'usine quand il faut l'entendre.
var _places: Dictionary[int, Vector3] = {}
var _types: Dictionary[int, StringName] = {}
var _broken: Dictionary[int, bool] = {}
# Trains chargés encore en gare : la voie unique peut les y retenir, la corne attend le départ.
var _loaded_trains: Array[Truck] = []
var _factory: FactorySystem


## `camera_pivot` : point du sol au centre de la vue, avec une Camera3D nommée « Camera ».
## `find_truck` : fonction(Truck) -> Transform3D.
func setup(camera_pivot: Node3D, find_truck: Callable) -> void:
	_camera_pivot = camera_pivot
	_camera = camera_pivot.get_node("Camera")
	_find_truck = find_truck
	_factory = SimulationRunner.factory
	add_child(_ear)
	_ear.make_current()
	for i: int in VOICES + TRUCK_VOICES:
		var voice: Voice = Voice.new()
		voice.player = Sounds.make_point_voice()
		add_child(voice.player)
		_voices.append(voice)
	_start_air(_outside, &"ambiance_dehors")
	_start_air(_inside, &"ambiance_usine")
	for building: Building in _factory.buildings.values():
		_remember(building)
	_connect_events()
	Sounds.music.open_game()


## `speed` : vitesse du jeu, 0 quand le temps est arrêté.
func refresh(delta: float, speed: float) -> void:
	_age += delta
	_place_ear()
	var is_running: bool = SimulationRunner.running
	if is_running != _was_running and _age > QUIET_START:
		Sounds.play(&"ui_ferme" if is_running else &"ui_ouvre", Sounds.INTERFACE)
	_was_running = is_running
	_presence = move_toward(_presence, 1.0 if speed > 0.0 else 0.0, delta * PAUSE_SPEED)
	_scan_left -= delta
	if _scan_left <= 0.0:
		_scan_left = SCAN_SECONDS
		_scan()
		_feel_mood()
	sound_departures()
	for voice: Voice in _voices:
		_follow(voice, delta, speed)
	_blow(delta)


# --- Boucles ---

func _scan() -> void:
	for voice: Voice in _voices:
		voice.is_wanted = false
	var nearby: Array[Building] = []
	var belt: Building = null
	var belt_distance: float = REACH
	for building: Building in _factory.buildings.values():
		var distance: float = _get_place(building).distance_to(_ear.position)
		if distance > REACH:
			continue
		if building.is_belt():
			if distance < belt_distance and building.segment != null and not building.segment.items.is_empty():
				belt = building
				belt_distance = distance
		elif _is_humming(building):
			nearby.append(building)
	nearby.sort_custom(func(a: Building, b: Building) -> bool:
		return _get_place(a).distance_squared_to(_ear.position) < _get_place(b).distance_squared_to(_ear.position))
	_loud = clampf(nearby.size() / LOUD_MACHINES, 0.0, 1.0)
	if belt != null:
		nearby.push_front(belt)
	var counts: Dictionary[StringName, int] = {}
	var used: int = 0
	for building: Building in nearby:
		var sound: StringName = Sounds.bank.find("machines", CONVEYOR if building.is_belt() else building.type.id)
		if used >= VOICES or sound == &"" or counts.get(sound, 0) >= VOICES_PER_SOUND:
			continue
		counts[sound] = counts.get(sound, 0) + 1
		used += 1
		# Le tapis entendu change quand la vue bouge : une seule voix, qui se déplace.
		_claim(_factory if building.is_belt() else building as Object, sound, _get_place(building), building.id)
	_scan_trucks()


func _is_humming(building: Building) -> bool:
	if building.type.id == CORE:
		return SimulationRunner.network.is_online(building)
	if building.type.id == GENERATOR:
		return building.state != Building.BROKEN and SimulationRunner.network.is_online(building)
	return building.is_machine() and (building.state == Building.RUNNING or building.state == Building.SLOWED)


func _scan_trucks() -> void:
	var used: int = 0
	for line: TransportLine in SimulationRunner.transport.lines:
		for truck: Truck in line.trucks:
			if used >= TRUCK_VOICES or not truck.is_on_road() or truck.is_broken or truck.still_seconds > 0.0:
				continue
			var place: Vector3 = (_find_truck.call(truck) as Transform3D).origin
			if place.distance_to(_ear.position) <= REACH:
				used += 1
				_claim(truck, TRAIN if line.is_rail else TRUCK, place, truck.id)


# Garde la voix déjà posée sur `target`, ou en prend une libre.
func _claim(target: Object, sound: StringName, place: Vector3, seed_id: int) -> void:
	var free: Voice = null
	for voice: Voice in _voices:
		if voice.target == target and voice.sound == sound:
			voice.is_wanted = true
			voice.player.position = place
			return
		if voice.target == null and free == null:
			free = voice
	if free == null:
		return
	var stream: AudioStream = Sounds.bank.get_loop(sound)
	if stream == null:
		return
	free.target = target
	free.sound = sound
	free.is_wanted = true
	free.share = 0.0
	# Deux machines voisines ne battent jamais ensemble.
	free.pitch = 1.0 + PITCH_SPREAD * (fposmod(seed_id * 0.618, 1.0) * 2.0 - 1.0)
	free.player.position = place
	free.player.stream = stream
	free.player.volume_db = MusicDirector.SILENT_DB
	free.player.play(fposmod(seed_id * 0.381, 1.0) * stream.get_length())


func _follow(voice: Voice, delta: float, speed: float) -> void:
	if voice.target == null:
		return
	voice.share = move_toward(voice.share, 1.0 if voice.is_wanted else 0.0, delta * FADE_SPEED)
	if voice.share <= 0.0 and not voice.is_wanted:
		voice.player.stop()
		voice.target = null
		return
	var truck: Truck = voice.target as Truck
	if truck != null:
		voice.player.position = (_find_truck.call(truck) as Transform3D).origin
	var building: Building = voice.target as Building
	var effort: float = SLOWED_PITCH if building != null and building.state == Building.SLOWED else 1.0
	voice.player.pitch_scale = voice.pitch * effort * (1.0 + HASTE_PITCH * maxf(speed - 1.0, 0.0))
	var trim: float = Sounds.bank.get_loop_db("trucks_db" if truck != null else "machines_db")
	voice.player.volume_db = maxf(linear_to_db(voice.share * _presence), MusicDirector.SILENT_DB) + trim
	voice.player.stream_paused = _presence <= 0.0


# --- Air ---

func _start_air(player: AudioStreamPlayer, sound: StringName) -> void:
	player.bus = &"Ambiance"
	player.volume_db = MusicDirector.SILENT_DB
	player.stream = Sounds.bank.get_loop(sound)
	add_child(player)
	player.play()


# De près, la halle ; de loin, le vent.
func _blow(delta: float) -> void:
	var height: float = clampf(inverse_lerp(NEAR_VIEW, FAR_VIEW, _camera.position.length()), 0.0, 1.0)
	_breathe(_outside, lerpf(0.35, 1.0, height) * (1.0 - 0.3 * _loud), delta)
	_breathe(_inside, lerpf(1.0, 0.15, height), delta)


func _breathe(player: AudioStreamPlayer, wanted: float, delta: float) -> void:
	player.volume_db = maxf(linear_to_db(move_toward(db_to_linear(player.volume_db), wanted, delta * 0.5)), MusicDirector.SILENT_DB)


func _place_ear() -> void:
	_ear.position = _camera_pivot.position.lerp(_camera.global_position, EAR_SHARE)
	_ear.rotation = Vector3(0.0, _camera_pivot.rotation.y, 0.0)


# --- Musique ---

func _feel_mood() -> void:
	var music: MusicDirector = Sounds.music
	var bank: SoundBank = Sounds.bank
	var network: NetworkSystem = SimulationRunner.network
	var busy: int = 0
	var nodes: int = 0
	var is_core_lit: bool = false
	for building: Building in _factory.buildings.values():
		if building.type.id == CORE:
			is_core_lit = network.is_online(building)
		elif building.is_machine() and (building.state == Building.RUNNING or building.state == Building.SLOWED):
			busy += 1
		elif network.is_node(building.type.id) and network.is_online(building):
			nodes += 1
	var mistrust: float = SimulationRunner.mistrust.value
	music.is_menu_open = not SimulationRunner.running
	music.is_attacked = is_attacked()
	music.is_village_welcome = SimulationRunner.get_chapter() > 1 and mistrust < bank.get_music_value("village_below", 45.0) and not _is_alarmed()
	music.wanted[&"base"] = 1.0 if is_core_lit else MusicDirector.DARK_SHARE
	music.wanted[&"machines"] = busy / bank.get_music_value("busy_machines", 6.0) if is_core_lit else 0.0
	music.wanted[&"reseau"] = nodes / bank.get_music_value("busy_nodes", 8.0) if is_core_lit else 0.0
	music.wanted[&"tension"] = 1.0 if _is_alarmed() else smoothstep(
			bank.get_music_value("tension_from", 30.0), bank.get_music_value("tension_full", 80.0), mistrust)


## On vient pour le noyau : assaut de la milice, ou vague du dernier chapitre.
static func is_attacked() -> bool:
	return SimulationRunner.militia.phase == MilitiaSystem.ASSAULT or SimulationRunner.offensive.phase == OffensiveSystem.WAVE


func _is_alarmed() -> bool:
	return SimulationRunner.militia.phase == MilitiaSystem.WARNING or SimulationRunner.offensive.phase == OffensiveSystem.WARNING \
			or SimulationRunner.union.phase == UnionSystem.STRIKE or not SimulationRunner.sabotage.saboteurs.is_empty() \
			or SimulationRunner.infiltration.technician != null


# --- Évènements ---

func _connect_events() -> void:
	Events.building_placed.connect(_on_building_placed)
	Events.building_removed.connect(_on_building_removed)
	Events.building_rotated.connect(func(id: int, _steps: int) -> void: _play_on(&"tourner", id))
	Events.operator_changed.connect(func(id: int, operator: StringName) -> void:
		_play_on(&"ouvrier_parti" if operator == Building.ROBOT else &"ouvrier_revenu", id))
	Events.machine_state_changed.connect(_on_machine_state_changed)
	Events.network_link_added.connect(func(_id: int, _from: int, to: int) -> void: _play_on(&"cable_pose", to))
	Events.network_link_changed.connect(_on_link_changed)
	Events.core_state_changed.connect(func(is_lit: bool) -> void: _play(&"noyau_rallume" if is_lit else &"noyau_eteint"))
	Events.zone_power_changed.connect(func(_zone: StringName, is_powered: bool) -> void: _play(&"maison_allumee" if is_powered else &"maison_eteinte"))
	Events.logic_signal_changed.connect(func(id: int, _active: bool) -> void: _play_on(&"signal_logique", id))
	Events.delivery_completed.connect(func(id: int, _resource: StringName, _amount: int) -> void: _play_on(&"livraison", id))
	Events.house_state_changed.connect(_on_house_state_changed)
	Events.family_moved.connect(func(id: int, _is_leaving: bool) -> void: _play_on(&"famille_en_route", id))
	Events.mistrust_threshold_crossed.connect(func(_threshold: float, is_rising: bool) -> void: _play(&"mefiance_monte" if is_rising else &"mefiance_baisse"))
	Events.human_action_started.connect(_on_human_action)
	Events.union_phase_changed.connect(_on_union_phase_changed)
	Events.union_agreement_changed.connect(func(is_signed: bool) -> void: _play(&"accord_signe" if is_signed else &"preavis"))
	Events.inspection_phase_changed.connect(func(phase: StringName) -> void:
		if phase == InspectionSystem.NOTICE:
			_play(&"controle"))
	Events.inspection_ended.connect(func(_criterion: StringName, result: StringName) -> void:
		_play(&"tampon_bon" if result == InspectionSystem.PASSED or result == InspectionSystem.FORGED else &"tampon_mauvais"))
	Events.militia_shift_ended.connect(func(was_assault: bool) -> void:
		if was_assault:
			_play(&"vague_repoussee"))
	Events.offensive_wave_ended.connect(func(was_repelled: bool) -> void:
		if was_repelled:
			_play(&"vague_repoussee"))
	Events.pylon_fired.connect(func(id: int, _human: int) -> void: _play_on(&"pylone_tir", id))
	Events.road_blocked_changed.connect(func(cell: Vector2i, is_blocked: bool) -> void: _play_at(&"barrage" if is_blocked else &"barrage_leve", _to_place(cell)))
	Events.truck_broken_changed.connect(_on_truck_broken_changed)
	Events.truck_state_changed.connect(_on_truck_state_changed)
	Events.rail_restored.connect(func() -> void: _play(&"chantier_etape"))
	Events.order_phase_changed.connect(func(phase: StringName) -> void:
		if phase == OrderSystem.OFFERED:
			_play(&"commande_proposee"))
	Events.order_finished.connect(func(_id: StringName, was_kept: bool) -> void: _play(&"commande_tenue" if was_kept else &"commande_manquee"))
	Events.work_stage_finished.connect(func(id: int, _stage: int, _is_done: bool) -> void: _play_on(&"chantier_etape", id))
	Events.upgrade_bought.connect(func(_id: StringName) -> void: _play(&"amelioration"))
	Events.challenge_completed.connect(func(_id: StringName) -> void: _play(&"defi"))
	Events.objective_completed.connect(func(_id: StringName) -> void: _play(&"objectif"))
	Events.dilemma_offered.connect(func(_id: StringName) -> void: _play(&"choix"))
	Events.journal_reached.connect(func(_id: StringName) -> void: _play(&"journal_atteint"))
	Events.story_entry_unlocked.connect(_on_story_entry_unlocked)


func _on_building_placed(id: int, type_id: StringName, _cell: Vector2i, _steps: int) -> void:
	var building: Building = _factory.buildings.get(id)
	if building == null:
		return
	_remember(building)
	var sound: StringName = Sounds.bank.find("placed", type_id)
	if sound == &"":
		sound = &"pose_tapis" if building.is_conveyor() else &"pose_machine"
	_play_on(sound, id)


func _on_building_removed(id: int, _cause: StringName) -> void:
	var type_id: StringName = _types.get(id, &"")
	var sound: StringName = Sounds.bank.find("placed", type_id)
	_play_on(sound if sound != &"" else &"demolir", id)
	_places.erase(id)
	_types.erase(id)
	_broken.erase(id)


func _on_machine_state_changed(id: int, state: StringName) -> void:
	if state == Building.BROKEN:
		_broken[id] = true
		_play_on(&"machine_cassee", id)
	elif _broken.erase(id):
		_play_on(&"machine_reparee", id)


func _on_link_changed(link_id: int, state: StringName) -> void:
	var link: NetworkLink = SimulationRunner.network.links.get(link_id)
	if state == NetworkLink.CUT and link != null:
		_play_on(&"cable_coupe", link.to.id)


func _on_house_state_changed(id: int, state: StringName) -> void:
	if state == VillageSystem.SERVED:
		_play_on(&"maison_allumee", id)
	elif state == VillageSystem.OUTAGE:
		_play_on(&"maison_eteinte", id)


func _on_human_action(type: StringName, cell: Vector2i) -> void:
	match type:
		SabotageSystem.CUT_ACTION, SabotageSystem.BREAK_ACTION:
			_play(&"intrus")
		InfiltrationSystem.ACTION:
			_play(&"technicien")
		MilitiaSystem.ACTION:
			_play(&"milice")
		OffensiveSystem.ACTION:
			_play(&"offensive")
		BlackoutSystem.ACTION:
			_play_at(&"preavis", _to_place(cell))


func _on_union_phase_changed(phase: StringName) -> void:
	if phase == UnionSystem.NOTICE:
		_play(&"preavis")
	elif phase == UnionSystem.STRIKE:
		_play(&"greve")


func _on_truck_broken_changed(_line: int, truck_id: int, is_broken: bool) -> void:
	_play_at(&"camion_panne" if is_broken else &"machine_reparee", _find_truck_place(truck_id))


func _on_truck_state_changed(line_id: int, truck_id: int, state: StringName) -> void:
	if state != Truck.LOADED:
		return
	if SimulationRunner.transport.lines.any(func(line: TransportLine) -> bool: return line.id == line_id and line.is_rail):
		_loaded_trains.append(SimulationRunner.transport.get_truck(truck_id))
	else:
		_play_at(&"camion_klaxon", _find_truck_place(truck_id))


## Sonne la corne des trains qui viennent de quitter leur gare, et renvoie leur nombre.
func sound_departures() -> int:
	var leaving: Array[Truck] = _loaded_trains.filter(func(train: Truck) -> bool: return train.position > 0.0)
	for train: Truck in leaving:
		_loaded_trains.erase(train)
		_play_at(&"train_depart", _find_truck_place(train.id))
	return leaving.size()


func _on_story_entry_unlocked(_id: StringName, type: StringName) -> void:
	if _age < QUIET_START:
		return
	if type == &"journal":
		_play(&"journal")
	elif type == &"ending":
		Sounds.music.play_ending()


# --- Outils ---

func _play(sound: StringName) -> void:
	if _age >= QUIET_START:
		Sounds.play(sound)


func _play_at(sound: StringName, place: Vector3) -> void:
	if _age >= QUIET_START:
		Sounds.play_at(sound, place)


func _play_on(sound: StringName, building_id: int) -> void:
	if _places.has(building_id):
		_play_at(sound, _places[building_id])


func _find_truck_place(truck_id: int) -> Vector3:
	var truck: Truck = SimulationRunner.transport.get_truck(truck_id)
	return (_find_truck.call(truck) as Transform3D).origin if truck != null else _ear.position


func _remember(building: Building) -> void:
	_places[building.id] = _get_place(building)
	_types[building.id] = building.type.id
	if building.state == Building.BROKEN:
		_broken[building.id] = true


func _get_place(building: Building) -> Vector3:
	return _to_place(building.cell)


func _to_place(cell: Vector2i) -> Vector3:
	return Vector3(cell.x, 0.5, cell.y)
