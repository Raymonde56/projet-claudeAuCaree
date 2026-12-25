extends Node
## Tout ce qui s'entend passe par ici (autoload `Sounds`) : volumes, sons d'interface, sons posés dans l'usine, musique.
##
## Rien à appeler pour un bouton : chaque bouton du jeu se fait entendre seul, au survol et au clic.

const BUSES: Array[StringName] = [&"Musique", &"Effets", &"Ambiance", &"Interface"]
const EFFECTS: StringName = &"Effets"
const INTERFACE: StringName = &"Interface"
const VOLUME_STEPS: int = 10
const FLAT_VOICES: int = 8
const POINT_VOICES: int = 16
## Écart de hauteur d'une fois à l'autre : la même pièce posée dix fois ne fait pas une mitraillette.
const PITCH_SPREAD: float = 0.04
## Distance, en mètres, à laquelle un son posé dans l'usine garde son volume.
const UNIT_SIZE: float = 7.0
const MAX_DISTANCE: float = 70.0
## Une alerte vient de sa direction, mais s'entend toujours comme si elle était à cette distance.
const ALERT_DISTANCE: float = 9.0

var bank: SoundBank = SoundBank.new()
var music: MusicDirector = MusicDirector.new()

var _flat: Array[AudioStreamPlayer] = []
var _points: Array[AudioStreamPlayer3D] = []
var _next_flat: int = 0
var _next_point: int = 0
# Son -> instant, en secondes, où il peut être rejoué.
var _ready_at: Dictionary[StringName, float] = {}
var _clock: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for error: String in bank.errors:
		push_error("Réglages du son : %s" % error)
	for i: int in FLAT_VOICES:
		var voice: AudioStreamPlayer = AudioStreamPlayer.new()
		add_child(voice)
		_flat.append(voice)
	for i: int in POINT_VOICES:
		var voice: AudioStreamPlayer3D = make_point_voice()
		add_child(voice)
		_points.append(voice)
	add_child(music)
	music.setup(bank)
	apply_volumes()
	get_tree().node_added.connect(_on_node_added)


func _process(delta: float) -> void:
	_clock += delta


# --- Jouer ---

## Joue un son partout pareil (interface, alertes). Renvoie faux s'il vient d'être joué ou n'existe pas.
func play(id: StringName, bus: StringName = EFFECTS) -> bool:
	var stream: AudioStream = _take(id)
	if stream == null:
		return false
	var voice: AudioStreamPlayer = _flat[_next_flat]
	_next_flat = (_next_flat + 1) % _flat.size()
	voice.stream = stream
	voice.bus = bus
	voice.volume_db = bank.get_value(id, "db", 0.0)
	voice.pitch_scale = _pick_pitch(id)
	voice.play()
	return true


## Joue un son à un endroit de la carte : plus loin, il est plus faible et plus sourd.
func play_at(id: StringName, point: Vector3) -> bool:
	var stream: AudioStream = _take(id)
	if stream == null:
		return false
	var voice: AudioStreamPlayer3D = _points[_next_point]
	_next_point = (_next_point + 1) % _points.size()
	voice.stream = stream
	voice.position = _bring_near(point) if bank.get_value(id, "duck", 0.0) > 0.0 else point
	voice.volume_db = bank.get_value(id, "db", 0.0)
	voice.pitch_scale = _pick_pitch(id)
	voice.play()
	return true


func _bring_near(point: Vector3) -> Vector3:
	var ear: AudioListener3D = get_viewport().get_audio_listener_3d()
	return point if ear == null else ear.global_position + (point - ear.global_position).limit_length(ALERT_DISTANCE)


static func make_point_voice() -> AudioStreamPlayer3D:
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	voice.bus = EFFECTS
	voice.unit_size = UNIT_SIZE
	voice.max_distance = MAX_DISTANCE
	voice.max_db = 0.0
	voice.panning_strength = 0.8
	return voice


func _take(id: StringName) -> AudioStream:
	if _clock < _ready_at.get(id, 0.0):
		return null
	var stream: AudioStream = bank.pick(id)
	if stream != null:
		_ready_at[id] = _clock + bank.get_value(id, "gap", 0.03)
		music.duck(bank.get_value(id, "duck", 0.0))
	return stream


# Un son à notes reste juste ; seuls ceux qui ont des versions changent aussi de hauteur.
func _pick_pitch(id: StringName) -> float:
	return randf_range(1.0 - PITCH_SPREAD, 1.0 + PITCH_SPREAD) if bank.get_variants(id).size() > 1 else 1.0


# --- Volumes ---

func get_volume(bus: StringName) -> int:
	return PlayerOptions.get_volume(bus, int(_get_bus(bus).get("volume", VOLUME_STEPS)))


## `steps` : de 0 (coupé) à VOLUME_STEPS.
func set_volume(bus: StringName, steps: int) -> void:
	PlayerOptions.set_volume(bus, clampi(steps, 0, VOLUME_STEPS))
	_apply_volume(bus)


func apply_volumes() -> void:
	for bus: StringName in BUSES:
		_apply_volume(bus)


# L'oreille compte en rapports : le carré donne des crans réguliers.
func _apply_volume(bus: StringName) -> void:
	var index: int = AudioServer.get_bus_index(bus)
	if index < 0:
		return
	var share: float = float(get_volume(bus)) / VOLUME_STEPS
	AudioServer.set_bus_mute(index, share <= 0.0)
	if share > 0.0:
		AudioServer.set_bus_volume_db(index, linear_to_db(share * share) + float(_get_bus(bus).get("db", 0.0)))


func _get_bus(bus: StringName) -> Dictionary:
	return bank.settings.get("buses", {}).get(String(bus), {})


# --- Interface ---

func _on_node_added(node: Node) -> void:
	var button: BaseButton = node as BaseButton
	if button == null or button.pressed.is_connected(_on_button_pressed):
		return
	button.pressed.connect(_on_button_pressed)
	button.mouse_entered.connect(_on_button_entered.bind(button))


func _on_button_pressed() -> void:
	play(&"ui_clic", INTERFACE)


func _on_button_entered(button: BaseButton) -> void:
	if not button.disabled:
		play(&"ui_survol", INTERFACE)
