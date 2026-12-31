#pause_menu.gd (autoload "PauseMenu")
# Esc in the game: Resume, Back to last lantern (as F does), Retry level (in
# a level run, 1-9), Settings, Main menu, Quit. It only opens while playing: not over dialogue, a cutscene, the
# level-clear screen or the menus, which pause the game themselves.
# It also opens by itself when the player leaves the game: a call, another
# app, another window.
extends Node

const SettingsScreen = preload("res://MENU/settings_screen.gd")

## Dev bots that play in a window nobody is looking at set this false.
var auto_pause := true

var _layer: CanvasLayer
var _away := false   # left while it couldn't open (Ren dead): opens once it can


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause"):
		return
	if is_instance_valid(_layer):
		_close()
		get_viewport().set_input_as_handled()
	elif _can_open():
		_open()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			# deferred: nodes can't be added while a notification is going round,
			# so opening it right here paused the game with no menu on screen
			_away = auto_pause
			_pause_if_away.call_deferred()
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			set_deferred("_away", false)   # after the opening above, if both come at once


func _process(_delta: float) -> void:
	_pause_if_away()


func _pause_if_away() -> void:
	if _away and is_inside_tree() and not is_instance_valid(_layer) and _can_open():
		_open()


func _can_open() -> bool:
	var tree := get_tree()
	var scene := tree.current_scene
	if scene == null or scene.name != "game" or tree.paused or LevelClear.is_open():
		return false
	var player := tree.get_first_node_in_group("player")
	return player != null and not player.get("is_dead") and not player.get("controls_locked")


func _open() -> void:
	get_tree().paused = true
	_layer = MenuStyle.overlay(56)
	add_child(_layer)
	var panel := MenuStyle.panel()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	col.add_child(MenuStyle.label("PAUSED", 32))
	var level := Echoes.run_level()
	if level != "":
		col.add_child(MenuStyle.label(level.replace("_", " "), 18, MenuStyle.DIM))
	var resume := MenuStyle.button("Resume")
	resume.pressed.connect(_close)
	col.add_child(resume)
	if GameManager.has_checkpoint:
		var lantern := MenuStyle.button("Back to last lantern")
		lantern.pressed.connect(_back_to_lantern)
		col.add_child(lantern)
	if level != "":
		var retry := MenuStyle.button("Retry level")
		retry.pressed.connect(_retry.bind(level))
		col.add_child(retry)
	var settings := MenuStyle.button("Settings")
	settings.pressed.connect(func():
		var screen := SettingsScreen.new()
		screen.closed.connect(func(): if is_instance_valid(settings): settings.grab_focus())
		_layer.add_child(screen))
	col.add_child(settings)
	if TouchControls.enabled:
		var controls := MenuStyle.button("Controls")
		controls.pressed.connect(func():
			var screen := TouchSettingsScreen.new()
			screen.closed.connect(func(): if is_instance_valid(controls): controls.grab_focus())
			_layer.add_child(screen))
		col.add_child(controls)
	var menu := MenuStyle.button("Main menu")
	menu.pressed.connect(_to_menu)
	col.add_child(menu)
	if not OS.has_feature("mobile"):  # phones leave an app with the home/back button
		var quit := MenuStyle.button("Quit game")
		quit.pressed.connect(func(): get_tree().quit())
		col.add_child(quit)
	col.add_child(MenuStyle.label("Progress is saved at each lantern", 14, MenuStyle.DIM))
	MenuStyle.centre(_layer, panel)
	resume.grab_focus()


func _close() -> void:
	if is_instance_valid(_layer):
		_layer.queue_free()
	_layer = null
	get_tree().paused = false


## Same as pressing F: Ren respawns at the last lantern he touched.
func _back_to_lantern() -> void:
	_close()
	var player := get_tree().get_first_node_in_group("player")
	if player and not player.is_dead:
		player.die()


func _retry(level: String) -> void:
	_close()
	var node := get_tree().current_scene.get_node_or_null(NodePath(level))
	if node and node.has_method("retry"):
		node.retry()
	elif EarlyLevels.LEVELS.has(level):
		LevelClear.early.retry(level)


func _to_menu() -> void:
	_close()
	SaveManager.quit_to_menu()
