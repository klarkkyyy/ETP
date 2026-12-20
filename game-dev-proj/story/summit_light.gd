#summit_light.gd
# Level 16 "First Light": the way out at the top of the spire, a column of
# morning light standing on the summit. While the race is on it is only a
# glimmer; once Ren has won it opens (`open()`, from first_light_race.gd),
# and walking into it is the end of the game. No button: he just walks in.
extends Node2D

const Stranger := preload("res://story/stranger.gd")
const WARM := Color(1.0, 0.9, 0.68)
const HEIGHT := 120.0
const WIDTH := 22.0

var _open := 0.0
var _t := 0.0
var _glow: PointLight2D
var _motes: Array = []


func _ready() -> void:
	z_index = 4
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = add
	_glow = Stranger.glow_light(WARM, 0.6, 0.35)
	_glow.position = Vector2(0, -40)
	add_child(_glow)
	for i in 14:
		_motes.append(Vector3(randf_range(-WIDTH / 2, WIDTH / 2), randf_range(0, HEIGHT), randf_range(12, 30)))


func open() -> void:
	var tw := create_tween().set_trans(Tween.TRANS_SINE)
	tw.tween_property(self, "_open", 1.0, 2.0)
	tw.parallel().tween_property(_glow, "energy", 1.1, 2.0)
	tw.parallel().tween_property(_glow, "texture_scale", 1.4, 2.0)


## The secret ending: nobody went through.
func shut() -> void:
	var tw := create_tween().set_trans(Tween.TRANS_SINE)
	tw.tween_property(self, "_open", 0.0, 1.6)
	tw.parallel().tween_property(self, "modulate:a", 0.0, 2.2)
	tw.parallel().tween_property(_glow, "energy", 0.0, 2.0)


func _process(delta: float) -> void:
	_t += delta
	for i in _motes.size():
		var m: Vector3 = _motes[i]
		m.y += m.z * delta * (0.4 + _open)
		if m.y > HEIGHT:
			m = Vector3(randf_range(-WIDTH / 2, WIDTH / 2), 0, randf_range(12, 30))
		_motes[i] = m
	queue_redraw()


func _draw() -> void:
	var a := 0.18 + 0.5 * _open
	var w := WIDTH * (0.5 + 0.5 * _open) * (1.0 + 0.04 * sin(_t * 2.0))
	# the column: brightest in the middle, fading up into the sky
	for k in 6:
		var f := 1.0 - k / 6.0
		var ww := w * (0.35 + k * 0.13)
		draw_polygon(PackedVector2Array([Vector2(-ww / 2, 8), Vector2(ww / 2, 8),
			Vector2(ww * 0.7, -HEIGHT), Vector2(-ww * 0.7, -HEIGHT)]),
			PackedColorArray([Color(WARM, a * 0.35 * f), Color(WARM, a * 0.35 * f), Color(WARM, 0), Color(WARM, 0)]))
	# its foot: a bright line where it meets the stone
	draw_rect(Rect2(-w * 0.6, 6, w * 1.2, 2), Color(1, 1, 0.9, 0.4 + 0.5 * _open))
	for m in _motes:
		var mv: Vector3 = m
		var fade := 1.0 - mv.y / HEIGHT
		draw_rect(Rect2(mv.x * (0.5 + 0.5 * _open), 8 - mv.y, 1, 1), Color(1, 1, 0.9, fade * a * 1.4))
