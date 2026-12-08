#dawn_rise.gd
# Level 15's sunrise: moves this node (the sun, its glow and rays) up by
# `rise` px over `duration` seconds, but only while the camera is up on the
# battlements (its centre above `below`, in the owner scene's coordinates),
# and warms `warmth` (a light over the sky) as it goes. Once up, it stays up.
extends Node2D

@export var rise: float = 50.0
@export var duration: float = 90.0
@export var below: float = 370.0
@export var warmth: NodePath
@export var warmth_max: float = 0.2

var _start := Vector2.ZERO
var _t := 0.0
var _warm: CanvasItem

func _ready() -> void:
	_start = position
	_warm = get_node_or_null(warmth) as CanvasItem
	_apply()

func _process(delta: float) -> void:
	if _t >= duration:
		return
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var c := cam.get_screen_center_position()
	if owner is Node2D:
		c = (owner as Node2D).to_local(c)
	if c.y < below:
		_t = minf(_t + delta, duration)
		_apply()

func _apply() -> void:
	var k := smoothstep(0.0, 1.0, _t / duration)
	position = _start - Vector2(0, rise * k)
	if _warm:
		_warm.modulate.a = warmth_max * k

## Jump straight to fully risen (screenshots, tests).
func finish() -> void:
	_t = duration
	_apply()
