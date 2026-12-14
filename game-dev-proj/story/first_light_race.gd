#first_light_race.gd
# Level 16 "First Light", the final level: the race against the Warden, start
# to finish. One node in the level runs all of it:
#   the gate:  Ren arrives; the title over the gate reads "Freedom". The
#              Warden says his piece (a story beat), then the bells count
#              3-2-1 while the title breaks up between "Freedom" and "?????",
#              and on the last bell it settles on "First Light", the gate lifts
#              and he runs.
#   the race:  the Warden is a replay (`path`, baked by
#              dev/level_16_gen/sim.py from Ren's own movement rules) played
#              at `pace`. A bar at the top shows who leads and by how much; an
#              arrow at the screen's edge shows him when he's off it. Ren loses
#              if the Warden crosses the line first or gets `lose_lead` s
#              ahead: back to the last lantern. At each lantern Ren lights, the
#              Warden's place is remembered, and every retry from it puts him
#              back there: a retry is always the same race.
#              Ren's three sabotages (story/race_block.gd) each stop him once
#              in front of them; in room 6 he stumbles where he always fell
#              (that's in the replay) and the two of them talk in bubbles.
#   the light: Ren crosses the line first. The Warden comes up behind him, and
#              the reveal plays. Then the light is open: walk into it and he
#              is set free; or stand there, and he tells you to go on, and in
#              the end goes without you (the secret ending).
# The Warden is Ren's own sprite in the stranger's look (story/stranger.gd),
# brighter than his old tries in Level 15: this one is really him.
extends Node2D

const Stranger := preload("res://story/stranger.gd")
const BUBBLE := preload("res://story/speech_bubble.gd")
const FONT := preload("res://assets/fonts/BoldPixels.ttf")
const ANIMS := ["idle", "run", "jump_up", "jump_down", "wall_slide", "double_jump", "hit"]
const COLOR := Color(1.0, 0.8, 0.45)
const SFX_BELL := "res://audio/sfx/chime.wav"
const SFX_GATE := "res://audio/sfx/stone_door.mp3"
const SFX_LOSE := "res://audio/sfx/woosh_r.mp3"
const HERO := "Ren"
const WARDEN := "Warden"

## The Warden's run, one entry per 1/60 s, in level coordinates (sim.py).
@export var path: PackedVector2Array
@export var anims: PackedByteArray
@export var flips: PackedByteArray
## Frame numbers of the run's named points: the sabotages' stopping points,
## "stumble", "line" (he crosses the finish line), "finish" (the light).
@export var marks: Dictionary = {}
## The screens in race order, level coordinates.
@export var rooms: Array[Rect2] = []
## His speed: 1 = the replay as sim.py made it (a near-perfect run).
@export var pace: float = 0.92
## This many seconds ahead and he's too far gone: Ren has lost.
@export var lose_lead: float = 8.0
@export var title: NodePath
@export var start_gate: NodePath
@export var finish: NodePath
@export var light: NodePath

# the story (drafts: lines in the Warden's voice stay short; Ren never gets a
# straight answer)
const GATE_LINES := [
	{"who": WARDEN, "text": "I always fall in the same place. Race me."},
	{"who": HERO, "text": "Race you? Why would I... what place?"},
	{"who": WARDEN, "text": "You'll see it when we get there."},
	{"who": HERO, "text": "Wait, I didn't say yes!"},
]
const STUMBLE_LINES := [
	{"who": HERO, "text": "Hey! Are you okay?!"},
	{"who": WARDEN, "text": "Don't stop. Not here. Never here."},
	{"who": HERO, "text": "How do you know this ledge so well?"},
]
const REVEAL_LINES := [
	{"who": HERO, "text": "I won? Then why do you look happy?"},
	{"who": WARDEN, "text": "There was only ever one of us."},
	{"who": HERO, "text": "One of... what? You have my face. Why do you have my face?"},
	{"who": WARDEN, "text": "The light's open. It's yours."},
	{"who": HERO, "text": "No, wait! I don't understand. Who are you?!"},
]
const LOSE_LINES := ["Again.", "Not yet.", "Again, Ren."]
const FREED_LINE := "You have finally set me free."
const GO_ON_LINE := "Go on."
const STAY_LINES := [
	{"who": HERO, "text": "If I go through... what happens to you?"},
]
const LEFT_LINE := "Wait, where are you going? Don't leave me here!"
const GO_ON_AFTER := 30.0
const LEAVES_AFTER := 60.0

