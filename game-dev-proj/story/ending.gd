# ending.gd
# The two endings of the game, after the race (first_light_race.gd `_end`,
# which leaves which one it was in StoryDirector.seen["ending"]):
#   "freed"  Ren went through the light. He is home, and his mother walks
#            straight through him: he only ever was an echo of the Ren who
#            died. Then the night of the accident takes him back, over and
#            over, a little less of him each time, until he's gone.
#   "left"   the secret one. Ren stayed, the light shut and the Warden went,
#            not freed. Black; what became of Ren, in a few words: he is the
#            Warden now, and the last of them are the first the Warden ever
#            said to him (story_intro.gd). "The End".
# Both go back to the main menu, the first by way of the credits. Advance: Jump / Interact / Enter (a tap on
# phones). Skip (freed only): Esc, the back button, or the Skip button.
# The room is drawn at 4x in world space, so lights work on it; the text is on
# a layer over it.
extends Node2D

const FONT := preload("res://assets/fonts/BoldPixels.ttf")
const Stranger := preload("res://story/stranger.gd")
const Credits := preload("res://scripts/credits.gd")
const HERO_DIR := "res://assets/platformer_metroidvania asset pack v1.01/platformer_metroidvania asset pack v1.01/herochar sprites(new)/"
const PACK := "res://assets/Another Metroidvania Asset Pack Vol. 1 ver. 1.7/Another Metroidvania Asset Pack Vol. 1 ver. 1.7/"
const PROPS := PACK + "UPDATES/UPDATE ver 1.5/props/"
const MOM_SHEET := preload("res://story/ending_art/mom_strip_7.png")
const CREDITS_MUSIC := "res://audio/bgm/home_and_credits.mp3"
const SFX_RAIN := "res://audio/sfx/rain.wav"
const SFX_DOOR := "res://audio/sfx/door_close.mp3"
const SFX_BREAK := "res://audio/sfx/woosh_r.mp3"

const HERO := "Ren"
const MOM := "Mom"
const ECHO_BLUE := Color(0.5, 0.82, 1.0)
const ZOOM := 4.0
const FLOOR := 104.0        # world px; the dialogue box covers what's below
const ROOM_W := 288.0
const WINDOW := Rect2(128, 48, 32, 30)
const PHOTO := Vector2(82, 62)
const DOOR_X := 34.0
const TABLE_X := 82.0
const COUCH_X := 224.0
const REN_STOPS := 168.0
const ROLL_SPEED := 62.0    # the credits, screen px per second
const ROLL_HOLD := 3.0      # seconds before a tap can end them
const WALK := 42.0          # world px per second

const HOME_LINES := [
	{"who": HERO, "text": "This is... our house. I made it. I made it back!"},
	{"who": HERO, "text": "Mom? Mom, I'm home!"},
]
const SORRY_LINES := [
	{"who": HERO, "text": "I'm sorry I didn't call. I kept saying tomorrow, and then..."},
	{"who": HERO, "text": "...Mom?"},
]
const THROUGH_LINES := [
	{"who": HERO, "text": "What... what was that?"},
]
const MOM_LINES := [
	{"who": MOM, "text": "Raining again. It always rains on your night."},
	{"who": MOM, "text": "Goodnight, Ren. Wherever you are."},
	{"who": HERO, "text": "I'm right here! Mom, I'm right HERE!"},
]
# The player puts it together here, and Ren nearly does.
const PHOTO_LINES := [
	{"who": HERO, "text": "That's my face. My jacket. How long has this been here?"},
	{"who": HERO, "text": "\"There was only ever one of us.\""},
	{"who": HERO, "text": "...It was never me, was it? It was him."},
	{"who": HERO, "text": "Then I'm only..."},
]

# the secret one, on black
const LEFT_CARDS := [
	["Ren never went into the light.", 2.6],
	["It closed. The first Ren was never set free.", 3.0],
	["Someone has to keep the Reach. Now it was his turn.", 3.2],
	["Years later, he woke an echo of his own.", 3.0],
]
const LEFT_LAST := "\"Open your eyes.\""

var which := "freed"
var state := "playing"     # playing -> card -> (credits ->) done

var _ren: AnimatedSprite2D
var _ren_mat: ShaderMaterial
var _mom: AnimatedSprite2D
var _room: Room
var _lamp: PointLight2D
var _candle: PointLight2D
var _beam: PointLight2D
var _rain: AudioStreamPlayer
var _black: ColorRect
var _flash: ColorRect
var _text: Label
var _hint: CanvasItem
var _box: DialogueBox
var _skipping := false
var _advance := false


