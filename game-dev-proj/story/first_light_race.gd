#first_light_race.gd
# Level 16 "First Light", the final level: the race against the Warden, start
# to finish. One node in the level runs all of it:
#   the gate:  Ren arrives; the title over the gate reads "Freedom". The
#              Warden says his piece (a story beat), then the bells count
#              3-2-1 while the title breaks up between "Freedom" and "?????",
#              and on the last bell it settles on "First Light", the gate lifts
#              and he runs.
#   the race:  three legs, each a race of its own to the next lantern (the
#              last one to the light). The Warden is a replay (`path`, baked by
#              dev/level_16_gen/sim.py from Ren's own movement rules), played
#              faster than Ren can run and through the traps, which don't touch
#              him any more. He keeps near Ren while Ren keeps up with his
#              patience (`pars`), and leaves him when he doesn't. The traps run
#              on the race's clock (scripts/trap_clock.gd), so every try is the
#              same. A bar at the top shows who leads and by how much; an arrow
#              at the screen's edge shows where he is when he's off
#              it. Ren loses the leg if the Warden gets to its end first, or
#              `lose_leads[leg]` s ahead: back to the leg's lantern, and the
#              Warden back to his place beside its gate.
#              Ren's sabotages (story/race_block.gd) each stop him once; some
#              stones break once he has been over them (story/race_ledge.gd);
#              and in room 18 he stumbles where he always fell.
#   between:   Ren lights the lantern first: the Warden catches up, a few
#              words, three bells, the next gate lifts. Under the last leg the
#              tower comes down.
#   the light: Ren crosses the line first. The Warden comes up behind him, and
#              the reveal plays. Then the light is open: walk into it and he
#              is set free; or stand there, and he tells you to go on, and in
#              the end goes without you (the secret ending).
# The Warden is Ren's own sprite in the stranger's look (story/stranger.gd),
# brighter than his old tries in Level 15: this one is really him.
extends Node2D

const Stranger := preload("res://story/stranger.gd")
const BUBBLE := preload("res://story/speech_bubble.gd")
const TrapClock := preload("res://scripts/trap_clock.gd")
const FONT := preload("res://assets/fonts/BoldPixels.ttf")
const ANIMS := ["idle", "run", "jump_up", "jump_down", "wall_slide", "double_jump", "hit"]
const RUN := 1.3          # times Ren's speed, when he's in front
const CATCH_UP := 1.6     # when he's dropped behind
const HEELS := 0.8        # seconds behind that he's content with
const FAR := 1.3          # seconds ahead at which he stops for Ren
const NEAR := 0.45        # and sets off again
const COLOR := Color(1.0, 0.8, 0.45)
const SFX_BELL := "res://audio/sfx/chime.wav"
const SFX_GATE := "res://audio/sfx/stone_door.mp3"
const SFX_GO := "res://audio/sfx/woosh.mp3"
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
## His patience, leg by leg, in seconds: this is what Ren races. While Ren keeps
## up with it the Warden plays with him: ahead, he stops (at `rests`) and looks
## back until Ren has nearly caught him; behind, he's at his heels. Slower than
## it, and he's gone.
@export var pars: PackedFloat32Array = [32.5, 49.5, 32.0]
## Frames of the run where he may stop: solid ground.
@export var rests: PackedInt32Array = []
## This many seconds ahead and he's too far gone: Ren has lost the leg.
@export var lose_leads: PackedFloat32Array = [6.0, 4.5, 3.0]
@export var title: NodePath
## The gates the three legs start from.
@export var gates: Array[NodePath] = []
## The lanterns they start from (the first: where Ren arrives).
@export var lanterns: Array[NodePath] = []
## The tower falling under the last leg (traps/rising_collapse.gd).
@export var collapse: NodePath
@export var finish: NodePath
@export var light: NodePath

