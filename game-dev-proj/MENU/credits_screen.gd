#credits_screen.gd
# The main menu's Credits button opens this: who made what (scripts/credits.gd)
# and the engine's licence, in a scrolling list. Up/down or a drag scrolls,
# Esc closes.
extends CanvasLayer

const Credits := preload("res://scripts/credits.gd")
const WIDTH := 640.0
const SCROLL_SPEED := 420.0   # px per second with up/down held

signal closed

var _scroll: ScrollContainer
var _at := 0.0


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var panel := MenuStyle.panel()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	col.add_child(MenuStyle.label("CREDITS", 32))

	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(WIDTH + 24, 400)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	var list := Credits.column()
	list.custom_minimum_size.x = WIDTH
	var gap := Control.new()
	gap.custom_minimum_size.y = 24
	list.add_child(gap)
	var notice := MenuStyle.label(Credits.engine_notice(), 12, Color(0.48, 0.48, 0.55))
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.custom_minimum_size.x = WIDTH
	list.add_child(notice)
	_scroll.add_child(list)

	var back := MenuStyle.button("Back")
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(close)
	col.add_child(back)
	# up/down scrolls here: keep the focus from wandering to the menu behind
	for side in ["focus_neighbor_top", "focus_neighbor_bottom", "focus_neighbor_left", "focus_neighbor_right", "focus_next", "focus_previous"]:
		back.set(side, NodePath("."))
	MenuStyle.centre(self, panel)
	back.grab_focus()


func _process(delta: float) -> void:
	var dir := Input.get_axis("ui_up", "ui_down")
	if dir == 0.0:
		_at = _scroll.scroll_vertical   # wherever the wheel or a drag left it
		return
	var bar := _scroll.get_v_scroll_bar()
	_at = clampf(_at + dir * SCROLL_SPEED * delta, 0.0, bar.max_value - bar.page)
	_scroll.scroll_vertical = int(_at)


func close() -> void:
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