func _ready() -> void:
	which = str(StoryDirector.seen.get("ending", "freed"))
	if which != "left":
		which = "freed"
	_build_overlay()
	# the race faded to this; from here the ending has its own
	StoryDirector.cover.hide()
	StoryDirector.cover.color = Color.BLACK
	if which == "left":
		MusicManager.stop(false)
		_play_left()
	else:
		MusicManager.stop()
		_build_room()
		_play_freed()


# ─────────────────────────────────────────────────────────────── the secret one
func _play_left() -> void:
	await _wait(0.8)
	for c in LEFT_CARDS:
		await _card(c[0], c[1], 34, 0.5)
	await _card(LEFT_LAST, 2.6, 38, 0.5, Color(1.0, 0.8, 0.45))
	await _card("The End", 5.0)
	_leave()


# ─────────────────────────────────────────────────────────────── the way home
func _play_freed() -> void:
	_black.color.a = 0.0
	_flash.color = Color.WHITE
	_rain_to(-12.0, 3.0)
	await _wait(1.0)
	_ren_at(DOOR_X + 14.0, 1)
	await _fade(_flash, "color:a", 0.0, 2.6)
	await _wait(1.0)
	await _talk([HOME_LINES[0]])
	await _walk(_ren, REN_STOPS)
	await _talk([HOME_LINES[1]])
	await _wait(1.2)                 # she doesn't look up
	await _talk([SORRY_LINES[0]])
	_mom.play("idle")                # she gets up
	_mom.position.x = COUCH_X - 10.0
	await _wait(0.9)
	await _talk([SORRY_LINES[1]])
	await _through_him()
	await _talk(THROUGH_LINES)
	await _walk(_mom, TABLE_X + 12.0)
	await _wait(0.9)
	_ren.flip_h = true
	await _talk(MOM_LINES)
	await _walk(_mom, DOOR_X)
	_sfx(SFX_DOOR, -8.0)
	_fade(_lamp, "energy", 0.0, 0.5)
	await _fade(_mom, "modulate:a", 0.0, 0.5)
	await _wait(1.2)
	await _walk(_ren, TABLE_X + 16.0)
	await _wait(0.8)
	await _talk(PHOTO_LINES)
	await _headlights()

	# the night takes him back: the opening, over again, less of him each time
	await _narrate("Tuesday.  11:47 PM.", 1.0)
	await _narrate("Rain again. Same street home.", 0.8)
	await _return(0.5, "Mom! I'm ho-")
	await _narrate("Tuesday.  11:47 PM.", 0.6)
	await _return(0.28, "Mom?")
	await _narrate("Tuesday.", 0.3)
	await _return(0.12, "")

	# and then there's only the room
	_ren.hide()
	await _wait(0.5)
	await _fade(_black, "color:a", 0.0, 1.5)
	await _wait(2.0)
	_room.flame = false
	_fade(_candle, "energy", 0.0, 0.6)
	await _wait(1.6)
	await _fade(_black, "color:a", 1.0, 1.8)
	await _wait(0.8)
	await _card("THE END", 5.0)
	await _roll()
	_leave()


## She crosses the room, and he's in the way, and it makes no difference.
func _through_him() -> void:
	var broken := false
	_mom.flip_h = true
	_mom.play("walk")
	while _mom.position.x > REN_STOPS - 22.0 and not _skipping:
		_mom.position.x -= WALK * get_process_delta_time()
		if not broken and _mom.position.x < REN_STOPS + 9.0:
			broken = true
			_become_echo(0.62)
			_sfx(SFX_BREAK, -6.0)
			var tw := create_tween()
			tw.tween_method(_glitch, 0.9, 0.1, 1.3)
		await get_tree().process_frame
	_mom.play("idle")
	await _wait(0.7)


## Headlights sweep the room through the window, and then the truck.
func _headlights() -> void:
	if _skipping:
		return
	_beam.show()
	_beam.position = Vector2(WINDOW.position.x - 70.0, 70.0)
	_fade(_beam, "energy", 2.6, 1.5)
	_fade(_beam, "position:x", _ren.position.x, 1.5)
	_fade(_flash, "color:a", 0.5, 1.5)
	await _wait(0.5)
	_ren.flip_h = false
	await _wait(1.0)
	await _hit()


