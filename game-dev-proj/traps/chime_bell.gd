# chime_bell.gd — a bell hung on a chain (Level 12, The Chimes).
# Anything that touches it, Ren or an echo, rings it, and it rings for
# `ring_time` seconds (glowing, swinging). A ringing bell can't be struck
# again: it rings out first. So an echo bouncing under one doesn't keep it
# ringing for good; there's a silence before each new strike, and getting a
# chord means timing them. Bells mostly hang where you can't
# stand: over spikes, high above blooms, so you ring one in passing. A
# chime_gate.gd opens when all of its bells ring at the same time, which
# usually means echoes ringing some of them for you.
# The node's origin is where the chain hangs from (a ceiling or a beam); the
# bell hangs `chain` px below it.
extends Node2D

signal rang

const SFX = "res://audio/sfx/chime.wav"

@export var chain: float = 24.0
## How close counts as touching it (px from the bell's middle).
@export var reach: float = 11.0
@export var ring_time: float = 2.6
## Pitch of its note (1 = the bell's own note). A gate's bells together
## make a chord: 1.0, 1.26, 1.5.
@export var note: float = 1.0
@export var tint: Color = Color(1.0, 0.82, 0.42)

var ringing := 0.0        # seconds of ringing left
var _sensor: Area2D
var _swing := 0.0
var _swing_v := 0.0
var _flash := 0.0


func _ready() -> void:
	z_index = -4
	_sensor = Area2D.new()
	_sensor.collision_layer = 0
	_sensor.collision_mask = 2 | 4   # Ren, echo bodies
	_sensor.monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = reach   # a bit bigger than it looks: brushing past counts
	shape.shape = circle
	shape.position = Vector2(0, chain + 7)
	_sensor.add_child(shape)
	add_child(_sensor)
	_sensor.body_entered.connect(_on_body_entered)


func is_ringing() -> bool:
	return ringing > 0.0


## Rings it now, as a touch does (nothing while it's still ringing).
func ring(from_x := 0.0) -> void:
	if ringing > 0.0:
		_swing_v += 1.5   # a brush against a ringing bell just jostles it
		return
	ringing = ring_time
	_flash = 1.0
	_swing_v += signf(from_x - global_position.x) * -5.0 if from_x != 0.0 else 4.0
	SoundManager.play(SFX, -4.0, note)
	rang.emit()


## Stops it (Ren respawning, the level resetting).
func silence() -> void:
	ringing = 0.0


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player") and body.get("is_dead"):
		return
	ring(body.global_position.x)


func _physics_process(delta: float) -> void:
	if ringing > 0.0:
		ringing = maxf(0.0, ringing - delta)
	var player := get_tree().get_first_node_in_group("player")
	if player and player.get("is_dead"):
		ringing = 0.0


func _process(delta: float) -> void:
	# a damped swing, and a slower one while it rings
	_swing_v += (-_swing * 30.0 - _swing_v * 2.5) * delta
	_swing += _swing_v * delta
	if ringing > 0.0:
		_swing += sin(Time.get_ticks_msec() / 160.0) * 0.004
	_flash = maxf(0.0, _flash - delta * 3.0)
	queue_redraw()


func _draw() -> void:
	var lit := clampf(ringing / ring_time, 0.0, 1.0)
	var chain_col := Color(0.55, 0.55, 0.6)
	var dir := Vector2(sin(_swing), cos(_swing))
	var hang := dir * chain
	# chain links
	var links := int(chain / 4.0)
	for i in links:
		var p := dir * (i * 4.0 + 2.0)
		draw_rect(Rect2(p - Vector2(1, 1.5), Vector2(2, 3)), chain_col)
	draw_set_transform(hang, -_swing, Vector2.ONE)
	# glow while ringing
	if lit > 0.0:
		draw_circle(Vector2(0, 7), 14.0 + 6.0 * _flash, Color(tint, 0.10 + 0.25 * lit))
		draw_circle(Vector2(0, 7), 8.0, Color(tint, 0.18 * lit))
	var body := tint.darkened(0.55).lerp(tint, lit * 0.8)
	var rim := tint.darkened(0.25).lerp(tint.lightened(0.4), lit)
	# crown, dome and flared lip
	draw_rect(Rect2(-2, -1, 4, 3), chain_col)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-4, 2), Vector2(4, 2), Vector2(6, 6), Vector2(7, 11), Vector2(9, 13),
		Vector2(-9, 13), Vector2(-7, 11), Vector2(-6, 6)]), body)
	draw_line(Vector2(-9, 13), Vector2(9, 13), rim, 2.0)
	draw_line(Vector2(-3, 4), Vector2(-5, 10), Color(rim, 0.6), 1.0)
	# clapper
	draw_circle(Vector2(sin(_swing * 3.0) * 2.0, 14.5), 1.6, chain_col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
