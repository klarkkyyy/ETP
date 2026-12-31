# story_intro.gd
# Opening cutscene played by "NEW GAME": the night of the accident, the fall
# into the Hollow Reach, and a voice in the dark (???). Then loads the game.
# Advance: Jump / Interact / Enter.  Skip: Esc (pause).
extends Node

const NEXT_SCENE := "res://levels/game.tscn"
const FONT := preload("res://assets/fonts/BoldPixels.ttf")

const HERO := "Ren"
const WARDEN := "???"

const MUSIC := "res://audio/bgm/opening_till_level_2.MP3"
const SFX_CRASH := "res://audio/sfx/car_crash.mp3"
const CRASH_LEAD := 0.4   # seconds into the recording before the hit
const RAIN_DB := -5.0

var _bg: ColorRect
var _flash: ColorRect
var _narration: Label
var _hint: Label
var _shake_root: Control
var _box: DialogueBox
var _skipping := false
var _done := false


func _ready() -> void:
	# both run on into the game: the rain outside the castle, the music to Level 2
	SoundManager.rain(RAIN_DB, 2.0)
	MusicManager.play(MUSIC)
	StoryDirector.reset()
	_build()
	_play()


func _build() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	_shake_root = Control.new()
	_shake_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_shake_root)

	_bg = ColorRect.new()
	_bg.color = Color.BLACK
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.offset_left = -40
	_bg.offset_top = -40
	_bg.offset_right = 40
	_bg.offset_bottom = 40
	_shake_root.add_child(_bg)

	_narration = Label.new()
	_narration.set_anchors_preset(Control.PRESET_FULL_RECT)
	_narration.offset_left = 120
	_narration.offset_right = -120
	_narration.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_narration.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_narration.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_narration.add_theme_font_override("font", FONT)
	_narration.add_theme_font_size_override("font_size", 30)
	_narration.add_theme_color_override("font_color", Color(0.86, 0.86, 0.9))
	_narration.modulate.a = 0.0
	_shake_root.add_child(_narration)

	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_flash)

	_hint = Label.new()
	_hint.text = "Esc - skip"
	_hint.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_hint.offset_left = -150
	_hint.offset_top = 16
	_hint.add_theme_font_override("font", FONT)
	_hint.add_theme_font_size_override("font_size", 18)
	_hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.35))
	layer.add_child(_hint)
	if TouchControls.enabled:
		# phones have no Esc: a Skip button instead (a tap elsewhere advances)
		_hint.hide()
		var skip := MenuStyle.button("Skip >")
		skip.custom_minimum_size = Vector2(120, 44)
		skip.focus_mode = Control.FOCUS_NONE  # so a tap-to-advance never presses it
		skip.modulate.a = 0.7
		skip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		skip.offset_left = -136
		skip.offset_top = 12
		skip.pressed.connect(func():
			_skipping = true
			_finish())
		layer.add_child(skip)

	_box = DialogueBox.new()
	_box.speakers[HERO] = {"color": Color(0.55, 0.8, 1.0), "pitch": 1.25}
	_box.speakers[WARDEN] = {"color": Color(0.95, 0.75, 0.4), "pitch": 0.7}
	add_child(_box)


# ── Script ───────────────────────────────────────────────────────────────────

