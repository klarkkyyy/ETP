# trap_clock.gd
# The clock every timed trap runs on (traps/timed_trap.gd, traps/blade_trap.gd).
# Normally just the time since the game started. The final race
# (story/first_light_race.gd) sets `shift` every physics frame so the traps run
# on the race's own time instead: each try at a leg is the same race, and the
# Warden's replay goes through them as if he knew them by heart.
#   const TrapClock := preload("res://scripts/trap_clock.gd")
extends RefCounted

static var shift := 0.0


static func now() -> float:
	return Time.get_ticks_msec() / 1000.0 + shift


## Makes now() read `t` at this moment.
static func set_now(t: float) -> void:
	shift = t - Time.get_ticks_msec() / 1000.0
