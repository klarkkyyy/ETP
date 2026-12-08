#x_fade.gd
# Fades its children in (or out, with `fade_out`) as the camera moves along a
# level: fully hidden with the camera centre left of `from_x`, fully shown
# right of `to_x`, smooth in between. `from_x` / `to_x` are in the
# coordinates of the scene this node was saved in (its owner), so it works
# wherever the level sits. Level 12 uses it to let the cave background give
# way to the sky as the surface breaks in. With `use_y` it goes by the
# camera's height instead (from_x / to_x are y then): Level 15's dawn sky
# over the battlements, above the keep's walls.
extends Node2D

@export var from_x: float = 0.0
@export var to_x: float = 100.0
@export var fade_out: bool = false
@export var use_y: bool = false

func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var c := cam.get_screen_center_position()
	if owner is Node2D:
		c = (owner as Node2D).to_local(c)
	var x := c.y if use_y else c.x
	var t := smoothstep(from_x, to_x, x)
	modulate.a = 1.0 - t if fade_out else t
	visible = modulate.a > 0.005
