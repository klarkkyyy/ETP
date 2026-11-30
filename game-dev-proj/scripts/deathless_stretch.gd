#deathless_stretch.gd
# Unlocks `achievement` when Ren crosses a stretch of a level left to right,
# from `start_x` to `end_x` (px, in the level), without falling on the way.
# A fall puts it back to waiting for him to pass `start_x` again. Level 12's
# Peals (three bell doors in a row) use it.
extends Node

@export var start_x: float = 0.0
@export var end_x: float = 100.0
@export var achievement: String = ""

var _armed := false
var _player: Node2D

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return
	if _player.get("is_dead"):
		_armed = false
		return
	var level := get_parent().get_parent() as Node2D   # section -> level
	var x := level.to_local(_player.global_position).x if level else _player.global_position.x
	if not _armed and x > start_x and x < start_x + 32.0:
		_armed = true
	elif _armed and x > end_x:
		_armed = false
		if achievement != "":
			Achievements.unlock(achievement)
		set_physics_process(false)
