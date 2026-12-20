# race_collapse.gd
# The last spire coming down under the final leg of the race (Level 16):
# rising_collapse.gd's rubble, started, put back and stopped by the race
# (story/first_light_race.gd) instead of by itself, so every try at the leg
# has it come up the same way.
extends "res://traps/rising_collapse.gd"

func begin(after := 0.0) -> void:
	if not _started:
		SoundManager.play(SFX_START)
	_started = true
	visible = true
	surface = 0.0
	_away = false
	_wait = after
	rising = after <= 0.0
	_place()


func stop() -> void:
	_started = false
	rising = false
	_place()


## The race says when it starts over (begin), not Ren coming back.
func _on_respawned() -> void:
	pass
