#climb_sky.gd
# Level 16's sunrise: the higher the camera is up the spire, the higher the
# sun (this node: the sun, its glow and rays) and the warmer `warmth` (a light
# over the sky). At the foot (camera centre at `foot_y`, in the owner scene's
# coordinates) it's just over the hills; at the summit (`top_y`) it's up.
extends Node2D

@export var rise: float = 90.0
@export var foot_y: float = 896.0
@export var top_y: float = 128.0
@export var warmth: NodePath
@export var warmth_max: float = 0.3

var _start := Vector2.ZERO
var _warm: CanvasItem
var _k := -1.0

func _ready() -> void:
	_start = position
	_warm = get_node_or_null(warmth) as CanvasItem
	_apply(0.0)

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var c := cam.get_screen_center_position()
	if owner is Node2D:
		c = (owner as Node2D).to_local(c)
	var want := clampf((foot_y - c.y) / (foot_y - top_y), 0.0, 1.0)
	# ease towards it, so a screen change doesn't jump the sun
	_apply(want if _k < 0.0 else move_toward(_k, want, delta * 0.6))

func _apply(k: float) -> void:
	_k = k
	var e := smoothstep(0.0, 1.0, k)
	position = _start - Vector2(0, rise * e)
	if _warm:
		_warm.modulate.a = warmth_max * e
