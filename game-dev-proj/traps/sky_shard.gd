# sky_shard.gd — pieces of the false sky coming down (Level 13, False Dawn).
# A crack in the sky over one column: it glows and a shadow grows on the
# ground below for `warn` seconds, then a shard drops at `speed` px/s and
# breaks on the floor. One every `period` seconds, offset by `phase` (0..1 of
# a period), on a clock of its own, so a column keeps its beat whatever Ren
# does. With `cycle` set it rains in showers: shards only during the first
# `rain` seconds of every `cycle`, a lull after (the crack goes dark), which
# a period shorter than the fall turns into a downpour nobody gets through.
# A shard kills Ren; an echo stops it: it breaks on the echo's head, so an
# echo left standing in the column keeps everything under it dry. Shards
# don't care about gratings (traps/grate.gd): they fall through them.
# Place the node at the top of the column (the crack), centred on it;
# `fall_distance` is from there down to the floor the shards break on.
extends Node2D

const SFX_CRACK = "res://audio/sfx/woosh_r.mp3"
const SFX_BREAK = "res://audio/sfx/stone_door_close.mp3"
const SKY = Color(0.78, 0.72, 0.86)
const SKY_EDGE = Color(0.97, 0.93, 1.0)
const SKY_DARK = Color(0.42, 0.36, 0.52)
const CRACK = Color(1.0, 0.95, 0.82)

@export var period: float = 2.0
@export_range(0.0, 1.0) var phase: float = 0.0
## Seconds of warning (glowing crack, shadow) before each shard drops.
@export var warn: float = 0.6
@export var speed: float = 480.0
@export var width: float = 14.0
@export var length: float = 22.0
## From the crack down to the floor, px.
@export var fall_distance: float = 160.0
## Showers: shards only in the first `rain` s of every `cycle` s (0 = always).
@export var cycle: float = 0.0
@export var rain: float = 0.0
## Shifts the showers along the clock (s), so two cracks side by side don't
## lull at the same time.
@export var cycle_offset: float = 0.0

var clock := 0.0            # seconds since the level started
var landed := 0             # shards that have hit the floor (or an echo) so far
var _drops: Array = []      # px fallen, one per shard in the air
var _seen: Array = []       # spawn times already dropped
var _player: Node2D
var _bits: CPUParticles2D
var _rng := RandomNumberGenerator.new()
var _was_busy := true
var _was_raining := false


func _ready() -> void:
	add_to_group("sky_shard")
	z_index = 4
	_rng.seed = hash(name)
	_bits = CPUParticles2D.new()
	_bits.emitting = false
	_bits.one_shot = true
	_bits.amount = 12
	_bits.lifetime = 0.6
	_bits.explosiveness = 0.95
	_bits.direction = Vector2(0, -1)
	_bits.spread = 75.0
	_bits.gravity = Vector2(0, 420)
	_bits.initial_velocity_min = 40.0
	_bits.initial_velocity_max = 110.0
	_bits.scale_amount_min = 1.0
	_bits.scale_amount_max = 2.5
	_bits.color = SKY_EDGE
	add_child(_bits)


## Is it raining in this column at clock time `t` (showers)?
func raining_at(t: float) -> bool:
	return cycle <= 0.0 or fmod(t + cycle_offset, cycle) < rain


func in_lull() -> bool:
	return not raining_at(clock)


## Seconds until the next shard drops (starts falling), from now.
func next_drop_in() -> float:
	var t := clock
	for i in 400:
		var k := ceilf((t - phase * period) / period - 0.0001)
		var at := k * period + phase * period
		if at < clock - 0.0001:
			at += period
		if raining_at(at):
			return at - clock
		t = at + 0.001
	return 999.0


## Seconds a shard takes to fall all the way.
func fall_time() -> float:
	return fall_distance / speed


