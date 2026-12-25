# music_manager.gd (autoload "MusicManager")
# One music track at a time, faded out and in on a change. The music keeps
# playing while the game is paused (pause menu, level clear), a little quieter.
# A level can have a track of its own (level_standalone.gd, `level_music`): it
# plays instead of the world's track, which comes back when Ren leaves.
extends Node

const PAUSE_DUCK_DB = -7.0   # quieter by this much while the game is paused
const DUCK_SPEED = 30.0      # dB per second, easing in and out of the duck

@onready var player: AudioStreamPlayer = AudioStreamPlayer.new()

var _current_track: String = ""
var _world_track := ""         # what the music triggers last asked for
var _level_track := ""         # the level's own track, "" when it has none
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
	_world_track = track_path
	if _level_track == "":  # otherwise it waits until Ren leaves the level
		_switch(track_path, fade, target_db)

## Ren is in a level with its own track.
func enter_level(track_path: String) -> void:
	_level_track = track_path
	_switch(track_path)

## Ren left the level with this track. Does nothing if another level's track
## has taken over already, so the order the levels hear of a teleport in
## doesn't matter.
func leave_level(track_path: String) -> void:
	if _level_track != track_path:
		return
	_level_track = ""
	if _world_track != "":
		_switch(_world_track)
	else:
		stop()

## The game world is being left or reloaded: a level's track ends with it (the
## fresh world's triggers ask for theirs again).
func forget_level() -> void:
	if _level_track != "":
		stop()

func _switch(track_path: String, fade: bool = true, target_db: float = -6.0) -> void:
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
	_world_track = ""
	_level_track = ""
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
	_world_track = ""
	_level_track = ""
	_kill_fade()
	_current_track = ""
	player.stop()
