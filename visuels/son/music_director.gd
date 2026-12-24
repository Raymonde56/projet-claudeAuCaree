class_name MusicDirector
extends Node
## Choisit la musique et la fait suivre l'usine.
##
## « usine » a quatre couches superposées. La base joue toujours ; le rythme des machines entre quand elles tournent, les
## arpèges quand le réseau s'étend, les cordes graves quand la méfiance monte. Une attaque passe à « menace ».

const TITLE: StringName = &"titre"
const FACTORY: StringName = &"usine"
const VILLAGE: StringName = &"village"
const THREAT: StringName = &"menace"
const ENDING: StringName = &"fin"
const SILENCE: StringName = &""
const LAYERS: Array[StringName] = [&"base", &"machines", &"reseau", &"tension"]
const BUS: StringName = &"Musique"
const SILENT_DB: float = -60.0
## Durées de fondu, en secondes : l'attaque surprend, le reste glisse.
const FADE: float = 3.0
const FAST_FADE: float = 1.0
## Secondes pour qu'une couche entre ou sorte tout à fait.
const LAYER_FADE: float = 6.0
const DUCK_SHARE: float = 0.5
const DUCK_IN: float = 0.15
const DUCK_OUT: float = 1.6
## Part de la musique qui reste quand un menu arrête le temps.
const MENU_SHARE: float = 0.55
## Part de la base qui reste quand le noyau est éteint : le silence d'une zone coupée.
const DARK_SHARE: float = 0.25

var piece: StringName = SILENCE
## Ce que l'usine demande, de 0 à 1 par couche.
var wanted: Dictionary[StringName, float] = {&"base": 1.0, &"machines": 0.0, &"reseau": 0.0, &"tension": 0.0}
var levels: Dictionary[StringName, float] = {&"base": 1.0, &"machines": 0.0, &"reseau": 0.0, &"tension": 0.0}
var is_attacked: bool = false
var is_menu_open: bool = false
## Les habitants vivent sur cette carte, et la méfiance laisse passer leur valse.
var is_village_welcome: bool = false

var _bank: SoundBank
var _players: Array[AudioStreamPlayer] = [AudioStreamPlayer.new(), AudioStreamPlayer.new()]
var _shares: Array[float] = [0.0, 0.0]
var _gains: Array[float] = [0.0, 0.0]
var _current: int = 0
var _fade: float = FADE
var _is_in_game: bool = false
# Secondes avant le morceau suivant : le fondu commence avant que le morceau reprenne au début.
var _left: float = 0.0
var _duck_left: float = 0.0
var _duck: float = 1.0
var _menu: float = 1.0
var _factory_mix: AudioStreamSynchronized


func setup(bank: SoundBank) -> void:
	_bank = bank
	for player: AudioStreamPlayer in _players:
		player.bus = BUS
		add_child(player)


## Écran de titre.
func open_title() -> void:
	_is_in_game = false
	_play(TITLE)


## Une partie commence : l'usine reprend au début.
func open_game() -> void:
	_is_in_game = true
	is_attacked = false
	for layer: StringName in LAYERS:
		levels[layer] = 1.0 if layer == &"base" else 0.0
	_play(FACTORY)


## Fin de chapitre : le thème une fois, puis un long silence.
func play_ending() -> void:
	if _is_in_game and not is_attacked:
		_play(ENDING, FAST_FADE)


## Baisse la musique pendant `seconds`, le temps d'une alerte.
func duck(seconds: float) -> void:
	_duck_left = maxf(_duck_left, seconds)


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if _is_in_game:
		_choose(delta)
	_follow_layers(delta)
	_duck_left = maxf(_duck_left - delta, 0.0)
	_duck = move_toward(_duck, DUCK_SHARE if _duck_left > 0.0 else 1.0, delta * (1.0 - DUCK_SHARE) / (DUCK_IN if _duck_left > 0.0 else DUCK_OUT))
	_menu = move_toward(_menu, MENU_SHARE if is_menu_open and _is_in_game else 1.0, delta)
	for i: int in _players.size():
		_shares[i] = move_toward(_shares[i], 1.0 if i == _current and piece != SILENCE else 0.0, delta / _fade)
		var heard: float = sin(_shares[i] * PI / 2.0) * _duck * _menu
		_players[i].volume_db = maxf(linear_to_db(heard), SILENT_DB) + _gains[i]
		if _shares[i] <= 0.0 and _players[i].playing:
			_players[i].stop()


func _choose(delta: float) -> void:
	if is_attacked:
		if piece != THREAT:
			_play(THREAT, FAST_FADE)
		return
	if piece == THREAT:
		_play(FACTORY)
		return
	# Une alerte ramène la musique de l'usine, qui sait porter la tension.
	if piece == VILLAGE and not is_village_welcome:
		_play(FACTORY)
		return
	_left -= delta
	if _left > 0.0:
		return
	match piece:
		FACTORY:
			_play(VILLAGE if is_village_welcome else SILENCE)
		VILLAGE, ENDING:
			_play(SILENCE)
		_:
			_play(FACTORY)


func _follow_layers(delta: float) -> void:
	for i: int in LAYERS.size():
		var layer: StringName = LAYERS[i]
		levels[layer] = move_toward(levels[layer], clampf(wanted[layer], 0.0, 1.0), delta / LAYER_FADE)
		if _factory_mix != null:
			_factory_mix.set_sync_stream_volume(i, maxf(linear_to_db(levels[layer]), SILENT_DB))


func _play(id: StringName, fade: float = FADE) -> void:
	if piece == id and id != ENDING and _left > 0.0:
		return
	piece = id
	_fade = fade
	_left = _get_seconds(id)
	if id == SILENCE:
		return
	_current = 1 - _current
	_shares[_current] = 0.0
	_gains[_current] = _bank.get_music_value("db_%s" % id, 0.0)
	_players[_current].stream = _get_stream(id)
	_players[_current].volume_db = SILENT_DB
	_players[_current].play()


func _get_seconds(id: StringName) -> float:
	match id:
		SILENCE:
			return _bank.get_music_value("rest_seconds", 25.0)
		VILLAGE:
			return _bank.get_music(VILLAGE).get_length() - FADE
		FACTORY:
			return _bank.get_music("usine_base").get_length() * _bank.get_music_value("factory_turns", 2.0) - FADE
		ENDING:
			return _bank.get_music(ENDING, false).get_length()
	return INF


func _get_stream(id: StringName) -> AudioStream:
	if id != FACTORY:
		return _bank.get_music(id, id != ENDING)
	if _factory_mix == null:
		_factory_mix = AudioStreamSynchronized.new()
		_factory_mix.stream_count = LAYERS.size()
		for i: int in LAYERS.size():
			_factory_mix.set_sync_stream(i, _bank.get_music(StringName("usine_" + LAYERS[i])))
	return _factory_mix
