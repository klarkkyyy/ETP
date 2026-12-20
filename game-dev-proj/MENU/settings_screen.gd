#settings_screen.gd
# Music and sound volume and the screen shake switch (scripts/settings.gd),
# opened from the main menu and the pause menu. Changes are heard right away
# and saved as it closes. Back / Esc / the phone's back button closes it.
extends CanvasLayer

signal closed

const RANGE := Vector2(0.0, 1.0)

var _shake: Button


func _ready() -> void:
	layer = 58   # over the pause menu (56)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var panel := MenuStyle.panel()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	col.add_child(MenuStyle.label("SETTINGS", 30))

	var music := _volume(col, "Music", Settings.music, Settings.set_music)
	_volume(col, "Sounds", Settings.sfx, func(v: float):
		Settings.set_sfx(v)
		SoundManager.play_ui(SoundManager.SFX_UI_MOVE, -9.0))   # to hear how loud that is

	_shake = MenuStyle.button("")
	_shake.pressed.connect(func():
		Settings.set_screen_shake(not Settings.screen_shake)
		_name_shake())
	col.add_child(_shake)
	_name_shake()

	var back := MenuStyle.button("Back")
	back.pressed.connect(close)
	col.add_child(back)
	MenuStyle.centre(self, panel)
	# up/down stays on this screen instead of reaching the menu behind it
	music.focus_neighbor_top = music.get_path_to(back)
	back.focus_neighbor_bottom = back.get_path_to(music)
	for side in ["focus_neighbor_left", "focus_neighbor_right"]:
		back.set(side, NodePath("."))
		_shake.set(side, NodePath("."))
	back.grab_focus()


func _volume(col: VBoxContainer, title: String, value: float, changed: Callable) -> HSlider:
	var parts := MenuStyle.slider_row(title, RANGE)
	var slider: HSlider = parts[0]
	var shown: Label = parts[1]
	slider.value = roundf(value * 100.0)
	shown.text = "%d%%" % slider.value
	slider.value_changed.connect(func(v: float):
		shown.text = "%d%%" % v
		changed.call(v / 100.0))
	col.add_child(parts[2])
	return slider


func _name_shake() -> void:
	_shake.text = "Screen shake: %s" % ("On" if Settings.screen_shake else "Off")


func close() -> void:
	closed.emit()
	queue_free()


## Also when freed along with the pause menu.
func _exit_tree() -> void:
	Settings.save()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
