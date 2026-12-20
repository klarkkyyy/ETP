#player.gd
extends CharacterBody2D

@onready var anim = $animations
@onready var feet_point = $FeetPoint 
@onready var run_point_left = $RunPointLeft
@onready var run_point_right = $RunPointRight

const SPEED = 100.0
const JUMP_VELOCITY = -300.0
const DOUBLE_JUMP_VELOCITY = -250.0
const WALL_SLIDE_GRAVITY = 40.0
const WALL_JUMP_VELOCITY_X = 200.0
const WALL_JUMP_VELOCITY_Y = -250.0
const WALL_JUMP_LOCKOUT = 0.15
const RUN_DUST_INTERVAL = 0.15
const JUMP_BUFFER_TIME = 0.1
const COYOTE_TIME = 0.1  # after walking or sliding off a ledge, a jump still counts as a ground jump

# ── Feel (looks only: none of this touches movement) ─────────────────────────
const SPRITE_HALF_HEIGHT = 8.0     # the 16 px frame, centred: squash keeps his feet on the floor
const SQUASH_TIME = 0.14
const STRETCH_JUMP = Vector2(0.8, 1.22)
const STRETCH_DOUBLE = Vector2(0.86, 1.15)
const LAND_SOFT_SPEED = 140.0      # px/s falling: below this a landing is a quiet step down
const LAND_HARD_SPEED = 470.0      # above this (a long drop) the landing squashes fully and shakes the view

const AfterJumpDust = preload("res://effects/after_jump_dust.tscn")
const BeforeJumpDust = preload("res://effects/before_jump_dust.tscn")
const RunDust = preload("res://effects/run.tscn")
const StopDust = preload("res://effects/stop.tscn")
const DoubleJumpDust = preload("res://effects/double_jump.tscn")
const WallJumpDust = preload("res://effects/wall_jump.tscn")
# ── Sound paths ──────────────────────────────────────────────────────────────
const SFX_JUMP = "res://audio/sfx/jump.wav"
const SFX_LAND = "res://audio/sfx/land.wav"
const SFX_WALL_SLIDE = "res://audio/sfx/wall_slide.wav"
const SFX_STEP_GRASS = "res://audio/sfx/step_grass.wav"
const SFX_STEP_ROCK = "res://audio/sfx/step_rock.wav"
const SFX_STEP_WOOD = "res://audio/sfx/step_wood.wav"
const SFX_DEATH = "res://audio/sfx/death.wav"

# ── Step config ──────────────────────────────────────────────────────────────
@export var step_interval: float = 0.28  # tweak — lower = faster steps

# ── Sound state ──────────────────────────────────────────────────────────────
var _step_timer: float = 0.0
var _current_surface: String = "rock"  # default surface
var _was_wall_sliding: bool = false
var can_double_jump: bool = false
var is_dead: bool = false
var was_on_floor: bool = true
var is_wall_sliding: bool = false
var is_pushing: bool = false
var wall_jump_timer: float = 0.0
var run_dust_timer: float = 0.0
var was_running: bool = false
var _jump_buffer_timer: float = 0.0
var _coyote_timer: float = 0.0
var _surface_stack: Array = []
## While true Ren ignores movement, jump and respawn input (gravity still
## applies), e.g. while the game title is on screen.
var controls_locked: bool = false
var _launch: float = 0.0  # a bloom's throw (traps/bloom.gd), applied as he next moves
var _fall_speed: float = 0.0  # how fast he was falling just before he touched down
var _sprite_base: Vector2
var _squash_tween: Tween

