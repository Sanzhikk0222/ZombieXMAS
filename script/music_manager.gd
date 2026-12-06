extends Node

const MENU_STREAM: AudioStreamMP3 = preload("res://art/audio/menu_theme.mp3")
const ARENA_STREAM: AudioStreamMP3 = preload("res://art/audio/arena_theme.mp3")
const SILENT_DB := -72.0
const MENU_DB := -24.0
const ARENA_DB := -27.0

var _players: Array[AudioStreamPlayer] = []
var _active: AudioStreamPlayer
var _transition: Tween
var _active_path := ""


func _ready() -> void:
	for index in 2:
		var player := AudioStreamPlayer.new()
		player.name = "MusicPlayer%d" % index
		player.bus = "Master"
		player.volume_db = SILENT_DB
		add_child(player)
		_players.append(player)
	_active = _players[0]


func play_menu(duration: float = 1.3) -> void:
	play_track(MENU_STREAM, MENU_DB, duration)


func play_arena(duration: float = 1.5) -> void:
	play_track(ARENA_STREAM, ARENA_DB, duration)


func play_track(source: AudioStreamMP3, target_db: float, duration: float) -> void:
	var stream := source.duplicate() as AudioStreamMP3
	stream.loop = true
	var path := source.resource_path
	if _active != null and _active.playing and _active_path == path:
		_stop_transition()
		_transition = create_tween()
		_transition.tween_property(_active, "volume_db", target_db, maxf(0.05, duration))
		return

	_stop_transition()
	var previous := _active
	var next: AudioStreamPlayer = _players[1] if previous == _players[0] else _players[0]
	next.stop()
	next.stream = stream
	next.volume_db = SILENT_DB
	next.play()
	_active = next
	_active_path = path
	_transition = create_tween().set_parallel(true)
	_transition.tween_property(next, "volume_db", target_db, maxf(0.05, duration))
	if previous != null and previous.playing:
		_transition.tween_property(previous, "volume_db", SILENT_DB, maxf(0.05, duration))
		_transition.finished.connect(_stop_player.bind(previous), CONNECT_ONE_SHOT)


func fade_to_silence(duration: float = 0.8) -> void:
	_stop_transition()
	_transition = create_tween().set_parallel(true)
	for player in _players:
		if player.playing:
			_transition.tween_property(player, "volume_db", SILENT_DB, maxf(0.05, duration))
	_transition.finished.connect(_stop_all, CONNECT_ONE_SHOT)


func _stop_transition() -> void:
	if _transition != null and _transition.is_running():
		_transition.kill()
	_transition = null


func _stop_player(player: AudioStreamPlayer) -> void:
	if is_instance_valid(player) and player != _active:
		player.stop()
		player.volume_db = SILENT_DB


func _stop_all() -> void:
	for player in _players:
		player.stop()
		player.volume_db = SILENT_DB
	_active_path = ""
