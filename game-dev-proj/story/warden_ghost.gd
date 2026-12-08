#warden_ghost.gd
# Level 15, The Keep: the Warden's old tries. An amber replay of one of his
# runs (the stranger's look, fainter) plays through a room over and over
# while Ren is in it, and fails where he failed: it runs into the spikes, the
# spear, the blade, and breaks up there, then starts again. It shows Ren what
# the room does, never how to get through it. Nothing touches it and it
# touches nothing: it rings no bells, presses no pads, breaks no ledges.
# It isn't a race and doesn't count for anything.
# `moves` is the stranger's DEMO language (stranger.gd: "R30 J L12 W20"),
# played through Ren's own movement, so the tries are real ones. It dies the
# moment it touches a hazard; if its moves run out first, it just fades.
# `moves` may hold several tries split by "|": each try plays the next, so
# one after another they get further (Level 15's Hall of Lies, Last Walk).
# Place it where the try starts, on the floor (origin 8 px above the floor,
# as Ren's).
extends Node2D

const Stranger := preload("res://story/stranger.gd")
const EchoScene := preload("res://echo/echo.tscn")
const SpearScript := preload("res://traps/spear.gd")
const BladeScript := preload("res://traps/blade_trap.gd")
const SFX_DIE := "res://audio/sfx/woosh_r.mp3"

const COLOR := Color(0.95, 0.75, 0.4)
const BREAK_TIME := 0.45
const FADE_IN := 0.35

@export var moves: String = ""
## The room it plays in (level coordinates, px): it plays while Ren is in it.
@export var room: Rect2
## Seconds between one try and the next.
@export var pause: float = 1.1
## How opaque it is at most: a memory, not a person.
@export var opacity: float = 0.7
## Start each try on the traps' shared clock (timed_trap.gd, blade_trap.gd:
## seconds since start), at `sync_at` (0..1) of a `sync_period` cycle, so it
## meets the spear or the blade the same way every time (0 = don't wait).
@export var sync_period: float = 0.0
@export var sync_at: float = 0.0

var _phantom: Node2D
var _mat: ShaderMaterial
var _light: PointLight2D
var _state := "off"     # off -> playing -> dying -> waiting -> playing ...
var _wait := 0.0
var _start: Vector2
var _spikes: Array = []
var _blades: Array = []
var _level: Node2D
var _tries: Array = []   # each try's frames, when `moves` holds more than one
var _next_try := 0
var tries := 0          # for tests: how many times it has died
var last_death := Vector2.ZERO   # for tests: where (level coordinates)
var furthest := Vector2.ZERO     # for tests: where its last try got to before it ended


func _ready() -> void:
	_level = get_parent().get_parent() as Node2D
	for i in 2:
		if not is_inside_tree():
			return
		await get_tree().physics_frame
	if not is_inside_tree():
		return
	_mat = ShaderMaterial.new()
	_mat.shader = Shader.new()
	_mat.shader.code = Stranger.SHADER
	_mat.set_shader_parameter("tint", Color(COLOR.r, COLOR.g, COLOR.b, opacity))
	_start = global_position
	_phantom = EchoScene.instantiate()
	get_parent().add_child(_phantom)
	for m in moves.split("|", false):
		_tries.append(Stranger.frames_from(m.strip_edges(), _start))
	_phantom.setup(_tries[0], false)
	_phantom.make_phantom(_mat)
	_phantom.global_position = _start
	var player := get_tree().get_first_node_in_group("player") as CanvasItem
	_phantom.z_index = (player.z_index - 1) if player else 0
	_phantom.set_physics_process(false)
	_phantom.visible = false
	_phantom.played.connect(_on_played)
	_light = Stranger.glow_light(COLOR, 0.7, 0.0)
	_phantom.add_child(_light)
	var r := _room_global()
	for n in _level.find_children("*", "Area2D", true, false):
		if n is Spike and r.grow(32).has_point((n as Node2D).global_position):
			_spikes.append(n)
	for n in _level.find_children("*", "Node2D", true, false):
		if n.get_script() == BladeScript and r.grow(64).has_point((n as Node2D).global_position):
			_blades.append(n)


