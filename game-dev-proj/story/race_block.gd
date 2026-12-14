#race_block.gd
# Level 16 "First Light": one of Ren's three ways of holding the Warden up.
# Its trigger (a pressure pad or a lever beside it) drops it into the
# Warden's lane: a portcullis into the gutter, the big bell onto the beam, the
# bridge's middle out from under him. If he hasn't got there yet he stops in
# front of it for `hold` seconds (story/first_light_race.gd asks `blocks()`),
# then the Reach puts it back. Each one works once a race; a rewind to before
# it (a retry from an earlier lantern) arms it again.
# It is never in Ren's way: it has no collision, and the portcullis and the
# bridge are only drawn while they matter.
extends Node2D

enum Style { PORTCULLIS, BELL, BRIDGE }

@export var style: Style = Style.PORTCULLIS
@export var size: Vector2 = Vector2(16, 32)
## The pad or lever that drops it.
@export var trigger: NodePath
## The Warden's frame where he'd stop for it (first_light_race.gd's marks).
@export var mark: String = ""
@export var hold: float = 2.5
## Starts dropped (the start gate: first_light_race.gd lifts it at the bell).
@export var start_down: bool = false

const IRON := Color(0.16, 0.15, 0.2)
const IRON_EDGE := Color(0.55, 0.47, 0.36)
const BRONZE := Color(0.55, 0.38, 0.2)
const BRONZE_LIGHT := Color(0.95, 0.75, 0.42)
const STONE := Color(0.5, 0.47, 0.58)
const STONE_EDGE := Color(1.0, 0.82, 0.5)
const SFX_DROP := "res://audio/sfx/stone_door_close.mp3"
const SFX_BELL := "res://audio/sfx/chime.wav"
const SFX_BACK := "res://audio/sfx/stone_door.mp3"

signal dropped

var armed := true          # can still hold him up this race
var used := false          # did hold him up (for "Saboteur")
var _down := 0.0           # 0 = out of the way .. 1 = in his lane
var _swing := 0.0          # the bell's angle
var _tween: Tween


func _ready() -> void:
	if start_down:
		armed = false
		_down = 1.0
	else:
		add_to_group("race_block")
	var t := get_node_or_null(trigger)
	if t:
		if t.has_signal("pad_activated"):
			t.pad_activated.connect(_on_trigger)
		if t.has_signal("pad_deactivated") and t.is_in_group("lever"):
			t.pad_deactivated.connect(_on_trigger)   # a lever counts either way it's thrown
	queue_redraw()


func _on_trigger() -> void:
	if not armed:
		return
	armed = false
	dropped.emit()
	_drop()


func _drop() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	match style:
		Style.BELL:
			SoundManager.play(SFX_BELL, -2)
			_tween.tween_method(_set_swing, 0.0, 1.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_:
			SoundManager.play(SFX_DROP, -4)
			_tween.tween_method(_set_down, _down, 1.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## Puts it back where it was (after holding him up, or on a rewind).
func lift(quick := false) -> void:
	if _tween:
		_tween.kill()
	if quick:
		_set_down(0.0)
		_set_swing(0.0)
		return
	_tween = create_tween()
	if style == Style.BELL:
		_tween.tween_method(_set_swing, _swing, 0.0, 0.9).set_trans(Tween.TRANS_SINE)
	else:
		SoundManager.play(SFX_BACK, -10)
		_tween.tween_method(_set_down, _down, 0.0, 0.7).set_trans(Tween.TRANS_SINE)


## A rewind to the Warden's frame `frame`: armed again if that's before him
## getting here.
func rewind(frame: int, mark_frame: int) -> void:
	if frame < mark_frame:
		armed = true
		used = false
		lift(true)


func is_down() -> bool:
	return not armed


func _set_down(v: float) -> void:
	_down = v
	queue_redraw()


func _set_swing(v: float) -> void:
	_swing = v
	queue_redraw()


func _draw() -> void:
	match style:
		Style.PORTCULLIS:
			_draw_portcullis()
		Style.BELL:
			_draw_bell()
		Style.BRIDGE:
			_draw_bridge()


## Iron bars, dropping from the ridge into the gutter.
func _draw_portcullis() -> void:
	if _down <= 0.0:
		return
	var h := size.y * _down
	var top := 0.0
	for i in range(int(size.x / 4) + 1):
		var x := minf(i * 4.0, size.x - 2)
		draw_rect(Rect2(x, top, 2, h), IRON)
		draw_rect(Rect2(x, top, 1, h), IRON_EDGE)
	for k in range(1, int(h / 10) + 1):
		draw_rect(Rect2(0, top + h - k * 10 + 2, size.x, 2), IRON)
	# the spikes on its foot
	for i in range(int(size.x / 4) + 1):
		var x := minf(i * 4.0, size.x - 2) + 1
		draw_colored_polygon(PackedVector2Array([Vector2(x - 2, h), Vector2(x + 2, h), Vector2(x, h + 3)]), IRON_EDGE)


## The big bell: hangs high over the beam, and swings down onto it.
func _draw_bell() -> void:
	var pivot := Vector2(size.x / 2, -size.y * 0.9)
	var angle := lerpf(-1.1, 0.0, _swing)
	var rest := pivot + Vector2(0, size.y * 0.9 + size.y * 0.5).rotated(angle)
	draw_line(pivot, rest - Vector2(0, size.y * 0.4).rotated(angle), IRON, 2.0)
	var w := size.x
	var hh := size.y
	var pts := PackedVector2Array([Vector2(-w * 0.25, -hh * 0.45), Vector2(w * 0.25, -hh * 0.45),
		Vector2(w * 0.36, -hh * 0.1), Vector2(w * 0.42, hh * 0.35), Vector2(w * 0.5, hh * 0.5),
		Vector2(-w * 0.5, hh * 0.5), Vector2(-w * 0.42, hh * 0.35), Vector2(-w * 0.36, -hh * 0.1)])
	var xf := Transform2D(angle, rest)
	draw_set_transform_matrix(xf)
	draw_colored_polygon(pts, BRONZE)
	draw_line(Vector2(-w * 0.5, hh * 0.5), Vector2(w * 0.5, hh * 0.5), BRONZE_LIGHT, 2.0)
	draw_line(Vector2(-w * 0.22, -hh * 0.4), Vector2(-w * 0.34, hh * 0.3), BRONZE_LIGHT, 1.0)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## The bridge's middle (its own tiles, the child "Tiles") falling away: gone
## from the moment it drops, its stones tumbling, until it's put back.
func _draw_bridge() -> void:
	var tiles := get_node_or_null("Tiles") as TileMapLayer
	if tiles:
		tiles.visible = _down <= 0.0
		tiles.collision_enabled = _down <= 0.0
	if _down <= 0.0:
		return
	# the stones, falling away and turning
	for i in range(int(size.x / 16)):
		var c := Vector2(i * 16 + 8, 8 + _down * (40 + i * 9))
		draw_set_transform(c, _down * (0.6 - i * 0.4), Vector2.ONE)
		draw_rect(Rect2(-7, -7, 14, 14), Color(STONE, 1.0 - _down * 0.8))
		draw_rect(Rect2(-7, -7, 14, 2), Color(STONE_EDGE, 1.0 - _down * 0.8))
	draw_set_transform_matrix(Transform2D.IDENTITY)
