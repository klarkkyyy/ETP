# bloom.gd — a glowcap (a springy cave mushroom) that throws whatever lands
# on it straight up (Level 12, The Chimes). Near the surface the same thing
# grows as a flower (`style`). Ren and echoes both: an echo replaying a walk
# across one goes up with it, which is how echoes reach the high bells.
# The throw is `bounce` px/s, far stronger than a jump (300); like a jump off
# the ground, the double jump is still there after it. Pressing jump on it
# changes nothing, so a bounce is always the same height.
# Place the node on the floor: its origin is the floor's top edge, centred on
# the cap.
extends Node2D

const SFX_BOUNCE = ["res://audio/sfx/bloom_bounce_1.wav", "res://audio/sfx/bloom_bounce_2.wav", "res://audio/sfx/bloom_bounce_3.wav"]

## Upward speed it throws with (px/s). 450 = ~103 px (6.5 tiles) up, ~135 px
## with the double jump at the top.
@export var bounce: float = 450.0
enum Style { GLOWCAP, FLOWER }
@export var style: Style = Style.GLOWCAP
## Cap / petal colour; the stem and the glow follow it.
@export var tint: Color = Color(0.45, 0.95, 0.85)

var _sensor: Area2D
var _squash := 0.0       # 1 just after a throw, easing back to 0
var _cooldown := {}      # body -> frames before it can be thrown again
var _sway := randf() * TAU


func _ready() -> void:
	process_physics_priority = -50   # before Ren and echoes move this frame
	z_index = -5
	_sensor = Area2D.new()
	_sensor.collision_layer = 0
	_sensor.collision_mask = 2 | 4   # Ren, echo bodies
	_sensor.monitorable = false
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(18, 6)
	shape.shape = rect
	shape.position = Vector2(0, -3)
	_sensor.add_child(shape)
	add_child(_sensor)


func _physics_process(_delta: float) -> void:
	for body in _cooldown.keys():
		_cooldown[body] -= 1
		if _cooldown[body] <= 0:
			_cooldown.erase(body)
	for body in _sensor.get_overlapping_bodies():
		if _cooldown.has(body) or not body is CharacterBody2D:
			continue
		var b := body as CharacterBody2D
		if not b.is_on_floor() or b.velocity.y < 0.0:
			continue
		var target: Node = b if b.has_method("launch") else b.get_parent()
		if target == null or not target.has_method("launch"):
			continue
		if b.is_in_group("player") and b.get("is_dead"):
			continue
		target.launch(-bounce)
		_cooldown[b] = 8
		_squash = 1.0
		if b.is_in_group("player"):
			# the mushroom is the same sound, rounder and lower
			SoundManager.play_any(SFX_BOUNCE, -8.0, 1.0 if style == Style.FLOWER else 0.75)


func _process(delta: float) -> void:
	_sway += delta * 1.3
	# the sway leans the whole node (a skew is nearly free); only the squash
	# after a throw redraws it. Redrawing every bloom every frame made Level 13
	# about 3.5x slower (2026-12-01).
	skew = sin(_sway) * (0.06 if style == Style.FLOWER else 0.08)
	if _squash > 0.0:
		_squash = maxf(0.0, _squash - delta * 4.0)
		queue_redraw()


func _draw() -> void:
	if style == Style.FLOWER:
		_draw_flower()
	else:
		_draw_glowcap()


## A short pale stem under a domed, spotted cap that squashes flat and wide as
## it throws, then springs back.
func _draw_glowcap() -> void:
	var t := _squash
	var w := 9.0 * (1.0 + 0.35 * t)
	var h := 6.0 * (1.0 - 0.45 * t)
	var stem_h := 5.0 * (1.0 - 0.3 * t)
	var lean := 0.0
	var top := Vector2(lean, -stem_h)
	# glow, so it reads in the dark
	draw_circle(top + Vector2(0, -h * 0.5), 11.0 + 4.0 * t, Color(tint, 0.10 + 0.22 * t))
	draw_rect(Rect2(-1.5, -stem_h, 3, stem_h), Color(0.78, 0.82, 0.8))
	var cap := PackedVector2Array()
	for i in 11:
		var a := lerpf(PI, TAU, i / 10.0)
		cap.append(top + Vector2(cos(a) * w, sin(a) * h * 1.6))
	cap.append(top + Vector2(w, 0.5))
	cap.append(top + Vector2(-w, 0.5))
	draw_colored_polygon(cap, tint.darkened(0.25))
	draw_line(top + Vector2(-w, 0.5), top + Vector2(w, 0.5), tint.lightened(0.3), 1.0)
	for sx in [-0.5, 0.15, 0.55]:
		draw_circle(top + Vector2(sx * w, -h * (0.9 if sx == 0.15 else 0.5)), 1.1, tint.lightened(0.6))


func _draw_flower() -> void:
	# stem and two leaves
	var stem := tint.darkened(0.55)
	stem = Color(stem.r * 0.6, stem.g * 0.9 + 0.15, stem.b * 0.6)
	var lean := 0.0
	# squashed flat as it throws, then springing back taller
	var t := _squash
	var h := 9.0 * (1.0 - 0.45 * t * t) + 3.0 * t * (1.0 - t) * 4.0
	var top := Vector2(lean, -h)
	draw_line(Vector2(0, 0), top, stem, 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -2), Vector2(-6, -5), Vector2(-1, -4)]), stem)
	draw_colored_polygon(PackedVector2Array([Vector2(0, -3), Vector2(6, -6), Vector2(1, -5)]), stem)
	# soft glow so it reads in the dark
	draw_circle(top + Vector2(0, -2), 9.0 + 3.0 * t, Color(tint, 0.10 + 0.25 * t))
	# a cup of petals, opening wide as it throws
	var spread := 7.0 + 3.0 * t
	var petal := tint
	var inner := tint.lightened(0.45)
	for i in 5:
		var a := lerpf(-PI * 0.95, -PI * 0.05, i / 4.0)
		var tip := top + Vector2(cos(a) * spread, sin(a) * spread * 0.8 - 1.0)
		var side := Vector2(cos(a + PI / 2), sin(a + PI / 2)) * 2.2
		draw_colored_polygon(PackedVector2Array([top + side, tip, top - side]), petal)
	draw_circle(top + Vector2(0, -1), 2.2, inner)
