# crumble_platform.gd
# A platform that shakes and drops away shortly after the player lands on it,
# then returns. Put on a StaticBody2D; it builds its own collision, sprite and
# landing sensor, so the scene only needs this script + a texture.
extends StaticBody2D

signal crumbled

## Size of the solid part (top surface sits 4px above the node's origin).
@export var size: Vector2 = Vector2(48, 8)
@export var texture: Texture2D
@export var region: Rect2 = Rect2(96, 16, 48, 16)
## Seconds the player can stand on it before it falls away.
@export var delay: float = 0.75
## Seconds before it comes back.
@export var respawn: float = 2.5

var _shape: CollisionShape2D
var _sprite: Sprite2D
var _busy: bool = false


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_shape = CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = size
	_shape.shape = r
	add_child(_shape)
	_sprite = Sprite2D.new()
	_sprite.texture = texture
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.region_enabled = true
	_sprite.region_rect = region
	_sprite.position = Vector2(0, 4)
	add_child(_sprite)
	var sensor := Area2D.new()
	sensor.collision_layer = 0
	sensor.collision_mask = 2
	var s := CollisionShape2D.new()
	var sr := RectangleShape2D.new()
	sr.size = Vector2(maxf(size.x - 8.0, 8.0), 6.0)
	s.shape = sr
	s.position = Vector2(0, -7)
	sensor.add_child(s)
	add_child(sensor)
	sensor.body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node) -> void:
	if _busy or not body.is_in_group("player"):
		return
	_busy = true
	_crumble()


func _crumble() -> void:
	var t := 0.0
	while t < delay:
		_sprite.position = Vector2(randf_range(-1.0, 1.0), 4.0 + randf_range(-0.5, 0.5))
		await get_tree().create_timer(0.04).timeout
		t += 0.04
	_sprite.position = Vector2(0, 4)
	_shape.set_deferred("disabled", true)
	crumbled.emit()
	var tw := create_tween()
	tw.tween_property(_sprite, "modulate:a", 0.0, 0.15)
	await get_tree().create_timer(respawn).timeout
	_shape.set_deferred("disabled", false)
	var tw2 := create_tween()
	tw2.tween_property(_sprite, "modulate:a", 1.0, 0.25)
	_busy = false
