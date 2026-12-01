#loading_screen.gd (autoload "Loading")
# Scene changes that take a while (the menu into game.tscn, which holds every
# level, is several seconds on a phone) go through `Loading.go(path)` instead
# of change_scene_to_file. It puts up a screen with Ren running, a progress
# bar and a tip, loads the scene on a thread, then swaps to it. The bar is
# the whole wait, not just the file: reading it fills the first 60%, building
# the scene freezes the screen for a moment ("Building the Reach..."), and for
# game.tscn the rest fills while LevelCuller lets every level settle (their
# first, slow frames). Only then, at 100%, does it fade out, over
# StoryDirector.cover (black by then, so whatever the caller fades from there
# looks the same as before).
extends CanvasLayer

const FONT = preload("res://assets/fonts/BoldPixels.ttf")
const RUN_SHEET = preload("res://assets/platformer_metroidvania asset pack v1.01/platformer_metroidvania asset pack v1.01/herochar sprites(new)/herochar_run_anim_strip_6.png")
const RUN_FRAMES := 6
const RUN_FPS := 10.0
## Shown at least this long, so a quick load doesn't just flicker.
const MIN_TIME := 0.6
## Frames to stay up after the swap, while the new scene's first frames run.
const HOLD_FRAMES := 12
const GAME := "res://levels/game.tscn"
const FILE_SHARE := 60.0   # % of the bar for reading the file; the rest is building and settling
## Longest it waits for the levels to settle before giving up and showing the game.
const SETTLE_TIMEOUT := 12.0

const TIPS := [
	"An echo copies what you did. Plan the run, then let your past do the work.",
	"Rest at a lantern and the Reach remembers you there.",
	"Echoes are solid: stand on them, push them, let them take a spear for you.",
	"Out of echoes? Clearing them gives every slot back.",
	"A pressure pad doesn't care whose foot is on it. Neither does a lever.",
	"Wall jumps don't give your double jump back. Save it.",
	"Fewer echoes used means more stars at the end of a level.",
	"Watch a trap through one full cycle before you run.",
]

var _busy := false
var _path := ""
var _shown_for := 0.0
var _frame := 0.0
var _root: Control
var _bar: ProgressBar
var _ren: TextureRect
var _ren_tex: AtlasTexture
var _tip: Label
var _title: Label


func _ready() -> void:
	layer = 46  # over StoryDirector.cover (45), under the dialogue box (50)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.hide()
	set_process(false)


## Shows the loading screen and changes to `path` once it has loaded.
func go(path: String) -> void:
	if _busy:
		return
	_busy = true
	_path = path
	_shown_for = 0.0
	_bar.value = 0.0
	_title.text = "Loading..."
	_tip.text = TIPS[randi() % TIPS.size()]
	_root.modulate.a = 1.0
	_root.show()
	# No sub-threads: they read game.tscn faster but sometimes left a level's
	# TileSet without its collision, so Ren dropped through the floor into the
	# void (level select starts on mobile, 2026-12-01).
	if ResourceLoader.load_threaded_request(path, "", false) != OK:
		_finish(load(path))   # no thread: load the usual way
		return
	set_process(true)


func is_loading() -> bool:
	return _busy


func _process(delta: float) -> void:
	_shown_for += delta
	_animate(delta)
	var progress := []
	var status := ResourceLoader.load_threaded_get_status(_path, progress)
	if not progress.is_empty():
		_bar.value = maxf(_bar.value, progress[0] * FILE_SHARE)
	match status:
		ResourceLoader.THREAD_LOAD_LOADED:
			if _shown_for >= MIN_TIME:
				set_process(false)
				_finish(ResourceLoader.load_threaded_get(_path))
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			set_process(false)
			push_error("Loading: couldn't load %s" % _path)
			_finish(load(_path))


func _animate(delta: float) -> void:
	_frame = fmod(_frame + delta * RUN_FPS, RUN_FRAMES)
	_ren_tex.region.position.x = floorf(_frame) * 16.0


func _finish(scene: PackedScene) -> void:
	var tree := get_tree()
	# building the scene stalls the screen: say so, and draw it before it does
	_bar.value = FILE_SHARE
	_title.text = "Building the Reach..."
	await tree.process_frame
	await tree.process_frame
	if scene:
		tree.change_scene_to_packed(scene)
	for i in HOLD_FRAMES:
		await tree.process_frame
		_animate(get_process_delta_time())
		_bar.value = lerpf(FILE_SHARE, FILE_SHARE + 10.0, (i + 1.0) / HOLD_FRAMES)
	if _path == GAME:
		# every level runs its first frames before the far ones are paused
		# (LevelCuller): the slow part on phones. Fill the rest meanwhile.
		var waited := 0.0
		while LevelCuller.settle_progress() < 1.0 and waited < SETTLE_TIMEOUT:
			await tree.process_frame
			var d := get_process_delta_time()
			waited += d
			_animate(d)
			_bar.value = maxf(_bar.value, FILE_SHARE + 10.0 + (100.0 - FILE_SHARE - 10.0) * LevelCuller.settle_progress())
	_bar.value = 100.0
	await tree.process_frame
	var fade := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	await fade.tween_property(_root, "modulate:a", 0.0, 0.25).finished
	_root.hide()
	_busy = false


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP  # no taps through to the menu
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = Color(0.043, 0.02, 0.031)  # the app icon's dark
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)

	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 14)
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(col)

	_ren_tex = AtlasTexture.new()
	_ren_tex.atlas = RUN_SHEET
	_ren_tex.region = Rect2(0, 0, 16, 16)
	_ren = TextureRect.new()
	_ren.texture = _ren_tex
	_ren.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ren.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_ren.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ren.custom_minimum_size = Vector2(80, 80)
	_ren.modulate = Color(0.75, 0.95, 1.0)
	col.add_child(_ren)

	_title = MenuStyle.label("Loading...", 28)
	col.add_child(_title)

	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(360, 10)
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.12)
	track.set_corner_radius_all(4)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(MenuStyle.ACCENT, 0.85)
	fill.set_corner_radius_all(4)
	_bar.add_theme_stylebox_override("background", track)
	_bar.add_theme_stylebox_override("fill", fill)
	col.add_child(_bar)

	_tip = MenuStyle.label("", 18, MenuStyle.DIM)
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip.custom_minimum_size = Vector2(560, 0)
	_tip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_tip)
