# secret_wall_reveal.gd
# An "illusory wall": a TileMapLayer with no collision that looks like solid rock.
# Put this on an Area2D covering the hidden doorway. When the player touches it,
# the fake wall fades away and the secret room is revealed.
extends Area2D

## The TileMapLayer (or any CanvasItem) that draws the fake wall.
@export var wall: NodePath
@export var fade_time: float = 0.5

var _done: bool = false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node) -> void:
	if _done or not body.is_in_group("player"):
		return
	_done = true
	var w := get_node_or_null(wall) as CanvasItem
	if w == null:
		return
	var tw := create_tween()
	tw.tween_property(w, "modulate:a", 0.0, fade_time)
	tw.tween_callback(w.hide)