func _ready() -> void:
	_sprite_base = anim.position
	is_dead = true
	set_physics_process(false)
	anim.play("spawn")
	await anim.animation_finished
	is_dead = false
	set_physics_process(true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	for zone in get_tree().get_nodes_in_group("room_zone"):
		if zone.has_method("_check_if_player_inside"):
			zone._check_if_player_inside()

func spawn_effect(scene: PackedScene, point: Marker2D = feet_point) -> void:
	var effect = scene.instantiate()
	get_parent().add_child(effect)
	effect.global_position = point.global_position
	effect.scale.x = -1 if anim.flip_h else 1

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("respawn") and not is_dead and not controls_locked:
		die()

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	if wall_jump_timer > 0.0:
		wall_jump_timer -= delta

	if is_on_floor():
		can_double_jump = false
		_coyote_timer = COYOTE_TIME
	else:
		if was_on_floor and not is_on_floor():
			can_double_jump = true
		_coyote_timer -= delta

	if Input.is_action_just_pressed("jump") and not controls_locked:
		_jump_buffer_timer = JUMP_BUFFER_TIME
	elif _jump_buffer_timer > 0.0:
		_jump_buffer_timer -= delta

	is_wall_sliding = false
	if is_on_wall() and not is_on_floor() and velocity.y > 20.0:
		var wall_dir = _move_axis()
		if (wall_dir > 0 and get_wall_normal().x < 0) or (wall_dir < 0 and get_wall_normal().x > 0):
			is_wall_sliding = true

	# Detect push: on floor, pressing into a wall or moveable object, not wall sliding
	is_pushing = false
	var push_dir = _move_axis()
	if is_on_floor() and not is_wall_sliding and push_dir != 0:
		# Case 1: pressing into a moveable object. Checked first: a crate also
		# counts as a wall, and it should be pushed, not just leaned on.
		for i in get_slide_collision_count():
			var col = get_slide_collision(i)
			var collider = col.get_collider()
			if is_instance_valid(collider) and collider.is_in_group("moveable"):
				var to_collider = (collider.global_position - global_position).normalized()
				if (push_dir > 0 and to_collider.x > 0.3) or (push_dir < 0 and to_collider.x < -0.3):
					is_pushing = true
					anim.flip_h = push_dir < 0
					if collider.has_method("receive_push"):
						collider.receive_push(push_dir)
					break
		# Case 2: pressing into a static wall
		if not is_pushing and is_on_wall():
			var wall_normal = get_wall_normal()
			if (push_dir > 0 and wall_normal.x < 0) or (push_dir < 0 and wall_normal.x > 0):
				is_pushing = true
				anim.flip_h = push_dir < 0

	if not is_on_floor():
		if is_wall_sliding:
			velocity.y += WALL_SLIDE_GRAVITY * delta
			velocity.y = min(velocity.y, 60.0)
		else:
			velocity += get_gravity() * delta

	if _jump_buffer_timer > 0.0:
		if is_on_floor() or _coyote_timer > 0.0:
			velocity.y = JUMP_VELOCITY
			can_double_jump = true
			_jump_buffer_timer = 0.0
			_coyote_timer = 0.0
			SoundManager.play_varied(SFX_JUMP)
			spawn_effect(AfterJumpDust)
			anim.play("before_or_after_jump")
			_squash(STRETCH_JUMP)
		elif is_wall_sliding:
			velocity.y = WALL_JUMP_VELOCITY_Y
			velocity.x = get_wall_normal().x * WALL_JUMP_VELOCITY_X
			wall_jump_timer = WALL_JUMP_LOCKOUT
			is_wall_sliding = false
			anim.flip_h = get_wall_normal().x < 0
			_jump_buffer_timer = 0.0
			spawn_effect(WallJumpDust)
			anim.play("before_or_after_jump")
			_squash(STRETCH_DOUBLE)
		elif can_double_jump:
			velocity.y = DOUBLE_JUMP_VELOCITY
			can_double_jump = false
			_jump_buffer_timer = 0.0
			SoundManager.play_varied(SFX_JUMP, 0.0, 1.08)
			spawn_effect(DoubleJumpDust)
			anim.play("double_jump")
			_squash(STRETCH_DOUBLE)

	var direction := _move_axis()
	if wall_jump_timer <= 0.0:
		if direction:
			velocity.x = direction * SPEED
			# Only update flip from movement when not pushing (push sets its own flip)
			if not is_pushing:
				anim.flip_h = direction < 0
		else:
			velocity.x = move_toward(velocity.x, 0, SPEED)

	var on_floor_now = is_on_floor()
	if on_floor_now and not was_on_floor:
		_on_landed()
	was_on_floor = on_floor_now

	if is_on_floor() and _jump_buffer_timer <= 0.0:
		floor_snap_length = 10.0
	else:
		floor_snap_length = 0.0
	floor_max_angle = deg_to_rad(50.0)
	if _launch < 0.0:
		# after the jump code, so a jump pressed on the bloom can't shorten its throw
		velocity.y = _launch
		floor_snap_length = 0.0
		_launch = 0.0
	if not on_floor_now:
		_fall_speed = maxf(velocity.y, 0.0)
	move_and_slide()
	for i in get_slide_collision_count():
		var collision = get_slide_collision(i)
		var collider = collision.get_collider()
		if is_instance_valid(collider) and collider.is_in_group("box"):
			if collider.is_on_wall():
				# Box is pinned — stop player horizontal velocity too
				velocity.x = 0.0
	var move_dir := _move_axis()
	if is_on_floor() and abs(move_dir) > 0 and not is_pushing:
		run_dust_timer -= delta
		if run_dust_timer <= 0.0:
			spawn_effect(RunDust, run_point_left if not anim.flip_h else run_point_right)
			run_dust_timer = RUN_DUST_INTERVAL
		was_running = true
	else:
		run_dust_timer = RUN_DUST_INTERVAL
		if was_running and is_on_floor():
			spawn_effect(StopDust, run_point_left if not anim.flip_h else run_point_right)
		was_running = false
	update_animation()
	
	# ── Step sounds ──────────────────────────────────────────────────────────────
	if is_on_floor() and abs(velocity.x) > 10.0:
		_step_timer -= delta
		if _step_timer <= 0.0:
			_step_timer = step_interval
			_play_step()
	else:
		_step_timer = 0.0  # reset so first step plays immediately on next run

	# ── Wall slide sound — only on first frame of slide ──────────────────────────
	if is_wall_sliding and not _was_wall_sliding:
		SoundManager.play(SFX_WALL_SLIDE)
	_was_wall_sliding = is_wall_sliding
	
## Thrown straight up at `speed` (negative) as he next moves: a bloom
## (traps/bloom.gd). Like a ground jump, the double jump is there after.
func launch(speed: float) -> void:
	_launch = speed

func _move_axis() -> float:
	return 0.0 if controls_locked else Input.get_axis("left", "right")

func _play_step() -> void:
	match _current_surface:
		"grass":
			SoundManager.play_varied(SFX_STEP_GRASS)
		"rock":
			SoundManager.play_varied(SFX_STEP_ROCK)
		"wood":
			SoundManager.play_varied(SFX_STEP_WOOD)
		_:
			SoundManager.play_varied(SFX_STEP_ROCK)  # fallback

func update_animation() -> void:
	if is_on_floor():
		# Push animation takes priority over run/idle
		if is_pushing:
			if anim.animation != "push_forward":
				anim.play("push_forward")
			return
		var move = _move_axis()
		if move != 0:
			anim.play("run")
		else:
			anim.play("idle")
	else:
		if is_wall_sliding:
			anim.play("wall_slide")
		elif anim.animation == "double_jump" and anim.is_playing():
			pass
		elif anim.animation == "before_or_after_jump" and anim.is_playing():
			pass
		elif anim.animation == "before_or_after_jump" and not anim.is_playing():
			anim.play("before_or_after_jump_pt2")
		elif anim.animation == "before_or_after_jump_pt2" and anim.is_playing():
			pass
		elif velocity.y < 0:
			if anim.animation != "jump_up":
				anim.play("jump_up")
		elif velocity.y > 0:
			if anim.animation != "jump_down":
				anim.play("jump_down")

func _on_landed() -> void:
	var impact := clampf((_fall_speed - LAND_SOFT_SPEED) / (LAND_HARD_SPEED - LAND_SOFT_SPEED), 0.0, 1.0)
	_fall_speed = 0.0
	SoundManager.play_varied(SFX_LAND, lerpf(-6.0, 1.5, impact))
	if impact > 0.0:
		_squash(Vector2(1.0 + 0.28 * impact, 1.0 - 0.24 * impact))
	if impact >= 1.0:
		_shake_view(1.6, 0.16)
	spawn_effect(BeforeJumpDust)
	anim.play("before_or_after_jump_pt2")
	await anim.animation_finished
	anim.play("before_or_after_jump")

func take_damage() -> void:
	anim.play("hit")
	await anim.animation_finished
	anim.play("idle")

func die() -> void:
	if is_dead:
		return
	is_dead = true
	velocity = Vector2.ZERO
	set_physics_process(false)
	Echoes.stop_recording()
	_reset_squash()
	anim.play("death")
	_shake_view(2.5, 0.25)
	# a white flash as he's hit (self_modulate: cutscenes tint the body's modulate)
	anim.self_modulate = Color(2.4, 2.4, 2.4)
	create_tween().tween_property(anim, "self_modulate", Color.WHITE, 0.18)
	SoundManager.play(SFX_DEATH, -9)
	await anim.animation_finished
	await get_tree().create_timer(0.2).timeout
	_respawn()

func _respawn() -> void:
	is_dead = true          
	await get_tree().create_timer(0.25).timeout            
	set_physics_process(false)
	global_position = GameManager.get_respawn_position()
	velocity = Vector2.ZERO
	anim.play("spawn")
	await anim.animation_finished
	is_dead = false
	set_physics_process(true)

## Squash or stretch the sprite to `to`, easing back to normal. His feet stay
## where they are; the collision shape never changes.
func _squash(to: Vector2) -> void:
	if _squash_tween:
		_squash_tween.kill()
	_apply_squash(to)
	_squash_tween = create_tween()
	_squash_tween.tween_method(_apply_squash, to, Vector2.ONE, SQUASH_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _apply_squash(s: Vector2) -> void:
	anim.scale = s
	anim.position = _sprite_base + Vector2(0.0, SPRITE_HALF_HEIGHT * (1.0 - s.y))

func _reset_squash() -> void:
	if _squash_tween:
		_squash_tween.kill()
	_apply_squash(Vector2.ONE)

func _shake_view(strength: float, duration: float) -> void:
	var cam := get_tree().get_first_node_in_group("camera")
	if cam and cam.has_method("shake"):
		cam.shake(strength, duration)

func _clear_all_echoes() -> void:
	pass

func _process(_delta: float) -> void:
	if is_dead:
		return

func set_surface(surface: String) -> void:
	_current_surface = surface

func clear_surface(surface: String) -> void:
	_surface_stack.erase(surface)
	if _surface_stack.is_empty():
		_current_surface = "rock"  # fallback
	else:
		_current_surface = _surface_stack.back()