func _hit() -> void:
	if _skipping:
		return
	_flash.color.a = 1.0
	_sfx(SFX_BREAK, -2.0, 0.7)
	_beam.hide()
	_black.color.a = 1.0
	await _wait(0.12)
	await _fade(_flash, "color:a", 0.0, 0.25)
	await _wait(0.7)


## Back at the door for a moment, with `left` of him left.
func _return(left: float, line: String) -> void:
	if _skipping:
		return
	_become_echo(left)
	_glitch(0.15 + (0.5 - left))
	_ren_at(DOOR_X + 14.0, 1)
	await _fade(_black, "color:a", 0.0, 0.5)
	_ren.play("run")
	var t := 0.0
	var tag := _say_over(_ren, line)
	while t < 1.5 and not _skipping:
		t += get_process_delta_time()
		_ren.position.x += WALK * 1.4 * get_process_delta_time()
		tag.position = _ren.position + Vector2(-60, -27)
		await get_tree().process_frame
	tag.queue_free()
	await _hit()


## The last card, gone after `hold` seconds, or on a press.
func _card(text: String, hold: float, size := 44, fade := 1.2, color := Color.WHITE) -> void:
	if _hint:
		_hint.hide()
	state = "card"
	_skipping = false
	_black.color.a = 1.0
	_flash.color.a = 0.0
	_text.text = text
	_text.add_theme_font_size_override("font_size", size)
	_text.add_theme_color_override("font_color", color)
	_text.modulate.a = 0.0
	await _fade(_text, "modulate:a", 1.0, fade)
	await _until_advance(hold)
	await _fade(_text, "modulate:a", 0.0, fade)


## The credits, rolling up on black over the sound of the rain. After ROLL_HOLD
## seconds a line at the top right says so, and a tap, click or key ends them.
func _roll() -> void:
	state = "credits"
	_rain_to(-24.0, 1.5)
	MusicManager.play(CREDITS_MUSIC)
	var col := Credits.column(1.3)
	_black.add_child(col)
	var view := get_viewport_rect().size
	col.size = Vector2(view.x, 0)
	col.position = Vector2(0, view.y)
	await get_tree().process_frame   # the column learns its height
	var exit := MenuStyle.label("Tap anywhere to exit credits", 18, Color(1, 1, 1, 0.6))
	_black.get_parent().add_child(exit)
	exit.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	exit.modulate.a = 0.0
	var t := 0.0
	_advance = false
	while col.position.y + col.size.y > 0.0 and not _advance:
		col.position.y -= ROLL_SPEED * get_process_delta_time()
		await get_tree().process_frame
		t += get_process_delta_time()
		if t < ROLL_HOLD:
			_advance = false   # too early: the tap that closed "THE END", say
		else:
			exit.modulate.a = minf(1.0, (t - ROLL_HOLD) / 0.4)
	exit.queue_free()
	_rain_to(-80.0, 1.2)
	MusicManager.stop()
	await _fade(col, "modulate:a", 0.0, 1.2)


func _leave() -> void:
	state = "done"
	SaveManager.quit_to_menu()


# ─────────────────────────────────────────────────────────────── beats
# Every wait below ends at once when the player skips, so _play_freed runs
# straight through to its card.
func _wait(seconds: float) -> void:
	var t := 0.0
	while t < seconds and not _skipping:
		await get_tree().process_frame
		t += get_process_delta_time()


func _until_advance(auto: float) -> void:
	_advance = false
	var t := 0.0
	while t < auto and not _advance and not _skipping:
		await get_tree().process_frame
		t += get_process_delta_time()


func _fade(what: Object, property: String, to: float, seconds: float) -> void:
	if _skipping:
		return
	var tw := create_tween()
	tw.tween_property(what, property, to, seconds)
	while tw.is_running() and not _skipping:
		await get_tree().process_frame
	tw.kill()


func _walk(who: AnimatedSprite2D, to_x: float) -> void:
	if _skipping:
		return
	var d := signf(to_x - who.position.x)
	who.flip_h = d < 0.0
	who.play("run" if who == _ren else "walk")
	while (to_x - who.position.x) * d > 0.0 and not _skipping:
		who.position.x += d * WALK * get_process_delta_time()
		await get_tree().process_frame
	who.position.x = to_x
	who.play("idle")


func _talk(lines: Array) -> void:
	if not _skipping:
		await _box.run(lines)


func _narrate(line: String, hold: float) -> void:
	if _skipping:
		return
	_text.text = line
	await _fade(_text, "modulate:a", 1.0, 0.5)
	await _wait(hold)
	await _fade(_text, "modulate:a", 0.0, 0.4)