func _physics_process(delta: float) -> void:
	clock += delta
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	# a new shard whenever the clock passes a drop time (warning ends)
	var k := floorf((clock - phase * period) / period)
	var at := k * period + phase * period
	if at >= 0.0 and at > clock - delta - 0.0001 and at <= clock and raining_at(at) and not _seen.has(at):
		_seen.append(at)
		if _seen.size() > 8:
			_seen.pop_front()
		_drops.append(0.0)
		if _near():
			SoundManager.play(SFX_CRACK, -16.0, _rng.randf_range(1.3, 1.6))
	var keep: Array = []
	for d in _drops:
		var nd: float = d + speed * delta
		var stop := _blocked_at(d, nd)
		if stop >= 0.0:
			_break(stop)
			continue
		if nd >= fall_distance:
			_break(fall_distance)
			continue
		keep.append(nd)
		_hit_ren(nd)
	_drops = keep
	# redraw only while something on it changes (a shard in the air, the
	# crack warming up, a shower starting or ending): a redraw every frame
	# for every crack was a big part of Level 13's lag on phones
	var raining := raining_at(clock)
	var next := next_drop_in()
	var busy := not _drops.is_empty() or (next <= warn and raining_at(clock + next))
	if busy or _was_busy or raining != _was_raining:
		queue_redraw()
	_was_busy = busy
	_was_raining = raining


func _near() -> bool:
	return _player != null and absf(_player.global_position.x - global_position.x) < 260.0 \
		and absf(_player.global_position.y - global_position.y) < 400.0


## Where (px fallen) the shard's tip meets an echo's head on its way from
## `from` to `to`, or -1.
func _blocked_at(from: float, to: float) -> float:
	var best := -1.0
	for e in get_tree().get_nodes_in_group("echo"):
		if not e.get("_is_active") or e.get("_dying") or e.get("_crushed") or int(e.get("_gone")) > 0:
			continue
		var body := e.get_node_or_null("EchoPlatform") as Node2D
		if body == null:
			continue
		var p := to_local(body.global_position)
		if absf(p.x) > width * 0.5 + 5.0:
			continue
		var head := p.y - 8.0 - length   # px fallen when the tip touches the head
		if head >= from - 2.0 and head <= to and (best < 0.0 or head < best):
			best = maxf(head, 0.0)
	return best


func _break(at: float) -> void:
	landed += 1
	_bits.position = Vector2(0, at + length)
	_bits.restart()
	if _near():
		SoundManager.play(SFX_BREAK, -18.0, _rng.randf_range(1.7, 2.1))


## The shard kills Ren if it overlaps him (his capsule is 9 x 15).
func _hit_ren(drop: float) -> void:
	if _player == null or _player.get("is_dead"):
		return
	var d := to_local(_player.global_position)
	if absf(d.x) <= width * 0.5 + 3.5 and d.y + 7.0 >= drop and d.y - 7.0 <= drop + length - 3.0:
		_player.die()


func _draw() -> void:
	var t := clock
	var next := next_drop_in()
	var warming := raining_at(t + next) and next <= warn
	var showering := raining_at(t) or warming
	# the crack: dark when it's quiet, glowing as a shard is about to come
	var glow := 0.0
	if showering:
		glow = 0.35 + 0.65 * (1.0 - clampf(next / maxf(warn, 0.01), 0.0, 1.0)) if warming else 0.3
	var crack := PackedVector2Array([Vector2(-width * 0.8, -2), Vector2(-width * 0.3, 2), Vector2(-width * 0.05, -1),
		Vector2(width * 0.35, 3), Vector2(width * 0.8, -1)])
	draw_polyline(crack, Color(0.15, 0.12, 0.2, 0.9), 3.0)
	if glow > 0.0:
		draw_polyline(crack, Color(CRACK, glow), 1.5)
		draw_circle(Vector2(0, 1), 5.0 + 6.0 * glow, Color(CRACK, 0.12 * glow))
	# the shadow on the floor
	if warming:
		var s := 1.0 - clampf(next / maxf(warn, 0.01), 0.0, 1.0)
		var w := width * (0.4 + 0.7 * s)
		draw_rect(Rect2(-w * 0.5, fall_distance - 2.0, w, 2.0), Color(0, 0, 0, 0.25 + 0.35 * s))
	for d in _drops:
		_draw_shard(d)


## A pointed sliver of sky: pale, a bright edge down one side.
func _draw_shard(drop: float) -> void:
	var w := width * 0.5
	var pts := PackedVector2Array([Vector2(-w, drop), Vector2(w * 0.7, drop + 1), Vector2(w * 0.35, drop + length * 0.6),
		Vector2(0, drop + length), Vector2(-w * 0.45, drop + length * 0.55)])
	draw_colored_polygon(pts, SKY)
	draw_polyline(PackedVector2Array([pts[0], pts[4], pts[3]]), SKY_EDGE, 1.5)
	draw_polyline(PackedVector2Array([pts[1], pts[2], pts[3]]), SKY_DARK, 1.0)