signal race_won(margin: float)
signal race_lost

var state := "waiting"   # waiting -> intro -> countdown -> racing -> won -> light -> ending
var t := 0.0              # the Warden's frame (fractional)
var snap := 0             # his frame when Ren lit the last lantern
var hold_left := 0.0      # seconds he stands still (a sabotage, a rewind)
var deaths := 0
var held := {}            # block name -> true: it held him up this race (Saboteur)
var margin := 0.0
var lead := 0.0           # seconds the Warden is ahead (negative: Ren is)

var _level: Node2D
var _player: CharacterBody2D
var _figure: AnimatedSprite2D
var _mat: ShaderMaterial
var _light: PointLight2D
var _hud: Hud
var _blocks: Array = []
var _was_dead := false
var _room_frames: Array = []     # per room: [first, last] frame of the run in it
var _last_anim := -1
var _talked_stumble := false
var _light_time := 0.0
var _glitch_on := false
var _glitch_t := 0.0
var _arrive := 0                 # where he stops behind Ren once Ren has won


func _ready() -> void:
	_level = get_parent() as Node2D
	if Engine.is_editor_hint():
		return
	for i in 2:
		if not is_inside_tree():
			return
		await get_tree().physics_frame
	if not is_inside_tree() or path.is_empty():
		return
	_player = get_tree().get_first_node_in_group("player") as CharacterBody2D
	for r in rooms.size():
		_room_frames.append([-1, -1])
	for i in path.size():
		var r := _room_of(path[i])
		if r >= 0:
			if _room_frames[r][0] < 0:
				_room_frames[r][0] = i
			_room_frames[r][1] = i
	_arrive = int(marks.get("line", path.size() - 1))
	for b in get_tree().get_nodes_in_group("race_block"):
		if is_ancestor_of(b) or _level.is_ancestor_of(b):
			_blocks.append(b)
			b.dropped.connect(_on_block_dropped.bind(b))
	_build_figure()
	_hud = Hud.new()
	_hud.race = self
	add_child(_hud)
	GameManager.checkpoint_changed.connect(_on_checkpoint)
	var f := get_node_or_null(finish) as Area2D
	if f:
		f.body_entered.connect(_on_finish)
	var title_node := get_node_or_null(title) as Node2D
	if title_node:
		_set_title("Freedom")
	_place(0)
	_figure.flip_h = true   # looking back at Ren
	if StoryDirector.seen.has("race:won"):
		state = "won_before"
		_figure.visible = false
		_open_light()
		return
	# a Continue from a lantern up the spire: the race picks up where he was
	if StoryDirector.seen.has("race:snap"):
		snap = int(StoryDirector.seen["race:snap"])


func _build_figure() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = Shader.new()
	_mat.shader.code = Stranger.SHADER
	_mat.set_shader_parameter("tint", Color(COLOR.r, COLOR.g, COLOR.b, 0.95))
	var src: AnimatedSprite2D = _player.get_node("animations")
	_figure = AnimatedSprite2D.new()
	_figure.sprite_frames = src.sprite_frames
	_figure.offset = src.position
	_figure.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_figure.material = _mat
	_figure.z_index = _player.z_index - 1
	_figure.play("idle")
	add_child(_figure)
	_light = Stranger.glow_light(COLOR, 0.8, 0.75)
	_figure.add_child(_light)


