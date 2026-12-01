# cave_in.gd — the cave coming down behind you, sideways (Level 12's last
# stretch, where the surface breaks in). Once Ren passes `trigger_x` it waits
# `grace` seconds, then a wall of falling rock sweeps right from `start_x` at
# `speed` px/s, to `end_x`, where it stops. Ren left of its front dies. A
# fall puts it back to waiting, so it starts again when he passes the line.
# Coordinates are px in this node's parent (the level); the rock fills from
# `top` to `bottom`. Draws itself: a ragged front of dark rock with grit and
# falling stones, and a rumble.
extends Node2D

const SFX_RUMBLE = "res://audio/sfx/stone_door.mp3"
const ROCK = Color(0.16, 0.1, 0.12)
const ROCK_EDGE = Color(0.36, 0.24, 0.24)

@export var trigger_x: float = 0.0
@export var start_x: float = 0.0
@export var end_x: float = 100.0
@export var top: float = 0.0
@export var bottom: float = 100.0
@export var speed: float = 60.0
@export var grace: float = 1.2

enum State { WAITING, ARMED, MOVING, DONE }
var state := State.WAITING
var front := 0.0
var _t := 0.0
var _player: Node2D
var _was_dead := false
var _rumble_t := 0.0
var _stones: CPUParticles2D


func _ready() -> void:
	z_index = 5   # in front of the level: it's the cave filling up
	front = start_x
	_stones = CPUParticles2D.new()
	_stones.amount = 40
	_stones.lifetime = 0.9
	_stones.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_stones.emission_rect_extents = Vector2(10, (bottom - top) * 0.5)
	_stones.direction = Vector2(0.3, 1)
	_stones.spread = 25.0
	_stones.gravity = Vector2(0, 500)
	_stones.initial_velocity_min = 20.0
	_stones.initial_velocity_max = 80.0
	_stones.scale_amount_min = 2.0
	_stones.scale_amount_max = 4.0
	_stones.color = ROCK_EDGE
	_stones.emitting = false
	add_child(_stones)
	visible = false


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return
	var dead: bool = _player.get("is_dead")
	if dead and not _was_dead:
		_reset()
	_was_dead = dead
	if dead:
		return
	var at := (get_parent() as Node2D).to_local(_player.global_position)
	var px := at.x
	match state:
		State.WAITING:
			# only from inside its own stretch: Ren off in a level further right
			# in the world (past end_x) mustn't set it going
			if px > trigger_x and px < end_x + 64.0 and at.y > top and at.y < bottom:
				state = State.ARMED
				_t = grace
				visible = true
				SoundManager.play(SFX_RUMBLE, -2.0, 0.5)
		State.ARMED:
			_t -= delta
			if _t <= 0.0:
				state = State.MOVING
				_stones.emitting = true
		State.MOVING:
			front = minf(end_x, front + speed * delta)
			_rumble_t -= delta
			if _rumble_t <= 0.0:
				_rumble_t = 0.9
				SoundManager.play(SFX_RUMBLE, -8.0, randf_range(0.45, 0.6))
			if front >= end_x:
				state = State.DONE
				_stones.emitting = false
			if px < front - 4.0 and px > start_x - 400.0 and at.y > top and at.y < bottom and _player.has_method("die"):
				_player.die()
	_stones.position = Vector2(front, (top + bottom) * 0.5)
	queue_redraw()


func _reset() -> void:
	state = State.WAITING
	front = start_x
	_stones.emitting = false
	visible = false


func _draw() -> void:
	if state == State.WAITING:
		return
	# the filled-in cave behind the front, and a ragged edge of tumbling rock
	var x0 := start_x - 400.0
	var pts := PackedVector2Array([Vector2(x0, top), Vector2(front, top)])
	var rng := RandomNumberGenerator.new()
	rng.seed = int(front / 6.0)
	var y := top
	while y < bottom:
		pts.append(Vector2(front + rng.randf_range(-10, 8), y))
		y += rng.randf_range(10, 22)
	pts.append(Vector2(front, bottom))
	pts.append(Vector2(x0, bottom))
	draw_colored_polygon(pts, ROCK)
	draw_polyline(pts.slice(1, pts.size() - 2), ROCK_EDGE, 2.0)
	# loose stones hanging off the front
	for i in 8:
		var sy := rng.randf_range(top, bottom)
		draw_circle(Vector2(front + rng.randf_range(-4, 10), sy), rng.randf_range(2, 5), ROCK_EDGE)
