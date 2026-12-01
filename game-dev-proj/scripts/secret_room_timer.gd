# secret_room_timer.gd
# Put on an Area2D that covers a secret room (collision_mask = 2, the player's layer).
# When the player walks in, a countdown starts. Leave the area before it hits zero
# or the player dies. Leaving the area cancels the countdown.
extends Area2D

signal escaped
signal expired

## Seconds the player has to get back out.
@export var seconds: float = 40.0
## The HUD turns red and the screen pulses under this many seconds.
@export var warn_at: float = 10.0
@export var title: String = "ESCAPE"

const SPIKE_SCENE := "res://scenes/spike.tscn"
const FONT_PATH := "res://assets/fonts/BoldPixels.ttf"
const DEATH_METHODS := ["die", "kill", "death", "game_over", "on_death", "on_player_died"]
const MANAGER_METHODS := ["kill_player", "player_died", "on_player_died", "respawn_player", "respawn", "die"]

var _left: float = 0.0
var _active: bool = false
var _player: Node2D = null
var _layer: CanvasLayer
var _label: Label
var _bar_fill: ColorRect
var _flash: ColorRect

const BAR_W := 160.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	set_process(false)


func _on_body_entered(body: Node) -> void:
	if _active or not body.is_in_group("player"):
		return
	_player = body as Node2D
	_active = true
	_left = seconds
	_build_hud()
	set_process(true)


func _on_body_exited(body: Node) -> void:
	if _active and body == _player:
		_stop()
		escaped.emit()


func _process(delta: float) -> void:
	if not _active:
		return
	_left -= delta
	var frac := clampf(_left / seconds, 0.0, 1.0)
	if _label:
		_label.text = "%s  %.1f" % [title, maxf(_left, 0.0)]
	if _bar_fill:
		_bar_fill.size.x = BAR_W * frac
		_bar_fill.color = Color(0.25, 0.85, 0.35).lerp(Color(1.0, 0.2, 0.15), 1.0 - frac)
	if _left <= warn_at:
		var urgency := 1.0 - clampf(_left / warn_at, 0.0, 1.0)
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / lerpf(110.0, 45.0, urgency))
		if _label:
			_label.add_theme_color_override("font_color", Color(1.0, 0.3 + 0.25 * pulse, 0.2))
		if _flash:
			_flash.color = Color(0.9, 0.0, 0.0, (0.04 + 0.12 * urgency) * pulse)
	if _left <= 0.0:
		var victim := _player
		_stop()
		expired.emit()
		_kill(victim)


func _stop() -> void:
	_active = false
	_player = null
	set_process(false)
	if _layer:
		_layer.queue_free()
		_layer = null
		_label = null
		_bar_fill = null
		_flash = null


func _build_hud() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 100
	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.color = Color(0, 0, 0, 0)
	_layer.add_child(_flash)
	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_label.offset_top = 10.0
	_label.offset_left = -90.0
	_label.offset_right = 90.0
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if ResourceLoader.exists(FONT_PATH):
		_label.add_theme_font_override("font", load(FONT_PATH))
	_label.add_theme_font_size_override("font_size", 16)
	_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.6))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_label.add_theme_constant_override("outline_size", 4)
	_layer.add_child(_label)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_CENTER_TOP)
	bg.offset_left = -BAR_W / 2.0 - 2.0
	bg.offset_right = BAR_W / 2.0 + 2.0
	bg.offset_top = 32.0
	bg.offset_bottom = 40.0
	bg.color = Color(0, 0, 0, 0.7)
	_layer.add_child(bg)
	_bar_fill = ColorRect.new()
	_bar_fill.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_bar_fill.offset_left = -BAR_W / 2.0
	_bar_fill.offset_top = 34.0
	_bar_fill.offset_bottom = 38.0
	_bar_fill.size.x = BAR_W
	_bar_fill.color = Color(0.25, 0.85, 0.35)
	_layer.add_child(_bar_fill)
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


# Kill the player the way the game itself would. Order:
#  1. a death method on the player, 2. one on GameManager,
#  3. drop the game's own spike scene on the player (its normal death/respawn runs),
#  4. last resort: reload the scene.
# If you tell me your player script / GameManager death function, replace this with the exact call.
func _kill(p: Node2D) -> void:
	if p == null or not is_instance_valid(p):
		return
	for m in DEATH_METHODS:
		if _try(p, m):
			return
	if _try(p, "take_damage", [9999]) or _try(p, "hurt", [9999]):
		return
	var gm := get_node_or_null("/root/GameManager")
	if gm:
		for m in MANAGER_METHODS:
			if _try(gm, m):
				return
	if ResourceLoader.exists(SPIKE_SCENE):
		_spike_kill(p)
		return
	push_warning("secret_room_timer: no death method found; reloading scene.")
	get_tree().reload_current_scene()


func _spike_kill(p: Node2D) -> void:
	var scene := load(SPIKE_SCENE) as PackedScene
	var host := get_tree().current_scene
	var origin := p.global_position
	for i in 10:
		if not is_instance_valid(p) or p.global_position.distance_to(origin) > 200.0:
			return            # the player died and respawned somewhere else
		for dy in [0.0, -12.0, -24.0]:
			var s := scene.instantiate() as Node2D
			host.add_child(s)
			s.global_position = p.global_position + Vector2(0.0, dy)
			get_tree().create_timer(0.35).timeout.connect(s.queue_free)
		await get_tree().create_timer(0.25).timeout