func _sfx(path: String, db: float, pitch := 1.0) -> void:
	if not _skipping:
		SoundManager.play(path, db, pitch)


func _rain_to(db: float, seconds: float) -> void:
	create_tween().tween_property(_rain, "volume_db", db, seconds)


## From here on he's light, like his own echoes were.
func _become_echo(alpha: float) -> void:
	_ren.material = _ren_mat
	_ren_mat.set_shader_parameter("tint", Color(ECHO_BLUE, alpha))


func _glitch(amount: float) -> void:
	_ren_mat.set_shader_parameter("glitch", amount)


func _ren_at(x: float, facing: int) -> void:
	_ren.position.x = x
	_ren.flip_h = facing < 0
	_ren.play("idle")


## A small line over someone's head, no box: gone before it's finished.
func _say_over(who: Node2D, line: String) -> Label:
	var l := Label.new()
	l.text = line
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", 32)
	l.add_theme_color_override("font_color", ECHO_BLUE)
	l.scale = Vector2.ONE / ZOOM
	l.size = Vector2(480, 40)
	l.position = who.position + Vector2(-60, -27)
	l.modulate.a = who.material.get_shader_parameter("tint").a + 0.3
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	l.material = m
	_room.add_child(l)
	return l


## A tap or click anywhere ends the credits (keys are in _process).
func _input(event: InputEvent) -> void:
	if state == "credits" and (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed:
		_advance = true


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("pause"):
		if which == "freed" and state == "playing" and not _skipping:
			_skip()
		elif state in ["card", "credits"]:
			_advance = true
	elif Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("interact") \
			or Input.is_action_just_pressed("ui_accept"):
		_advance = true


func _skip() -> void:
	_skipping = true
	_black.color.a = 1.0
	_flash.color.a = 0.0
	_text.modulate.a = 0.0
	_rain_to(-80.0, 1.0)
	_box.cancel()


# ─────────────────────────────────────────────────────────────── building it
func _build_overlay() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_black = _full_rect(Color.BLACK)
	layer.add_child(_black)
	_text = Label.new()
	_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text.add_theme_font_override("font", FONT)
	_text.add_theme_font_size_override("font_size", 30)
	_text.add_theme_color_override("font_color", Color(0.86, 0.86, 0.9))
	_text.modulate.a = 0.0
	layer.add_child(_text)
	_flash = _full_rect(Color(1, 1, 1, 0))
	layer.add_child(_flash)
	_box = DialogueBox.new()
	_box.speakers[HERO] = {"color": Color(0.55, 0.8, 1.0), "pitch": 1.25}
	_box.speakers[MOM] = {"color": Color(0.95, 0.7, 0.78), "pitch": 1.05}
	add_child(_box)
	if which == "left":
		return   # nothing on the screen but black
	if TouchControls.enabled:
		var skip := MenuStyle.button("Skip >")
		skip.custom_minimum_size = Vector2(120, 44)
		skip.focus_mode = Control.FOCUS_NONE
		skip.modulate.a = 0.7
		skip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		skip.offset_left = -136
		skip.offset_top = 12
		skip.pressed.connect(func(): if state == "playing" and not _skipping: _skip())
		layer.add_child(skip)
		_hint = skip
	else:
		var l := MenuStyle.label("Esc - skip", 18, Color(1, 1, 1, 0.35))
		l.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		l.offset_left = -150
		l.offset_top = 16
		layer.add_child(l)
		_hint = l


func _full_rect(color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _build_room() -> void:
	var dark := CanvasModulate.new()
	dark.color = Color(0.36, 0.38, 0.52)
	add_child(dark)
	_room = Room.new()
	_room.scale = Vector2(ZOOM, ZOOM)
	_room.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_room)

	_prop(PROPS + "brown_static_door.png", Vector2(DOOR_X, FLOOR))
	_prop(PROPS + "white_static_drapery.png", Vector2(WINDOW.get_center().x, WINDOW.end.y + 4), Vector2(1.5, 1.2))
	_prop(PROPS + "brown_static_wardrobe_00.png", Vector2(196, FLOOR))
	_prop(PROPS + "brown_static_table_01.png", Vector2(TABLE_X, FLOOR))
	_prop(PROPS + "gray_static_couch.png", Vector2(COUCH_X, FLOOR))
	_prop(PACK + "Props/static props/vase_with_plant_00.png", Vector2(266, FLOOR))
	_prop(PACK + "Props/static props/wall_painting_01_static.png", Vector2(COUCH_X + 10.0, 68))

	_mom = AnimatedSprite2D.new()
	_mom.sprite_frames = _frames({"idle": [MOM_SHEET, [0, 0, 0, 1], 3.0],
		"walk": [MOM_SHEET, [2, 3, 4, 5], 7.0], "sit": [MOM_SHEET, [6], 1.0]}, Vector2(16, 20))
	_mom.offset = Vector2(0, -10)
	_mom.position = Vector2(COUCH_X, FLOOR)
	_mom.flip_h = true
	_mom.play("sit")
	_room.add_child(_mom)

	_ren = AnimatedSprite2D.new()
	_ren.sprite_frames = _frames({
		"idle": [load(HERO_DIR + "herochar_idle_anim_strip_4.png"), [0, 1, 2, 3], 6.0],
		"run": [load(HERO_DIR + "herochar_run_anim_strip_6.png"), [0, 1, 2, 3, 4, 5], 9.0]}, Vector2(16, 16))
	_ren.offset = Vector2(0, -8)
	_ren.position = Vector2(DOOR_X + 14.0, FLOOR)
	_ren_mat = ShaderMaterial.new()
	_ren_mat.shader = Shader.new()
	_ren_mat.shader.code = Stranger.SHADER
	_room.add_child(_ren)
	_ren.play("idle")

	_lamp = Stranger.glow_light(Color(1.0, 0.78, 0.5), 0.85, 1.0)
	_lamp.position = Vector2(206, 62)
	_room.add_child(_lamp)
	_candle = Stranger.glow_light(Color(1.0, 0.62, 0.3), 0.42, 0.95)
	_candle.position = Vector2(TABLE_X + 4, FLOOR - 20)
	_room.add_child(_candle)
	var moon := Stranger.glow_light(Color(0.45, 0.6, 1.0), 0.45, 0.5)
	moon.position = WINDOW.get_center()
	_room.add_child(moon)
	_beam = Stranger.glow_light(Color(1.0, 0.95, 0.78), 0.8, 0.0)
	_beam.hide()
	_room.add_child(_beam)
	_room.lamp = _lamp

	_rain = AudioStreamPlayer.new()
	var wav := (load(SFX_RAIN) as AudioStreamWAV).duplicate() as AudioStreamWAV
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = int(wav.get_length() * wav.mix_rate)
	_rain.stream = wav
	_rain.volume_db = -60.0
	add_child(_rain)
	_rain.play()


## A prop standing with its foot at `foot`.
func _prop(path: String, foot: Vector2, stretch := Vector2.ONE) -> void:
	var s := Sprite2D.new()
	s.texture = load(path)
	s.scale = stretch
	s.position = foot - Vector2(0, s.texture.get_height() * stretch.y * 0.5)
	_room.add_child(s)


## {name: [strip texture, frame numbers, fps]} -> SpriteFrames
func _frames(anims: Dictionary, cell: Vector2) -> SpriteFrames:
	var sf := SpriteFrames.new()
	for anim in anims:
		sf.add_animation(anim)
		sf.set_animation_speed(anim, anims[anim][2])
		for i in anims[anim][1]:
			var tex := AtlasTexture.new()
			tex.atlas = anims[anim][0]
			tex.region = Rect2(Vector2(i * cell.x, 0), cell)
			sf.add_frame(anim, tex)
	return sf


## The living room: everything that isn't a sprite.
class Room extends Node2D:
	const WALL := Color(0.50, 0.42, 0.44)
	const STRIPE := Color(0.46, 0.385, 0.41)
	const TRIM := Color(0.36, 0.25, 0.23)
	const BOARD := Color(0.42, 0.29, 0.24)
	const SEAM := Color(0.31, 0.21, 0.18)
	const REN_SHEET := preload("res://assets/platformer_metroidvania asset pack v1.01/platformer_metroidvania asset pack v1.01/herochar sprites(new)/herochar_idle_anim_strip_4.png")

	var flame := true      # the candle under the photo
	var lamp: PointLight2D
	var _t := 0.0
	var _drops: Array = []

	func _ready() -> void:
		for i in 26:
			_drops.append(Vector3(randf() * WINDOW.size.x, randf() * WINDOW.size.y, randf_range(60, 110)))

	func _process(delta: float) -> void:
		_t += delta
		for i in _drops.size():
			var d: Vector3 = _drops[i]
			d.y += d.z * delta
			d.x -= d.z * delta * 0.15
			if d.y > WINDOW.size.y - 4 or d.x < 0:
				d = Vector3(randf() * WINDOW.size.x, 0, d.z)
			_drops[i] = d
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(0, 0, ROOM_W, FLOOR), WALL)
		for x in range(0, int(ROOM_W), 12):
			draw_rect(Rect2(x, 0, 4, FLOOR), STRIPE)
		draw_rect(Rect2(0, 0, ROOM_W, 6), TRIM)
		draw_rect(Rect2(0, FLOOR - 5, ROOM_W, 5), TRIM)
		draw_rect(Rect2(0, FLOOR, ROOM_W, 60), BOARD)
		for y in range(0, 60, 8):
			draw_rect(Rect2(0, FLOOR + y, ROOM_W, 1), SEAM)
			for x in range((y * 5) % 48, int(ROOM_W), 48):
				draw_rect(Rect2(x, FLOOR + y, 1, 8), SEAM)
		_draw_window()
		_draw_photo()
		_draw_lamp()
		_draw_candle()

	func _draw_window() -> void:
		draw_rect(WINDOW.grow(2), TRIM)
		draw_rect(WINDOW, Color(0.10, 0.13, 0.26))
		# roofs across the street
		draw_rect(Rect2(WINDOW.position + Vector2(0, 20), Vector2(14, 10)), Color(0.06, 0.07, 0.15))
		draw_rect(Rect2(WINDOW.position + Vector2(18, 16), Vector2(14, 14)), Color(0.07, 0.08, 0.17))
		draw_rect(Rect2(WINDOW.position + Vector2(23, 20), Vector2(2, 3)), Color(0.75, 0.62, 0.35))
		for d in _drops:
			draw_rect(Rect2((WINDOW.position + Vector2(d.x, d.y)).floor(), Vector2(1, 4)), Color(0.6, 0.72, 0.95, 0.65))
		draw_rect(Rect2(WINDOW.position.x + 15, WINDOW.position.y, 2, WINDOW.size.y), TRIM)
		draw_rect(Rect2(WINDOW.position.x, WINDOW.position.y + 14, WINDOW.size.x, 2), TRIM)

	## Ren's picture, with the candle burning under it.
	func _draw_photo() -> void:
		draw_rect(Rect2(PHOTO - Vector2(10, 10), Vector2(20, 20)), Color(0.2, 0.2, 0.2))
		draw_rect(Rect2(PHOTO - Vector2(9, 9), Vector2(18, 18)), Color(0.66, 0.5, 0.26))
		draw_rect(Rect2(PHOTO - Vector2(7, 7), Vector2(14, 14)), Color(0.84, 0.8, 0.68))
		draw_texture_rect_region(REN_SHEET, Rect2(PHOTO - Vector2(6, 6), Vector2(12, 13)), Rect2(2, 1, 12, 13))

	func _draw_lamp() -> void:
		draw_rect(Rect2(205, 68, 2, FLOOR - 68), Color(0.2, 0.2, 0.2))
		draw_rect(Rect2(201, FLOOR - 2, 10, 2), Color(0.2, 0.2, 0.2))
		var on: float = clampf(lamp.energy, 0.0, 1.0) if lamp else 1.0
		var shade := Color(0.5, 0.42, 0.34).lerp(Color(1.6, 1.35, 0.95), on)
		draw_polygon(PackedVector2Array([Vector2(202, 58), Vector2(210, 58), Vector2(214, 68), Vector2(198, 68)]),
			PackedColorArray([shade]))

	func _draw_candle() -> void:
		var foot := Vector2(TABLE_X + 4, FLOOR - 13)
		draw_rect(Rect2(foot - Vector2(1, 5), Vector2(3, 5)), Color(0.92, 0.88, 0.78))
		if flame:
			var sway := roundf(sin(_t * 5.0) * 0.6)
			draw_rect(Rect2(foot + Vector2(0, -8), Vector2(1, 3)), Color(3.0, 1.9, 0.7))
			draw_rect(Rect2(foot + Vector2(sway, -9), Vector2(1, 1)), Color(3.0, 1.2, 0.4))
		else:
			for i in 4:   # the last of the smoke
				draw_rect(Rect2(foot + Vector2(roundf(sin(_t * 2.0 + i)), -8 - i * 3), Vector2(1, 2)), Color(1, 1, 1, 0.22 - i * 0.05))
