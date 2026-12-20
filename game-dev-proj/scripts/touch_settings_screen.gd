#touch_settings_screen.gd
# The phone "Controls" screen, opened from the main menu and the pause menu
# (only where TouchControls is on): arrows, a floating stick or a fixed stick
# for moving, button size, button opacity, echo icon size, "Edit layout" (drag the buttons around, see
# TouchControls.begin_edit) and a reset. The buttons themselves show behind
# the panel the whole time, so every change can be seen right away.
# Back / Esc / the phone's back button closes it.
class_name TouchSettingsScreen
extends CanvasLayer

signal closed

var _panel: Control
var _dim: ColorRect
var _size_slider: HSlider
var _size_label: Label
var _opacity_slider: HSlider
var _opacity_label: Label
var _arrows: Button
var _stick: Button
var _fixed: Button
var _echo_slider: HSlider
var _echo_label: Label
var _back: Button


func _ready() -> void:
	layer = 58  # over the pause menu (56), under the previewed buttons (60)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, 0.6)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_dim)

	var panel := MenuStyle.panel()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	col.add_child(MenuStyle.label("CONTROLS", 30))

	# movement style
	col.add_child(MenuStyle.label("Movement", 18, MenuStyle.DIM))
	var styles := HBoxContainer.new()
	styles.alignment = BoxContainer.ALIGNMENT_CENTER
	styles.add_theme_constant_override("separation", 10)
	var group := ButtonGroup.new()
	_arrows = _toggle("Arrows", group)
	_stick = _toggle("Floating stick", group)
	_fixed = _toggle("Fixed stick", group)
	_arrows.pressed.connect(func(): TouchControls.set_move_style(TouchControls.MOVE_ARROWS))
	_stick.pressed.connect(func(): TouchControls.set_move_style(TouchControls.MOVE_STICK))
	_fixed.pressed.connect(func(): TouchControls.set_move_style(TouchControls.MOVE_FIXED))
	styles.add_child(_arrows)
	styles.add_child(_stick)
	styles.add_child(_fixed)
	col.add_child(styles)

	# size and opacity
	var size_row := MenuStyle.slider_row("Button size", TouchControls.SIZE_RANGE)
	_size_slider = size_row[0]
	_size_label = size_row[1]
	col.add_child(size_row[2])
	var opacity_row := MenuStyle.slider_row("Opacity", TouchControls.OPACITY_RANGE)
	_opacity_slider = opacity_row[0]
	_opacity_label = opacity_row[1]
	col.add_child(opacity_row[2])
	# the echo icons top left are the record buttons on touch
	var echo_row := MenuStyle.slider_row("Echo icons", TouchControls.ECHO_SIZE_RANGE)
	_echo_slider = echo_row[0]
	_echo_label = echo_row[1]
	col.add_child(echo_row[2])
	_echo_slider.value_changed.connect(func(v):
		TouchControls.set_echo_size(v / 100.0)
		_echo_label.text = "%d%%" % v)
	_size_slider.value_changed.connect(func(v):
		TouchControls.set_button_size(v / 100.0)
		_size_label.text = "%d%%" % v)
	_opacity_slider.value_changed.connect(func(v):
		TouchControls.set_opacity(v / 100.0)
		_opacity_label.text = "%d%%" % v)

	var edit := MenuStyle.button("Edit layout")
	edit.pressed.connect(_edit_layout)
	col.add_child(edit)
	var reset := MenuStyle.button("Reset to default")
	reset.pressed.connect(func():
		TouchControls.reset_layout()
		_refresh())
	col.add_child(reset)
	_back = MenuStyle.button("Back")
	_back.pressed.connect(close)
	col.add_child(_back)

	_panel = CenterContainer.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(panel)
	add_child(_panel)
	_refresh()
	TouchControls.set_preview(true)
	_back.grab_focus()


func _toggle(text: String, group: ButtonGroup) -> Button:
	var b := MenuStyle.button(text)
	b.custom_minimum_size = Vector2(150, 40)
	b.toggle_mode = true
	b.button_group = group
	# the chosen one stays lit
	b.add_theme_stylebox_override("pressed", b.get_theme_stylebox("focus").duplicate())
	b.add_theme_color_override("font_pressed_color", MenuStyle.ACCENT)
	return b


func _refresh() -> void:
	_size_slider.set_value_no_signal(roundf(TouchControls.button_size * 100))
	_size_label.text = "%d%%" % _size_slider.value
	_opacity_slider.set_value_no_signal(roundf(TouchControls.opacity * 100))
	_opacity_label.text = "%d%%" % _opacity_slider.value
	_echo_slider.set_value_no_signal(roundf(TouchControls.echo_size * 100))
	_echo_label.text = "%d%%" % _echo_slider.value
	match TouchControls.move_style:
		TouchControls.MOVE_STICK: _stick.button_pressed = true
		TouchControls.MOVE_FIXED: _fixed.button_pressed = true
		_: _arrows.button_pressed = true


func _edit_layout() -> void:
	_panel.hide()
	_dim.hide()
	TouchControls.begin_edit(func():
		_panel.show()
		_dim.show()
		_back.grab_focus())


func close() -> void:
	if TouchControls.is_editing():
		TouchControls.end_edit()
	TouchControls.set_preview(false)
	closed.emit()
	queue_free()


## Also when freed along with the pause menu.
func _exit_tree() -> void:
	if TouchControls.is_editing():
		TouchControls.end_edit()
	TouchControls.set_preview(false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		if TouchControls.is_editing():
			TouchControls.end_edit()
		else:
			close()
		get_viewport().set_input_as_handled()