func _play() -> void:
	await _wait(1.0)

	# Earth. The last night.
	await _narrate("Tuesday.  11:47 PM.")
	await _narrate("Rain again. Same street home.")
	await _narrate("I kept telling myself I'd fix things tomorrow.\nCall Mom back. Finish what I started.")
	await _narrate("Tomorrow was always the plan.")

	# Headlights.
	await _headlights()
	await _wait(2.5)

	# The fall. The voice says little: who he is, what the Reach is and what
	# the climb asks are for Ren (and the player) to find out.
	# (Storyline: the voice is the Warden, the real Ren, who has failed the
	# climb for decades. He is waking an echo of himself from this moment,
	# and that echo is the Ren we play. Every line here should read true
	# both ways; it only adds up after the reveal. He knows Ren's mom
	# because she's his own. Never say it outright.)
	await _narrate("Is this... what dying feels like?")
	await _wait(0.4)

	await _box.run([
		{"who": WARDEN, "text": "Not dying. Falling."},
		{"who": HERO, "text": "Who's there? I can't see anything."},
		{"who": WARDEN, "text": "Everyone torn from their world too early falls here. Into the Hollow Reach."},
		{"who": HERO, "text": "No... there was a truck. I have to go back. My mom..."},
		{"who": WARDEN, "text": "I know."},
		{"who": WARDEN, "text": "There is a way back. Only one. Climb."},
		{"who": HERO, "text": "Climb what? Who ARE you?"},
		{"who": WARDEN, "text": "..."},
		{"who": WARDEN, "text": "Here, your past is not gone. It follows you."},
		{"who": WARDEN, "text": "Open your eyes."},
	])

	# Hold on black after "Open your eyes." The game fades in from here.
	await _wait(1.2)
	_finish()


# ── Beats ────────────────────────────────────────────────────────────────────

func _narrate(text: String, hold: float = -1.0) -> void:
	if _skipping:
		return
	_narration.text = text
	var t := create_tween()
	t.tween_property(_narration, "modulate:a", 1.0, 0.8)
	await t.finished
	if hold < 0.0:
		await _wait_for_advance(1.2 + text.length() * 0.035)
	else:
		await _wait(hold)
	t = create_tween()
	t.tween_property(_narration, "modulate:a", 0.0, 0.6)
	await t.finished


func _headlights() -> void:
	if _skipping:
		return
	# Light swells from the dark, then the hit.
	var t := create_tween()
	t.tween_property(_flash, "color", Color(1.0, 0.95, 0.75, 0.55), 1.6).set_ease(Tween.EASE_IN)
	# started early, so the hit in it lands on the white flash
	t.parallel().tween_callback(SoundManager.play.bind(SFX_CRASH, 2.0)).set_delay(1.6 - CRASH_LEAD)
	await t.finished
	_narration.text = "!"
	_narration.add_theme_font_size_override("font_size", 64)
	_narration.modulate.a = 1.0
	_narration.add_theme_color_override("font_color", Color.BLACK)
	_flash.color = Color(1, 1, 1, 1)
	_shake(0.6, 18.0)
	await _wait(0.12)
	_narration.modulate.a = 0.0
	_narration.add_theme_font_size_override("font_size", 30)
	_narration.add_theme_color_override("font_color", Color(0.86, 0.86, 0.9))
	t = create_tween()
	t.tween_property(_flash, "color", Color(1, 1, 1, 0), 0.08)
	await t.finished


func _shake(duration: float, strength: float) -> void:
	if not Settings.screen_shake:
		return
	var t := create_tween()
	var steps := int(duration / 0.03)
	for i in steps:
		var falloff := 1.0 - float(i) / steps
		var off := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * strength * falloff
		t.tween_property(_shake_root, "position", off, 0.03)
	t.tween_property(_shake_root, "position", Vector2.ZERO, 0.03)


func _finish() -> void:
	if _done:
		return
	_done = true
	set_process(false)
	StoryDirector.arrival_pending = true
	StoryDirector.cover.color.a = 1.0
	StoryDirector.cover.show()
	Loading.go(NEXT_SCENE)


# ── Helpers ──────────────────────────────────────────────────────────────────

func _wait(seconds: float) -> void:
	if _skipping:
		return
	await get_tree().create_timer(seconds).timeout


## Waits until the player presses advance, or `auto` seconds pass.
var _advance_pressed := false

func _wait_for_advance(auto: float) -> void:
	_advance_pressed = false
	var elapsed := 0.0
	while not _advance_pressed and elapsed < auto and not _skipping:
		await get_tree().process_frame
		elapsed += get_process_delta_time()


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("pause"):
		_skipping = true
		_finish()
	elif Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("ui_accept"):
		_advance_pressed = true
