#floor_spikes.gd
# One tile of spikes that rise out of the floor and sink back on a cycle.
# Frames 6-7 poke up as a warning, 8-11 are deadly, then they sink.
# Place it with its origin on the floor surface, centred on the tile.
extends "res://traps/timed_trap.gd"

const SFX_OUT = ["res://audio/sfx/spikes_out_1.wav", "res://audio/sfx/spikes_out_2.wav", "res://audio/sfx/spikes_out_3.wav"]
const SFX_IN = ["res://audio/sfx/spikes_in_1.wav", "res://audio/sfx/spikes_in_2.wav", "res://audio/sfx/spikes_in_3.wav"]

func _ready() -> void:
	cycle_frames = 15
	deadly_frames = PackedInt32Array([8, 9, 10, 11])
	super._ready()

func _on_frame(f: int) -> void:
	if f == 8:
		SoundManager.play_near(global_position, SFX_OUT, -14)
	elif f == 12:
		SoundManager.play_near(global_position, SFX_IN, -18)
