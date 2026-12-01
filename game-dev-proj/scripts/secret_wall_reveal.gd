# secret_wall_reveal.gd
# An "illusory wall": a TileMapLayer with no collision that looks like solid rock.
# Put this on an Area2D covering the hidden doorway. When the player touches it,
# the fake wall crumbles away in a puff of dust and the secret room is revealed.
extends Area2D

## The TileMapLayer (or any CanvasItem) that draws the fake wall.
@export var wall: NodePath
@export var fade_time: float = 0.6
## Optional dark overlay (ColorRect) over the secret room; it fades out to light the room up.
@export var dark: NodePath
@export var light_time: float = 1.4

var _done: bool = false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node) -> void:
	if _done or not body.is_in_group("player"):
		return
	_done = true
	_dust()
	var d := get_node_or_null(dark) as CanvasItem
	if d:
		var td := create_tween()
		td.set_trans(Tween.TRANS_SINE)
		td.tween_property(d, "modulate:a", 0.0, light_time)
		td.tween_callback(d.hide)
	var w := get_node_or_null(wall) as CanvasItem
	if w == null:
		return
	var tw := create_tween()
	tw.tween_property(w, "modulate:a", 0.0, fade_time)
	tw.tween_callback(w.hide)


func _dust() -> void:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.amount = 28
	p.lifetime = 0.9
	p.explosiveness = 1.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(14.0, 22.0)
	p.direction = Vector2(0.0, -1.0)
	p.spread = 180.0
	p.initial_velocity_min = 20.0
	p.initial_velocity_max = 70.0
	p.gravity = Vector2(0.0, 90.0)
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.5
	p.color = Color(0.72, 0.68, 0.6, 0.9)
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.6).timeout.connect(p.queue_free)
