#deathless_stretch.gd
# Unlocks `achievement` when Ren crosses a stretch of a level left to right,
# from `start_x` to `end_x` (px, in the level), without falling on the way.
# A fall puts it back to waiting for him to pass `start_x` again. Level 12's
# Peals (three bell doors in a row) use it. With `no_echoes` an echo in the
# level (or one being recorded) on the way spoils it too: Level 13's shelters,
# crossed with no echo keeping the shards off. With `upward` it's a climb:
# start_x and end_x are heights (-y, px), so start_x < end_x going up
# (Level 15's Arrow Stair and collapse). With `leftward` it runs right to
# left: start_x and end_x are -x (Level 15's Hall of Lies).
extends Node

@export var start_x: float = 0.0
@export var end_x: float = 100.0
@export var achievement: String = ""
@export var no_echoes: bool = false
@export var upward: bool = false
@export var leftward: bool = false

var _armed := false
var _player: Node2D

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return
	if _player.get("is_dead") or (no_echoes and _armed and _echo_out()):
		_armed = false
		return
	var level := get_parent().get_parent() as Node2D   # section -> level
	var at := level.to_local(_player.global_position) if level else _player.global_position
	var x := -at.y if upward else (-at.x if leftward else at.x)
	if not _armed and x > start_x and x < start_x + 32.0 and not (no_echoes and _echo_out()):
		_armed = true
	elif _armed and x > end_x:
		_armed = false
		if achievement != "":
			Achievements.unlock(achievement)
		set_physics_process(false)

func _echo_out() -> bool:
	if Echoes.is_recording:
		return true
	for e in Echoes._echo_nodes:
		if is_instance_valid(e):
			return true
	return false
