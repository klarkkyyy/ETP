# secret_room_timer.gd
# Put on an Area2D that covers a secret room (collision_mask = 2, the player's layer).
# When the player walks in, a countdown starts. Leave the area before it hits zero
# or the player dies. Leaving the area cancels the countdown.
extends Area2D

## Seconds the player has to get back out.
@export var seconds: float = 12.0
## The timer turns red and pulses under this many seconds.
@export var warn_at: float = 5.0

var _left: float = 0.0
var _active: bool = false
var _player: Node = null
var _layer: CanvasLayer
var _label: Label


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	set_process(false)


func _on_body_entered(body: Node) -> void:
	if _active or not body.is_in_group("player"):
		return
	_player = body
	_active = true
	_left = seconds
	_build_hud()
	set_process(true)


func _on_body_exited(body: Node) -> void:
	if body == _player:
		_stop()


func _process(delta: float) -> void:
	if not _active:
		return
	_left -= delta
	if _label:
		_label.text = "ESCAPE  %.1f" % maxf(_left, 0.0)
		if _left <= warn_at:
			var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 90.0)
			_label.add_theme_color_override("font_color", Color(1.0, 0.25 + 0.2 * pulse, 0.2))
	if _left <= 0.0:
		var victim := _player
		_stop()
		_kill(victim)


func _stop() -> void:
	_active = false
	_player = null
	set_process(false)
	if _layer:
		_layer.queue_free()
		_layer = null
		_label = null


func _build_hud() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 100
	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_label.offset_top = 12.0
	_label.offset_left = -80.0
	_label.offset_right = 80.0
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var font_path := "res://assets/fonts/BoldPixels.ttf"
	if ResourceLoader.exists(font_path):
		_label.add_theme_font_override("font", load(font_path))
	_label.add_theme_font_size_override("font_size", 16)
	_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.6))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_label.add_theme_constant_override("outline_size", 4)
	_layer.add_child(_label)
	add_child(_layer)


# Calls obj.method(args) only if the method exists and needs no more args than given.
func _try(obj: Object, method: String, args: Array = []) -> bool:
	if obj == null or not obj.has_method(method):
		return false
	for info in obj.get_method_list():
		if info.name == method:
			var required: int = info.args.size() - info.default_args.size()
			if required > args.size():
				return false
			obj.callv(method, args.slice(0, info.args.size()))
			return true
	return false


# Kill the player using whatever your game exposes. If you tell me your player
# script / GameManager death function, replace this with the exact call.
func _kill(p: Node) -> void:
	if p and is_instance_valid(p):
		for m in ["die", "kill", "death", "game_over", "on_death"]:
			if _try(p, m):
				return
		if _try(p, "take_damage", [9999]) or _try(p, "hurt", [9999]):
			return
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		for m in ["kill_player", "player_died", "on_player_died", "respawn_player", "respawn", "die"]:
			if _try(gm, m):
				return
	push_warning("secret_room_timer: no death method found on player or GameManager; reloading scene.")
	get_tree().reload_current_scene()