# ─────────────────────────────────────────────────────────────── per frame
func _physics_process(delta: float) -> void:
	if _figure == null or _player == null:
		return
	var dead: bool = _player.get("is_dead")
	match state:
		"waiting":
			if not dead and _in_level(_player.global_position):
				var r := _room_of(_level.to_local(_player.global_position))
				if r == 0 and snap == 0:
					_intro()
				elif r > 0:
					_resume()
		"racing":
			if dead and not _was_dead:
				hold_left = INF          # he waits while Ren comes back
			elif _was_dead and not dead:
				_rewind()
			elif not dead:
				_advance(delta)
				_update_lead()
				if t >= float(marks.get("line", path.size() - 1)):
					_lose("line")
				elif lead > lose_lead:
					_lose("lead")
		"won":
			if t < _arrive:
				t = minf(t + delta * 60.0 * pace, _arrive)
				_place(int(t))
		"light":
			_light_time += delta
			_watch_light()
	_was_dead = dead
	if _glitch_on:
		_glitch_t += delta
		_glitch_title()


func _advance(delta: float) -> void:
	if hold_left > 0.0:
		hold_left -= delta
		if _figure.animation != "idle" and int(t) < anims.size() and anims[int(t)] != 6:
			_figure.play("idle")
		return
	var before := int(t)
	t = minf(t + delta * 60.0 * pace, path.size() - 1)
	var now := int(t)
	# a sabotage in his way: he stops in front of it
	for b in _blocks:
		var m: int = int(marks.get(b.mark, -1))
		if m >= 0 and before < m and now >= m and b.is_down() and not held.has(b.name):
			t = m
			hold_left = b.hold
			held[b.name] = true
			b.used = true
			_place(m)
			_figure.play("idle")
			_release_later(b, b.hold)
			if held.size() == 3:
				Achievements.unlock("saboteur")
			return
	var st: int = int(marks.get("stumble", -1))
	if st >= 0 and before < st and now >= st and not _talked_stumble:
		_talked_stumble = true
		_stumble_talk()
	_place(now)


func _release_later(b: Node, after: float) -> void:
	await get_tree().create_timer(after).timeout
	if is_instance_valid(b):
		b.lift()


func _place(i: int) -> void:
	i = clampi(i, 0, path.size() - 1)
	_figure.global_position = _level.to_global(path[i])
	var a: int = anims[i] if i < anims.size() else 0
	if a != _last_anim:
		_last_anim = a
		var name: String = ANIMS[a]
		if _figure.sprite_frames.has_animation(name):
			_figure.play(name)
	_figure.flip_h = flips[i] == 1 if i < flips.size() else false


# ─────────────────────────────────────────────────────────────── the gate
func _intro() -> void:
	state = "intro"
	_glitch_on = false
	await get_tree().create_timer(0.8).timeout
	# wait for Ren to stand still on the floor first: the beat pauses the game
	while is_inside_tree() and not (_player.is_on_floor() and not _player.get("is_dead")):
		await get_tree().physics_frame
	await StoryDirector.play("race:gate", GATE_LINES)
	await _countdown()


func _countdown() -> void:
	state = "countdown"
	_glitch_on = true
	_glitch_t = 0.0
	for n in [3, 2, 1]:
		SoundManager.play(SFX_BELL, -4 + (3 - n) * 2)
		_hud.flash(str(n))
		await get_tree().create_timer(1.0).timeout
	_glitch_on = false
	_set_title("First Light")
	_hud.flash("GO")
	SoundManager.play(SFX_BELL, 2)
	_open_gate()
	_figure.flip_h = false
	t = 0.0
	snap = 0
	hold_left = 0.0
	state = "racing"


func _open_gate() -> void:
	var g := get_node_or_null(start_gate)
	if g == null:
		return
	SoundManager.play(SFX_GATE, -6)
	for c in g.get_children():
		if c is CollisionShape2D:
			(c as CollisionShape2D).set_deferred("disabled", true)
		elif c.has_method("lift"):
			c.lift()


## Ren came back to a lantern up the spire (a Continue): the race goes on
## from where the Warden was when he lit it.
func _resume() -> void:
	state = "racing"
	_set_title("First Light")
	_open_gate()
	t = snap
	_place(snap)
	hold_left = 1.2
	for b in _blocks:
		b.rewind(snap, int(marks.get(b.mark, -1)))


