# grate.gd — a rusted iron grating laid over a gap in the old wall-walk
# (Level 13, False Dawn). Ren and echoes stand on it like a floor, and can
# jump up through it from below; the sky's shards (traps/sky_shard.gd) fall
# straight through. An echo left standing on one over a shower keeps the
# path underneath dry.
# Place the node at the centre of the grating's top edge; it is `tiles` wide.
extends StaticBody2D

const IRON = Color(0.2, 0.17, 0.2)
const IRON_LIT = Color(0.42, 0.34, 0.32)
const RUST = Color(0.45, 0.24, 0.16)

@export var tiles: int = 2


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	z_index = -6
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(tiles * 16.0, 4.0)
	shape.shape = rect
	shape.position = Vector2(0, 2)
	shape.one_way_collision = true
	add_child(shape)


func _draw() -> void:
	var w := tiles * 16.0
	var x0 := -w * 0.5
	# frame, then bars you can see the sky through
	draw_rect(Rect2(x0, 0, w, 2), IRON_LIT)
	draw_rect(Rect2(x0, 5, w, 2), IRON)
	var x := x0 + 1.0
	var i := 0
	while x < x0 + w:
		draw_rect(Rect2(x, 1, 1.5, 6), IRON if i % 3 else RUST)
		x += 4.0
		i += 1
	draw_rect(Rect2(x0, 0, 2, 7), IRON)
	draw_rect(Rect2(x0 + w - 2, 0, 2, 7), IRON)
