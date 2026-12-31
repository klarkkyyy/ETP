# sound_manager.gd (autoload "SoundManager")
# One-shot sound effects. Each sound gets its own player, freed when it ends.
# Streams are loaded once and cached. play_varied() nudges the pitch a little
# each time, so steps, jumps and landings don't sound copy-pasted. play_ui()
# keeps playing while the game is paused (pause menu, level clear).
# rain() / rain_stop(): the rain, a loop that outlives scene changes, so it
# runs on from the opening story into the game (scripts/rain.gd).
extends Node

const PITCH_SPREAD = 0.06  # play_varied: +-6 % pitch
const NEAR_GAP_MS = 90       # play_near: at most one of a kind this often
const SFX_UI_MOVE = "res://audio/sfx/button.wav"
const SFX_RAIN = "res://audio/sfx/rain.mp3"
const RAIN_CROSSFADE = 2.0  # seconds; the recording fades at both ends, so two copies overlap

var _streams: Dictionary = {}   # path -> AudioStream
var _last_pick: Dictionary = {} # first path of a set -> the one played last (play_any)
var _last_time: Dictionary = {} # first path of a set -> when, in ms (play_near)
var _rain: Array[AudioStreamPlayer] = []
var _rain_level := 0.0          # loudness now, linear
var _rain_target := 0.0
var _rain_rate := 1.0           # change in loudness per second


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # the rain; one-shots stay pausable (_play)


func play(sound_path: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	_play(sound_path, volume_db, pitch, false)


## Like play(), with the pitch shifted at random by up to PITCH_SPREAD.
func play_varied(sound_path: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	_play(sound_path, volume_db, pitch * randf_range(1.0 - PITCH_SPREAD, 1.0 + PITCH_SPREAD), false)


## One of several takes of the same sound, never the same one twice in a row,
## with the pitch varied too. Returns its player, for a sound that may have to
## be cut short (stop_sound).
func play_any(takes: Array, volume_db: float = 0.0, pitch: float = 1.0) -> AudioStreamPlayer:
	var pick: String = takes.pick_random()
	if takes.size() > 1:
		while pick == _last_pick.get(takes[0], ""):
			pick = takes.pick_random()
	_last_pick[takes[0]] = pick
	return _play(pick, volume_db, pitch * randf_range(1.0 - PITCH_SPREAD, 1.0 + PITCH_SPREAD), false)


## play_any() for things that go off all over a level: only heard within
## `reach` px of Ren, fainter with distance, and a row of them going off
## together makes one sound, not a pile of them.
func play_near(at: Vector2, takes: Array, volume_db: float = 0.0, reach: float = 240.0) -> void:
	var ren := get_tree().get_first_node_in_group("player") as Node2D
	if ren == null:
		return
	var far := ren.global_position.distance_to(at) / reach
	var now := Time.get_ticks_msec()
	if far >= 1.0 or now - _last_time.get(takes[0], -1000) < NEAR_GAP_MS:
		return
	_last_time[takes[0]] = now
	play_any(takes, volume_db + linear_to_db(1.0 - far))


## Cuts a sound from play_any() short. Fine to call when it's already over.
func stop_sound(player) -> void:
	if is_instance_valid(player):
		player.stop()
		player.queue_free()


## For menus: plays even while the game is paused.
func play_ui(sound_path: String = SFX_UI_MOVE, volume_db: float = -10.0, pitch: float = 1.0) -> void:
	_play(sound_path, volume_db, pitch, true)


func _play(sound_path: String, volume_db: float, pitch: float, always: bool) -> AudioStreamPlayer:
	var stream := _stream(sound_path)
	if stream == null:
		return null
	var player := AudioStreamPlayer.new()
	player.process_mode = Node.PROCESS_MODE_ALWAYS if always else Node.PROCESS_MODE_PAUSABLE
	add_child(player)
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.play()
	player.finished.connect(player.queue_free)
	return player


## Rain at `volume_db`, faded there over `fade` seconds (from silence, or from
## however loud it is already). Safe to call every frame.
func rain(volume_db: float, fade: float = 1.5) -> void:
	_rain_to(db_to_linear(volume_db), fade)


func rain_stop(fade: float = 1.5) -> void:
	_rain_to(0.0, fade)


func _rain_to(level: float, fade: float) -> void:
	if is_equal_approx(level, _rain_target):
		return
	_rain_target = level
	_rain_rate = absf(level - _rain_level) / maxf(fade, 0.01)


func _process(delta: float) -> void:
	if _rain_level <= 0.0 and _rain_target <= 0.0:
		for p in _rain:
			p.stop()
		return
	_rain_level = move_toward(_rain_level, _rain_target, _rain_rate * delta)
	if _rain.is_empty():
		for i in 2:
			var p := AudioStreamPlayer.new()
			p.stream = _stream(SFX_RAIN)
			add_child(p)
			_rain.append(p)
	if not _rain[0].playing and not _rain[1].playing:
		_rain[0].play()
	for i in 2:
		var p := _rain[i]
		if not p.playing:
			continue
		var at := p.get_playback_position()
		var left := p.stream.get_length() - at
		if left < RAIN_CROSSFADE and not _rain[1 - i].playing:
			_rain[1 - i].play()
		var gain := sin(clampf(minf(at, left) / RAIN_CROSSFADE, 0.0, 1.0) * PI * 0.5)
		p.volume_db = linear_to_db(maxf(_rain_level * gain, 0.00001))


func _stream(path: String) -> AudioStream:
	if _streams.has(path):
		return _streams[path]
	var stream: AudioStream = null
	if ResourceLoader.exists(path):
		stream = load(path)
	else:
		push_warning("SoundManager: file not found: " + path)
	_streams[path] = stream
	return stream