func _room_global() -> Rect2:
	var xf := _level.global_transform
	return Rect2(xf * room.position, room.size)


func _physics_process(delta: float) -> void:
	if _phantom == null:
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var inside := player != null and _room_global().has_point(player.global_position)
	if not inside:
		if _state != "off":
			_stop()
		return
	match _state:
		"off":
			_state = "waiting"
			_wait = 0.4
		"waiting":
			_wait -= delta
			if _wait <= 0.0 and _on_beat(delta):
				_begin_try()
		"playing":
			if _hit_hazard() or _fell_out():
				_die()


func _on_beat(delta: float) -> bool:
	if sync_period <= 0.0:
		return true
	var t := Time.get_ticks_msec() / 1000.0
	var d := fposmod(t / sync_period - sync_at, 1.0)
	return d < delta / sync_period + 0.0001


func _begin_try() -> void:
	_state = "playing"
	if _tries.size() > 1:
		_phantom.set("_frames", _tries[_next_try])
		_next_try = (_next_try + 1) % _tries.size()
	_phantom.set("_current_frame", 0)
	_phantom.set("_gone", 0)
	_phantom.global_position = _start
	_mat.set_shader_parameter("glitch", 0.0)
	_phantom.modulate = Color(1, 1, 1, 0)
	_phantom.visible = true
	_phantom.set_physics_process(true)
	var t := create_tween()
	t.tween_property(_phantom, "modulate:a", 1.0, FADE_IN)
	t.parallel().tween_property(_light, "energy", 0.55, FADE_IN)


## Its moves ran out without anything killing it: it just fades.
func _on_played() -> void:
	if _state != "playing":
		return
	furthest = _level.to_local(_phantom.global_position)
	_state = "dying"
	var t := create_tween()
	t.tween_property(_phantom, "modulate:a", 0.0, 0.6)
	t.parallel().tween_property(_light, "energy", 0.0, 0.6)
	await t.finished
	if _state == "dying":
		_state = "waiting"
		_wait = pause


func _die() -> void:
	_state = "dying"
	tries += 1
	last_death = _level.to_local(_phantom.global_position)
	_phantom.set_physics_process(false)
	if _on_screen():
		SoundManager.play(SFX_DIE, -14.0, 0.6)
	var t := create_tween()
	t.tween_method(func(g): _mat.set_shader_parameter("glitch", g), 0.0, 1.0, BREAK_TIME)
	t.parallel().tween_property(_phantom, "modulate", Color(1.6, 0.7, 0.5, 0.0), BREAK_TIME).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(_light, "energy", 0.0, BREAK_TIME)
	await t.finished
	if _state == "dying":
		_phantom.visible = false
		_state = "waiting"
		_wait = pause


func _stop() -> void:
	_state = "off"
	_next_try = 0
	_phantom.set_physics_process(false)
	var t := create_tween()
	t.tween_property(_phantom, "modulate:a", 0.0, 0.3)
	t.parallel().tween_property(_light, "energy", 0.0, 0.3)


func _on_screen() -> bool:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	return player != null and player.global_position.distance_to(_phantom.global_position) < 500.0


func _fell_out() -> bool:
	return _phantom.global_position.y > _room_global().end.y + 16.0


## Touching a spike (or a ceiling thorn), a spear in flight or a blade.
## Measured from its middle: its body is 9 x 15, origin 8 px above its feet.
func _hit_hazard() -> bool:
	var p: Vector2 = _phantom.global_position
	for s in _spikes:
		var d: Vector2 = (s as Node2D).global_position - p
		if absf(d.x) < 10.0 and absf(d.y) < 11.0:
			return true
	for s in get_tree().get_nodes_in_group("spear"):
		var d: Vector2 = (s as Node2D).global_position - p
		if absf(d.x) < 11.0 and absf(d.y) < 9.0:
			return true
	for b in _blades:
		for blade in b.get("_blades"):
			if (blade as Node2D).global_position.distance_to(p) < 14.0:
				return true
	return false