# the story (drafts: lines in the Warden's voice stay short; Ren never gets a
# straight answer)
const GATE_LINES := [
	{"who": WARDEN, "text": "I always fall in the same place. Race me."},
	{"who": HERO, "text": "Race you? Why would I... what place?"},
	{"who": WARDEN, "text": "You'll see it when we get there."},
	{"who": HERO, "text": "Wait, I didn't say yes!"},
	{"who": WARDEN, "text": "Keep up."},
]
# at the second and third gates
const LEG_LINES := [
	[],
	[
		{"who": HERO, "text": "Ha! Beat you. So, are we done?"},
		{"who": WARDEN, "text": "That was the part I never lost. It gets harder from here."},
		{"who": HERO, "text": "How many times have you run this?"},
		{"who": WARDEN, "text": "Enough that the blades stopped hitting me. They'll still hit you."},
	],
	[
		{"who": HERO, "text": "The tower's shaking. Is it... is it falling?"},
		{"who": WARDEN, "text": "It only holds for one of us. It always did."},
		{"who": HERO, "text": "Then why do you keep climbing it?"},
		{"who": WARDEN, "text": "Because I have never once reached the top. Run, Ren."},
	],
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
# The secret ending: Ren stands before the light and doesn't go. Said one after
# another; moving breaks it off, standing still again takes it up where it was.
const STAY_LINES := [
	{"who": WARDEN, "text": "Go on. It's open."},
	{"who": HERO, "text": "If I go through, what happens to you?"},
	{"who": WARDEN, "text": "Then Ren made it out, and I can rest."},
	{"who": HERO, "text": "Ren? That's MY name."},
	{"who": WARDEN, "text": "It was mine first. I died on that climb. You're the echo I woke to finish it."},
	{"who": HERO, "text": "I'm... an echo? Then I won't go. Not without you."},
	{"who": WARDEN, "text": "It only opens once. If you stay, it shuts, and I never get free."},
	{"who": WARDEN, "text": "And you'll be the Warden, until you wake an echo of your own."},
]
const LEFT_LINES := [
	{"who": WARDEN, "text": "...You stayed. I told you to go."},
	{"who": HERO, "text": "Wait, the light! It's closing! Don't leave me here!"},
]
const ENDING := "res://story/ending.tscn"
const STAY_AFTER := 5.0      # seconds standing still before he speaks
const STAY_AGAIN := 1.5      # and before he goes on, if Ren moved

signal race_won(margin: float)
signal race_lost

var state := "waiting"   # waiting -> intro -> countdown -> racing (-> between -> countdown -> racing) x2 -> won -> light -> ending
var leg := 0              # 0..2
var t := 0.0              # the Warden's frame (fractional)
var hold_left := 0.0      # seconds he stands still (a sabotage, a rewind)
var clock := 0.0          # the race's own time: the leg's traps run on it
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
var _leg_falls := 0
var _resting := false            # he's stopped to look back
var _left_him := false
var _held_for := 0.0             # what the sabotages have cost him this leg
var _last_rest := [-1, -1, -1]
var _trap_areas: Array = []
var _trail := 0.0
var _talked_stumble := false
var _light_time := 0.0
var _stay_at := 0                # how far into STAY_LINES they are
var _staying := false            # they're talking
var _bubbles: Array = []
var _glitch_on := false
var _glitch_t := 0.0
var _leg_from: Array = []        # per leg: the frames he starts and ends it at
var _leg_to: Array = []
var _collapse: Node2D


func _ready() -> void:
	_level = get_parent() as Node2D
	add_to_group("first_light_race")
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
	_leg_from = [0, int(marks.get("leg2", 0)), int(marks.get("leg3", 0))]
	_leg_to = [int(marks.get("end1", 0)), int(marks.get("end2", 0)), int(marks.get("line", path.size() - 1))]
	_collapse = get_node_or_null(collapse) as Node2D
	for i in rests:
		for n in 3:
			if i >= _leg_from[n] and i < _leg_to[n]:
				_last_rest[n] = i
	for a in _level.find_children("*", "Area2D", true, false):
		if a.name == "Hitbox" or (a.name == "Blade" and "swing_deg" in a.get_parent()):
			_trap_areas.append(a)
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
	# won in an earlier visit (FINAL picked again, a retry after winning): the
	# race starts over, from the gate's talk to the light
	if StoryDirector.seen.has("race:won"):
		_forget_race()


func _exit_tree() -> void:
	TrapClock.shift = 0.0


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
				_begin()
		"racing":
			if dead and not _was_dead:
				hold_left = INF          # he waits while Ren comes back
			elif _was_dead and not dead:
				_rewind()
			elif not dead:
				clock += delta
				_advance(delta)
				_update_lead()
				if patience_left() <= 0.0 and not _left_him:
					_left_him = true
					_hud.flash("HE'S DONE WAITING", 0.6)
				if t >= float(_leg_to[leg]):
					_lose("line")
				elif lead > lose_lead() and clock >= _par_at(t):
					_lose("lead")
		"light":
			_light_time = 0.0 if _any_input() else _light_time + delta
			_watch_light()
	_was_dead = dead
	if state in ["countdown", "racing", "between"]:
		TrapClock.set_now(clock)
	if _glitch_on:
		_glitch_t += delta
		_glitch_title()


## How fast he's going: quick, a sprint to catch Ren up, and Ren's own pace
## once he's at his heels, so he only goes by when Ren slows.
func pace() -> float:
	if lead < -HEELS:
		return CATCH_UP
	if lead > FAR and clock < _par_at(t):
		return 0.9                      # nowhere to stop just here: he lets Ren close up
	return RUN if lead > 0.0 else 1.0


## The clock by which he'd have left frame `i` behind, sabotages allowed for.
func _par_at(i: float) -> float:
	var from: float = _leg_from[leg]
	return (i - from) / (float(_leg_to[leg]) - from) * pars[leg] + _held_for


## 1 at the GO .. 0: he won't wait for Ren any longer.
func patience_left() -> float:
	var all := pars[leg] + _held_for
	return clampf(1.0 - clock / all, 0.0, 1.0)


## He's at one of his stopping places: does he stand there and look back?
func _looks_back(i: int) -> bool:
	if clock >= _par_at(i):
		return false                    # out of patience
	if i == _last_rest[leg]:
		return true                     # one step from winning, and he lets Ren come
	return lead > (NEAR if _resting else FAR)


func lose_lead() -> float:
	return lose_leads[leg]


func _advance(delta: float) -> void:
	if hold_left > 0.0:
		hold_left -= delta
		if _figure.animation != "idle" and int(t) < anims.size() and anims[int(t)] != 6:
			_figure.play("idle")
		return
	if int(t) in rests and _looks_back(int(t)):
		if not _resting:
			_resting = true
			_figure.play("idle")
		_figure.flip_h = _player.global_position.x < _figure.global_position.x
		return
	if _resting:
		_resting = false
		_last_anim = -1
		SoundManager.play(SFX_GO, -8)
	_flicker()
	_leave_trail(delta)
	var before := int(t)
	t = minf(t + delta * 60.0 * pace(), path.size() - 1)
	for i in range(before + 1, int(t)):       # a place to stop he'd have run past
		if i in rests and _looks_back(i):
			t = i
			break
	var now := int(t)
	# a sabotage in his way: he stops in front of it
	for b in _blocks:
		var m: int = int(marks.get(b.mark, -1))
		if m >= 0 and before < m and now >= m and b.is_down() and not held.has(b.name):
			t = m
			hold_left = b.hold
			_held_for += b.hold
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


## The traps pass through him: he breaks up for a moment as they do.
func _flicker() -> void:
	var near := false
	for a in _trap_areas:
		if is_instance_valid(a) and a.global_position.distance_squared_to(_figure.global_position) < 900.0:
			near = true
			break
	_mat.set_shader_parameter("glitch", 0.45 if near else 0.0)


## He's quick enough to leave himself behind: a fading copy every few frames.
func _leave_trail(delta: float) -> void:
	_trail -= delta
	if _trail > 0.0 or not (ANIMS[maxi(_last_anim, 0)] in ["run", "jump_up", "jump_down", "double_jump"]):
		return
	_trail = 0.045
	var tex := _figure.sprite_frames.get_frame_texture(_figure.animation, _figure.frame)
	if tex == null:
		return
	var s := Sprite2D.new()
	s.texture = tex
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.offset = _figure.offset
	s.flip_h = _figure.flip_h
	s.z_index = _figure.z_index - 1
	s.modulate = Color(COLOR, 0.4)
	add_child(s)
	s.global_position = _figure.global_position
	var tw := s.create_tween()
	tw.tween_property(s, "modulate:a", 0.0, 0.3)
	tw.tween_callback(s.queue_free)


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


## Ren is in the level: the gate's talk, or (a Continue from a lantern up the
## spire) the leg that lantern starts.
func _begin() -> void:
	state = "intro"
	var at_lantern := 0
	for i in [2, 1]:
		var l := get_node_or_null(lanterns[i]) as Node2D
		if l and l.global_position.distance_to(_player.global_position) < 40.0:
			at_lantern = i
			break
	if at_lantern > 0:
		for i in at_lantern:
			_open_gate(i)
		_set_title("First Light")
		_start_leg(at_lantern)
		_place(_leg_from[leg])
		await _countdown()
		return
	# anywhere else up here (a save from before the spire was rebuilt): the gate
	var start := get_node_or_null(lanterns[0]) as Node2D
	if start and _room_of(_level.to_local(_player.global_position)) != 0:
		_player.global_position = start.global_position + Vector2(0, 8)
		_player.velocity = Vector2.ZERO
		GameManager.set_checkpoint(start.global_position)
	_intro()


## Three bells, and the leg's gate lifts. The first time, the title breaks up.
func _countdown() -> void:
	state = "countdown"
	if leg == 0:
		_glitch_on = true
		_glitch_t = 0.0
	var step := 1.0 if leg == 0 else 0.7
	clock = -3.0 * step
	for n in [3, 2, 1]:
		SoundManager.play(SFX_BELL, -4 + (3 - n) * 2)
		_hud.flash(str(n), 0.3)
		var till := clock + step
		while clock < till:
			await get_tree().physics_frame
			if not is_inside_tree():
				return
			clock += get_physics_process_delta_time()
	if leg == 0:
		_glitch_on = false
		_set_title("First Light")
	_hud.flash("GO")
	SoundManager.play(SFX_BELL, 2)
	_open_gate(leg)
	_start_leg(leg)
	state = "racing"
	if _collapse:
		if leg == 2:
			_collapse.begin(maxf(-clock, 0.0))
			var cam := get_tree().get_first_node_in_group("camera")
			if cam and cam.has_method("shake"):
				cam.shake(5.0, 0.9)
		else:
			_collapse.stop()


## Everything as it is on a leg's GO: the Warden in his place by the gate, on
## the ground, the traps at the start of their time.
func _start_leg(n: int) -> void:
	leg = n
	t = _leg_from[n]
	clock = 0.0
	hold_left = 0.0
	_resting = false
	_left_him = false
	_held_for = 0.0
	lead = 0.0
	_place(int(t))
	_figure.play("idle")
	for b in _blocks:
		var m: int = int(marks.get(b.mark, -1))
		if m >= _leg_from[n]:
			b.rewind(int(t), m)
			held.erase(b.name)


func _open_gate(n: int) -> void:
	var g := get_node_or_null(gates[n]) if n < gates.size() else null
	if g == null:
		return
	SoundManager.play(SFX_GATE, -6)
	for c in g.get_children():
		if c is CollisionShape2D:
			(c as CollisionShape2D).set_deferred("disabled", true)
		elif c.has_method("lift"):
			c.lift()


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
## Ren lit the next leg's lantern before the Warden got there: the leg is his.
func _on_checkpoint(pos: Vector2) -> void:
	if state != "racing" or leg >= 2:
		return
	var l := get_node_or_null(lanterns[leg + 1]) as Node2D
	if l and l.global_position.distance_to(pos) < 1.0:
		_leg_won()


func _leg_won() -> void:
	state = "between"
	_hud.flash("AHEAD", 0.5)
	# kept in the save, so a Continue from here still counts them
	if not held.is_empty():
		StoryDirector.seen["race:held"] = true
	if leg == 1 and _leg_falls == 0:
		Achievements.unlock("no_second_chances")
	_leg_falls = 0
	SaveManager.save()
	SoundManager.play(SFX_BELL, 0)
	await get_tree().create_timer(0.7).timeout
	await _appear(path[_leg_from[leg + 1]])
	while is_inside_tree() and (_player.get("is_dead") or not _player.is_on_floor()):
		await get_tree().physics_frame
	if not is_inside_tree():
		return
	leg += 1
	_start_leg(leg)
	_figure.flip_h = _player.global_position.x < _figure.global_position.x
	await StoryDirector.play("race:leg%d" % (leg + 1), LEG_LINES[leg])
	await _countdown()


## The Warden comes out of the air at `at` (level coordinates), so nobody has
## to stand about waiting for him to run there.
func _appear(at: Vector2) -> void:
	hold_left = 0.0
	var tw := create_tween()
	tw.tween_property(_figure, "modulate:a", 0.0, 0.15)
	await tw.finished
	_figure.global_position = _level.to_global(at)
	_last_anim = -1
	_figure.play("idle")
	_figure.flip_h = _player.global_position.x < _figure.global_position.x
	tw = create_tween()
	tw.tween_method(func(v): _mat.set_shader_parameter("glitch", v), 1.0, 0.0, 0.35)
	tw.parallel().tween_property(_figure, "modulate:a", 1.0, 0.25)
	await tw.finished


## Ren is back at the leg's lantern: the same race again, from its start.
func _rewind() -> void:
	deaths += 1
	_leg_falls += 1
	if not StoryDirector.seen.has("race:fell"):
		StoryDirector.seen["race:fell"] = true
		SaveManager.save()
	_start_leg(leg)
	hold_left = 0.9
	clock = -0.9
	_talked_stumble = false
	if _collapse and leg == 2:
		_collapse.begin(maxf(-clock, 0.0))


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
	lead = (t - best) / 60.0


func _on_finish(body: Node) -> void:
	if body != _player or state != "racing":
		return
	state = "won"
	margin = maxf(pars[2] + _held_for - clock, 0.0)     # what was left of his patience
	if _collapse:
		_collapse.stop()
	race_won.emit(margin)
	StoryDirector.seen["race:won"] = true
	_hud.flash("YOU WIN")
	Achievements.unlock("first_light")
	if margin < 1.0:
		Achievements.unlock("photo_finish")
	if held.is_empty() and not StoryDirector.seen.has("race:held"):
		Achievements.unlock("fair_race")
	if deaths == 0 and not StoryDirector.seen.has("race:fell"):
		Achievements.unlock("clean_race")
	GameManager.record_level_clear(_level.name, 0, false, 0.0, deaths)
	# he's there with Ren at once: no standing about while he runs the rest
	while is_inside_tree() and not _player.is_on_floor():
		await get_tree().physics_frame
	if not is_inside_tree():
		return
	var ren_x := _level.to_local(_player.global_position).x
	var end: Vector2 = path[_leg_to[2]]
	await _appear(Vector2(maxf(ren_x + 26.0, end.x), end.y))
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
	if _any_input():
		_hush()
	elif not _staying and _light_time >= (STAY_AFTER if _stay_at == 0 else STAY_AGAIN):
		_stay_talk()


## The two of them, one line after another, for as long as Ren stands there.
## Heard out to the end, the light shuts.
func _stay_talk() -> void:
	_staying = true
	while _stay_at < STAY_LINES.size():
		var line: Dictionary = STAY_LINES[_stay_at]
		var hero: bool = line["who"] == HERO
		await _bubble(_player if hero else _figure, line["text"], _hero_color() if hero else COLOR)
		if not is_inside_tree() or state != "light" or not _staying:
			_staying = false
			return
		_stay_at += 1
	state = "ending"
	_left_behind()


## Ren moved: the talk breaks off.
func _hush() -> void:
	if not _staying:
		return
	_staying = false
	for b in _bubbles:
		if is_instance_valid(b):
			b.cut = true


func _any_input() -> bool:
	for action in ["left", "right", "jump", "interact", "echo_slot_1", "echo_slot_2", "echo_slot_3", "clear_echoes", "respawn"]:
		if Input.is_action_pressed(action):
			return true
	return false


## Forgets this race's story beats and places, so it can be run again in full.
func _forget_race() -> void:
	for key in StoryDirector.seen.keys():
		if str(key).begins_with("race:"):
			StoryDirector.seen.erase(key)


## Ren goes through: the Warden is free at last.
func _through() -> void:
	_player.set("controls_locked", true)
	await _bubble(_figure, FREED_LINE, COLOR)
	await _fade_figure()
	Achievements.unlock("way_home")
	await get_tree().create_timer(0.6).timeout
	_end("freed")


## The secret ending: Ren never goes, and in the end the Warden goes without
## him, still not free.
func _left_behind() -> void:
	_player.set("controls_locked", true)
	await _bubble(_figure, LEFT_LINES[0]["text"], COLOR)
	var l := get_node_or_null(light)
	if l and l.has_method("shut"):
		l.shut()
	_fade_figure(true)
	await _bubble(_player, LEFT_LINES[1]["text"], _hero_color())
	await get_tree().create_timer(0.4).timeout
	Achievements.unlock("left_behind")
	_end("left")


func _fade_figure(unfreed := false) -> void:
	var tw := create_tween()
	tw.tween_method(func(v): _mat.set_shader_parameter("glitch", v), 0.0, 1.0, 2.2 if unfreed else 1.4)
	tw.parallel().tween_property(_figure, "modulate:a", 0.0, 2.2 if unfreed else 1.6)
	tw.parallel().tween_property(_light, "energy", 0.0, 1.6)
	await tw.finished


## Hands over to the ending (story/ending.gd): out through white if Ren went
## into the light, through black if he stayed.
func _end(which: String) -> void:
	_player.set("controls_locked", true)
	StoryDirector.seen["ending"] = which
	_forget_race()
	SaveManager.save()
	MusicManager.stop()
	var cover := StoryDirector.cover
	cover.color = Color(1, 1, 1, 0) if which == "freed" else Color(0, 0, 0, 0)
	cover.show()
	var tw := create_tween()
	tw.tween_property(cover, "color:a", 1.0, 1.6)
	await tw.finished
	get_tree().change_scene_to_file(ENDING)


# ─────────────────────────────────────────────────────────────── helpers
func _bubble(who: Node2D, text: String, color: Color) -> void:
	if not is_instance_valid(who):
		return
	var b := BUBBLE.new()
	_level.add_child(b)
	_bubbles = _bubbles.filter(func(x): return is_instance_valid(x))
	_bubbles.append(b)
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


## He has his feet on something, mid-race (story/race_ledge.gd asks).
func warden_stands() -> bool:
	return state == "racing" and int(t) < anims.size() and ANIMS[anims[int(t)]] in ["idle", "run"]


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
		var k := clampf(race.lead / race.lose_lead(), -1.0, 1.0)
		var mid := bar.position.x + w / 2
		var fill := Rect2(mid, bar.position.y, k * w / 2, bar.size.y).abs()
		var c := COLOR if k > 0 else Color(0.55, 0.75, 1.0)
		if k > 0.7:
			c = Color(1.0, 0.4, 0.35)   # nearly gone
		_draw_node.draw_rect(fill, c)
		_draw_node.draw_rect(Rect2(mid - 1, bar.position.y - 3, 2, bar.size.y + 6), Color(1, 1, 1, 0.9))
		# his patience, draining: gone, and he stops waiting
		var left: float = race.patience_left()
		var thin := Rect2(bar.position.x, bar.end.y + 4, w * left, 3)
		_draw_node.draw_rect(Rect2(bar.position.x, bar.end.y + 4, w, 3), Color(0.05, 0.04, 0.08, 0.75))
		_draw_node.draw_rect(thin, Color(1.0, 0.35, 0.3) if left < 0.2 else Color(1.0, 0.92, 0.75, 0.9))
		var who := "WARDEN" if race.lead > 0.05 else ("YOU" if race.lead < -0.05 else "LEVEL")
		var txt := who if who == "LEVEL" else "%s +%.1f s" % [who, absf(race.lead)]
		var size := FONT.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
		_draw_node.draw_string_outline(FONT, Vector2(vp.x / 2 - size.x / 2, bar.end.y + 26), txt,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color(0.08, 0.05, 0.1))
		_draw_node.draw_string(FONT, Vector2(vp.x / 2 - size.x / 2, bar.end.y + 26), txt,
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
