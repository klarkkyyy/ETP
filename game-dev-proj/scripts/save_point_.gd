class_name SavePoint
extends Area2D

var is_activated: bool = false

const SFX_SAVE = "res://audio/sfx/save.mp3"

func _ready() -> void:
	$AnimatedSprite2D.play("inactive")

func _on_body_entered(body: Node2D) -> void:
	if is_activated:
		return
	if body.is_in_group("player"):
		activate()

func activate() -> void:
	is_activated = true
	SoundManager.play(SFX_SAVE, -10)
	$AnimatedSprite2D.play("active")
	GameManager.set_checkpoint(global_position)
	_light_up()

## Looks only: the lantern flares, pops and throws a few warm sparks as it lights.
func _light_up() -> void:
	var sprite: AnimatedSprite2D = $AnimatedSprite2D
	var base := sprite.scale
	sprite.scale = base * Vector2(1.25, 1.25)
	sprite.self_modulate = Color(1.8, 1.6, 1.2)
	var t := create_tween().set_parallel()
	t.tween_property(sprite, "scale", base, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(sprite, "self_modulate", Color.WHITE, 0.4)
	var sparks := CPUParticles2D.new()
	sparks.one_shot = true
	sparks.emitting = false
	sparks.amount = 10
	sparks.lifetime = 0.6
	sparks.explosiveness = 0.9
	sparks.direction = Vector2.UP
	sparks.spread = 70.0
	sparks.initial_velocity_min = 20.0
	sparks.initial_velocity_max = 45.0
	sparks.gravity = Vector2(0, 30)
	sparks.scale_amount_min = 1.0
	sparks.scale_amount_max = 1.5
	sparks.color = Color(1.0, 0.82, 0.45)
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	sparks.color_ramp = fade
	sparks.z_index = sprite.z_index + 1
	sparks.position = sprite.position + Vector2(0, -4)
	add_child(sparks)
	sparks.emitting = true
	sparks.finished.connect(sparks.queue_free)
