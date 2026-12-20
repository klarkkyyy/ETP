# sound_manager.gd (autoload "SoundManager")
# One-shot sound effects. Each sound gets its own player, freed when it ends.
# Streams are loaded once and cached. play_varied() nudges the pitch a little
# each time, so steps, jumps and landings don't sound copy-pasted. play_ui()
# keeps playing while the game is paused (pause menu, level clear).
extends Node

const PITCH_SPREAD = 0.06  # play_varied: +-6 % pitch
const SFX_UI_MOVE = "res://audio/sfx/button.wav"

var _streams: Dictionary = {}   # path -> AudioStream


func play(sound_path: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	_play(sound_path, volume_db, pitch, false)


## Like play(), with the pitch shifted at random by up to PITCH_SPREAD.
func play_varied(sound_path: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	_play(sound_path, volume_db, pitch * randf_range(1.0 - PITCH_SPREAD, 1.0 + PITCH_SPREAD), false)


## For menus: plays even while the game is paused.
func play_ui(sound_path: String = SFX_UI_MOVE, volume_db: float = -10.0, pitch: float = 1.0) -> void:
	_play(sound_path, volume_db, pitch, true)


func _play(sound_path: String, volume_db: float, pitch: float, always: bool) -> void:
	var stream := _stream(sound_path)
	if stream == null:
		return
	var player := AudioStreamPlayer.new()
	if always:
		player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(player)
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.play()
	player.finished.connect(player.queue_free)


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