func _set_title(text: String, wobble := Vector2.ZERO, tint := Color.WHITE) -> void:
	var n := get_node_or_null(title)
	if n == null:
		return
	for l in n.get_children():
		if l is Label:
			(l as Label).text = "FINAL LEVEL\n" + text
	var lbl := n.get_node_or_null("Text") as Label
	if lbl:
		lbl.position = Vector2(-160, -30) + wobble
		lbl.modulate = tint


## The title breaking up: worse with every bell.
func _glitch_title() -> void:
	var k := clampf(_glitch_t / 3.0, 0.0, 1.0)
	if randf() > 0.25 + k * 0.6:
		_set_title("Freedom")
		return
	var word := "Freedom"
	var out := ""
	for ch in word:
		out += "?" if randf() < 0.25 + k * 0.6 else ch
	if randf() < 0.2 + k * 0.4:
		out = "?????"
	var tint := Color(1.0, 0.45, 0.5) if randf() < 0.5 else Color(0.55, 0.95, 1.0)
	_set_title(out, Vector2(randf_range(-4, 4) * (0.5 + k), randf_range(-1, 1)), tint)


# ─────────────────────────────────────────────────────────────── the race
func _on_checkpoint(pos: Vector2) -> void:
	if state != "racing" or not _in_level(pos):
		return
	snap = int(t)
	StoryDirector.seen["race:snap"] = snap


func _rewind() -> void:
	deaths += 1
	t = snap
	_place(snap)
	_figure.play("idle")
	hold_left = 0.9
	_talked_stumble = _talked_stumble and snap >= int(marks.get("stumble", 0))
	for b in _blocks:
		var m: int = int(marks.get(b.mark, -1))
		b.rewind(snap, m)
		if snap < m:
			held.erase(b.name)


func _lose(why: String) -> void:
	SoundManager.play(SFX_LOSE, -4)
	_bubble(_figure, LOSE_LINES[deaths % LOSE_LINES.size()], COLOR)
	race_lost.emit()
	hold_left = INF
	if not _player.get("is_dead"):
		_player.die()


func _on_block_dropped(_b: Node) -> void:
	pass


func _stumble_talk() -> void:
	var r := _room_of(_level.to_local(_player.global_position))
	if r < 0 or absi(r - _room_of(path[int(t)])) > 0:
		return
	for line in STUMBLE_LINES:
		if state != "racing":
			return
		var who: Node2D = _player if line["who"] == HERO else _figure
		await _bubble(who, line["text"], _hero_color() if line["who"] == HERO else COLOR)


func _update_lead() -> void:
	var p := _level.to_local(_player.global_position)
	var r := _room_of(p)
	if r < 0:
		return
	var a: int = _room_frames[r][0]
	var z: int = _room_frames[r][1]
	if a < 0:
		return
	var best := a
	var best_d := INF
	for i in range(a, z + 1, 2):
		var d := path[i].distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = i
	lead = (t - best) / (60.0 * pace) + maxf(hold_left, 0.0) * 0.0


func _on_finish(body: Node) -> void:
	if body != _player or state != "racing":
		return
	state = "won"
	margin = maxf((float(marks.get("line", path.size() - 1)) - t) / (60.0 * pace), 0.0)
	race_won.emit(margin)
	StoryDirector.seen["race:won"] = true
	StoryDirector.seen.erase("race:snap")
	_hud.flash("YOU WIN")
	Achievements.unlock("first_light")
	if margin < 1.0:
		Achievements.unlock("photo_finish")
	if held.is_empty():
		Achievements.unlock("fair_race")
	if deaths == 0:
		Achievements.unlock("clean_race")
	GameManager.record_level_clear(_level.name, 0, false, 0.0, deaths)
	hold_left = 0.0
	# he finishes his run, up to the line behind Ren
	while is_inside_tree() and t < _arrive:
		await get_tree().physics_frame
	_figure.play("idle")
	_figure.flip_h = _figure.global_position.x > _player.global_position.x
	await get_tree().create_timer(0.6).timeout
	await StoryDirector.play("race:reveal", REVEAL_LINES)
	_open_light()
	state = "light"
	_light_time = 0.0


