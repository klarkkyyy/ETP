# mine_cart.gd — a mine cart on rails (Level 11, The Tally): moving_platform.gd,
# plus a brake. With `brake_rock` set, the cart knows when Ren is riding it:
# heading for that loose rock with him on board, it screeches and sparks for
# `screech_time` seconds, then stops dead right under the rock and shakes it
# loose. Jump off during the screech and it rolls on as if nothing happened.
# Empty, or carrying only an echo, it never brakes.
extends "res://moving_platform.gd"

const SFX_SCREECH = "res://audio/sfx/wall_slide.wav"
const SFX_STOP = "res://audio/sfx/stone_door_close.mp3"
const Rock = preload("res://traps/stalactite.gd")

## The loose rock (traps/stalactite.gd) the cart stops under when Ren rides it.
@export var brake_rock: NodePath
## Warning before the stop: how long the cart screeches, in seconds.
@export var screech_time: float = 0.7
## How long it stands under the rock before rolling on.
@export var brake_time: float = 1.4
## Unlocked when Ren is on board as it brakes and lives through the rock.
@export var survive_achievement: String = ""

enum Brake { NONE, SCREECH, STOPPED, DONE }
var _brake := Brake.NONE
var _brake_t := 0.0
var _rock: Node2D
var _player: CharacterBody2D
var _sparks: CPUParticles2D
var _screech: AudioStreamPlayer
var _rode_brake := false   # Ren was on board when it stopped
var _was_dead := false


func _ready() -> void:
	super()
	_rock = get_node_or_null(brake_rock) as Node2D
	_sparks = CPUParticles2D.new()
	_sparks.emitting = false
	_sparks.amount = 18
	_sparks.lifetime = 0.35
	_sparks.position = Vector2(0, 14)
	_sparks.direction = Vector2(0, -1)
	_sparks.spread = 60.0
	_sparks.gravity = Vector2(0, 400)
	_sparks.initial_velocity_min = 40.0
	_sparks.initial_velocity_max = 90.0
	_sparks.scale_amount_min = 1.0
	_sparks.scale_amount_max = 2.0
	_sparks.color = Color(1.0, 0.78, 0.35)
	var unshaded := CanvasItemMaterial.new()   # readable in a dark cave
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_sparks.material = unshaded
	add_child(_sparks)
	_screech = AudioStreamPlayer.new()
	_screech.stream = load(SFX_SCREECH)
	_screech.volume_db = -6.0
	_screech.pitch_scale = 1.9
	add_child(_screech)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as CharacterBody2D
	_watch_survival()
	if _rock == null:
		super(delta)
		return
	match _brake:
		Brake.STOPPED:
			_brake_t -= delta
			if _brake_t <= 0.0:
				_brake = Brake.DONE
			return
		Brake.SCREECH:
			if not _ren_on_board():
				_stop_screech()   # he jumped clear: roll on
				_brake = Brake.DONE
			elif absf(_rock_dx()) <= speed * delta:
				position.x += _rock_dx()
				_stop_screech()
				_brake = Brake.STOPPED
				_brake_t = brake_time
				_rode_brake = true
				SoundManager.play(SFX_STOP, -8, 1.6)
				_rock.shake()
				return
		Brake.NONE:
			var dx := _rock_dx()
			var heading := signf(dx) == float(_direction) and absf(dx) <= speed * screech_time
			if heading and not _waiting and _ren_on_board() and _rock.get("state") == Rock.State.ARMED:
				_brake = Brake.SCREECH
				_sparks.emitting = true
				_screech.play()
	var was_waiting := _waiting
	super(delta)
	if _waiting and not was_waiting:
		_brake = Brake.NONE   # at the end of the line: ready to brake on the next pass


## How far the rock is from the cart along the rails (px, + = right).
func _rock_dx() -> float:
	return _rock.global_position.x - global_position.x


func _ren_on_board() -> bool:
	if _player == null or _player.get("is_dead") or not _player.is_on_floor():
		return false
	for i in _player.get_slide_collision_count():
		if _player.get_slide_collision(i).get_collider() == self:
			return true
	return false


func _stop_screech() -> void:
	_sparks.emitting = false
	_screech.stop()


## The achievement: Ren rode into the brake and is alive once the rock is down.
func _watch_survival() -> void:
	if _player == null:
		return
	var dead: bool = _player.get("is_dead")
	if dead:
		_rode_brake = false
	elif _was_dead:
		_brake = Brake.NONE   # Ren respawned: a fresh cart
		_stop_screech()
	_was_dead = dead
	if _rode_brake and _rock and _rock.get("state") in [Rock.State.LANDED, Rock.State.GONE]:
		_rode_brake = false
		if survive_achievement != "":
			Achievements.unlock(survive_achievement)
