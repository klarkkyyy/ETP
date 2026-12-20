# music_manager.gd (autoload "MusicManager")
# One music track at a time, faded out and in on a change. The music keeps
# playing while the game is paused (pause menu, level clear), a little quieter.
extends Node

const PAUSE_DUCK_DB = -7.0   # quieter by this much while the game is paused
const DUCK_SPEED = 30.0      # dB per second, easing in and out of the duck

@onready var player: AudioStreamPlayer = AudioStreamPlayer.new()

var _current_track: String = ""
var _fade_speed: float = 0.45  # seconds for a fade out or in
var _fade: Tween
var _duck := 0.0               # dB, 0 or easing towards PAUSE_DUCK_DB
var _level_db := -80.0         # the volume without the duck

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	player.bus = Settings.MUSIC
	add_child(player)
	_set_level(-80.0)

func _process(delta: float) -> void:
	var want := PAUSE_DUCK_DB if get_tree().paused else 0.0
	if not is_equal_approx(_duck, want):
		_duck = move_toward(_duck, want, DUCK_SPEED * delta)
		player.volume_db = _level_db + _duck

func play(track_path: String, fade: bool = true, target_db: float = -6.0) -> void:
	if _current_track == track_path and player.playing:
		return
	_current_track = track_path
	if fade and player.playing:
		await _fade_out()
		if _current_track != track_path:
			return  # another track was asked for during the fade
	player.stream = load(track_path)
	player.play()
	if fade:
		_fade_in(target_db)
	else:
		_kill_fade()
		_set_level(target_db)

func stop(fade: bool = true) -> void:
	var track := _current_track
	if fade:
		await _fade_out()
		if _current_track != track:
			return  # a new track started during the fade
	player.stop()
	_current_track = ""

func _fade_out() -> void:
	_kill_fade()
	_fade = create_tween()
	_fade.tween_method(_set_level, _level_db, -80.0, _fade_speed)
	await _fade.finished

func _fade_in(target_db: float = -25.0) -> void:
	_kill_fade()
	_set_level(-80.0)
	_fade = create_tween()
	_fade.tween_method(_set_level, -80.0, target_db, _fade_speed) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _kill_fade() -> void:
	if _fade and _fade.is_valid():
		_fade.kill()

func _set_level(db: float) -> void:
	_level_db = db
	player.volume_db = db + _duck

func reset() -> void:
	_kill_fade()
	_current_track = ""
	player.stop()