# ─────────────────────────────────────────────────────────────── the light
func _open_light() -> void:
	var l := get_node_or_null(light)
	if l and l.has_method("open"):
		l.open()


func _watch_light() -> void:
	var l := get_node_or_null(light) as Node2D
	if l == null:
		return
	if absf(_player.global_position.x - l.global_position.x) < 14.0 and \
			absf(_player.global_position.y - l.global_position.y) < 24.0:
		state = "ending"
		_through()
		return
	if _light_time >= GO_ON_AFTER and not StoryDirector.seen.has("race:go_on"):
		StoryDirector.seen["race:go_on"] = true
		_go_on()
	elif _light_time >= LEAVES_AFTER:
		state = "ending"
		_left_behind()


func _go_on() -> void:
	await _bubble(_figure, GO_ON_LINE, COLOR)
	for line in STAY_LINES:
		if state != "light":
			return
		await _bubble(_player, line["text"], _hero_color())


## Ren goes through: the Warden is free at last.
func _through() -> void:
	_player.set("controls_locked", true)
	await _bubble(_figure, FREED_LINE, COLOR)
	await _fade_figure()
	await get_tree().create_timer(0.6).timeout
	_end("freed")


## The secret ending: Ren never goes, and in the end the Warden goes without
## him, still not free.
func _left_behind() -> void:
	_bubble(_player, LEFT_LINE, _hero_color())
	await _fade_figure(true)
	await get_tree().create_timer(1.5).timeout
	Achievements.unlock("left_behind")
	_end("left")


func _fade_figure(unfreed := false) -> void:
	var tw := create_tween()
	tw.tween_method(func(v): _mat.set_shader_parameter("glitch", v), 0.0, 1.0, 2.2 if unfreed else 1.4)
	tw.parallel().tween_property(_figure, "modulate:a", 0.0, 2.2 if unfreed else 1.6)
	tw.parallel().tween_property(_light, "energy", 0.0, 1.6)
	await tw.finished


## Hands over to the ending (story/ending.gd), or says The End if there isn't one yet.
func _end(which: String) -> void:
	StoryDirector.seen["ending"] = which
	SaveManager.save()
	var path_ending := "res://story/ending.tscn"
	if ResourceLoader.exists(path_ending):
		get_tree().change_scene_to_file(path_ending)
	else:
		_hud.flash("THE END", 9999.0)


# ─────────────────────────────────────────────────────────────── helpers
func _bubble(who: Node2D, text: String, color: Color) -> void:
	if not is_instance_valid(who):
		return
	var b := BUBBLE.new()
	_level.add_child(b)
	await b.say(who, text, color)
	if is_instance_valid(b):
		b.queue_free()


func _hero_color() -> Color:
	var box = StoryDirector.box
	if box and box.speakers.has(HERO):
		return box.speakers[HERO]["color"]
	return Color(0.6, 0.75, 1.0)


func _room_of(p: Vector2) -> int:
	for i in rooms.size():
		if rooms[i].has_point(p):
			return i
	return -1


func _in_level(global_pos: Vector2) -> bool:
	return _room_of(_level.to_local(global_pos)) >= 0


func warden_position() -> Vector2:
	return _figure.global_position if _figure else Vector2.ZERO


