#room_only.gd
# Shows its children only while the camera looks at one fixed-screen room
# (its centre inside `room`, in this node's parent's coordinates). For
# foreground props in levels built of fixed camera rooms: each room gets its
# own, placed for that one screen, instead of props on a parallax layer that
# slide across every room and end up over something in the next one.
extends Node2D

@export var room: Rect2

func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var parent := get_parent() as Node2D
	var c := cam.get_screen_center_position()
	if parent:
		c = parent.to_local(c)
	visible = room.grow(4).has_point(c)