# ─────────────────────────────────────────────────────────────── the HUD
## The lead bar at the top, the arrow at the edge when he's off screen, and the
## big words (the count, GO, YOU WIN).
class Hud extends CanvasLayer:
	var race
	var _draw_node: Control
	var _word: Label
	var _word_tween: Tween

	func _ready() -> void:
		layer = 6
		_draw_node = Control.new()
		_draw_node.set_anchors_preset(Control.PRESET_FULL_RECT)
		_draw_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_draw_node.draw.connect(_draw_hud)
		add_child(_draw_node)
		_word = Label.new()
		_word.add_theme_font_override("font", FONT)
		_word.add_theme_font_size_override("font_size", 48)
		_word.add_theme_color_override("font_color", Color(1.0, 0.92, 0.75))
		_word.add_theme_color_override("font_outline_color", Color(0.12, 0.08, 0.14))
		_word.add_theme_constant_override("outline_size", 8)
		_word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_word.set_anchors_preset(Control.PRESET_FULL_RECT)
		_word.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_word.modulate.a = 0.0
		add_child(_word)

	func _process(_delta: float) -> void:
		_draw_node.queue_redraw()

	func flash(text: String, hold := 0.6) -> void:
		if _word_tween:
			_word_tween.kill()
		_word.text = text
		_word.modulate.a = 1.0
		_word.scale = Vector2.ONE
		_word.pivot_offset = _word.size / 2
		_word_tween = create_tween()
		_word_tween.tween_property(_word, "scale", Vector2(1.15, 1.15), 0.12)
		_word_tween.tween_property(_word, "scale", Vector2.ONE, 0.12)
		_word_tween.tween_interval(hold)
		_word_tween.tween_property(_word, "modulate:a", 0.0, 0.3)

	func _draw_hud() -> void:
		if race == null or race.state != "racing":
			return
		var vp := _draw_node.get_viewport_rect().size
		# the lead bar: the middle is level; his side is right, filling up to
		# the lead that loses
		var w := minf(vp.x * 0.36, 320.0)
		var bar := Rect2(vp.x / 2 - w / 2, 14, w, 10)
		_draw_node.draw_rect(bar.grow(2), Color(0.05, 0.04, 0.08, 0.75))
		var k := clampf(race.lead / race.lose_lead, -1.0, 1.0)
		var mid := bar.position.x + w / 2
		var fill := Rect2(mid, bar.position.y, k * w / 2, bar.size.y).abs()
		var c := COLOR if k > 0 else Color(0.55, 0.75, 1.0)
		if k > 0.7:
			c = Color(1.0, 0.4, 0.35)   # nearly gone
		_draw_node.draw_rect(fill, c)
		_draw_node.draw_rect(Rect2(mid - 1, bar.position.y - 3, 2, bar.size.y + 6), Color(1, 1, 1, 0.9))
		var who := "WARDEN" if race.lead > 0.05 else ("YOU" if race.lead < -0.05 else "LEVEL")
		var txt := who if who == "LEVEL" else "%s +%.1f s" % [who, absf(race.lead)]
		var size := FONT.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
		_draw_node.draw_string_outline(FONT, Vector2(vp.x / 2 - size.x / 2, bar.end.y + 18), txt,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color(0.08, 0.05, 0.1))
		_draw_node.draw_string(FONT, Vector2(vp.x / 2 - size.x / 2, bar.end.y + 18), txt,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 16, c)
		# the arrow at the edge when he's off screen
		var xf := _draw_node.get_viewport().get_canvas_transform()
		var sp: Vector2 = xf * race.warden_position()
		var view := Rect2(Vector2.ZERO, vp).grow(-6)
		if not view.has_point(sp):
			var centre := vp / 2
			var d := (sp - centre).normalized()
			var edge := view.grow(-14)
			var s := INF
			if d.x != 0:
				s = minf(s, ((edge.end.x if d.x > 0 else edge.position.x) - centre.x) / d.x)
			if d.y != 0:
				s = minf(s, ((edge.end.y if d.y > 0 else edge.position.y) - centre.y) / d.y)
			var tip := centre + d * s
			var side := d.orthogonal() * 9
			_draw_node.draw_colored_polygon(PackedVector2Array([tip + d * 12, tip + side, tip - side]), COLOR)
			_draw_node.draw_polyline(PackedVector2Array([tip + d * 12, tip + side, tip - side, tip + d * 12]),
				Color(0.1, 0.06, 0.1), 2.0)
