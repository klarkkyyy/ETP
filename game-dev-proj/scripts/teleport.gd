extends Area2D

## Add this node to the group "teleport" in the Inspector.
## Set destination_id to match the teleport you want to arrive at.
## Set this_id to uniquely identify this teleport.

@export var this_id: String = "teleport_a"
@export var destination_id: String = "teleport_b"
@export var is_locked: bool = false  # lock until puzzle is solved etc.
@export var sets_checkpoint: bool = false  # arriving here makes it the respawn point

signal teleport_used(destination_id: String, player: Node)

## Optional: called with this teleport when it is used. Returning true holds
## the teleport, and whoever set this fires it later with go() (a level's exit
## waits for its level-clear screen).
var hold_until: Callable

const SFX_TELEPORT = "res://audio/sfx/teleport.wav"

var _player_nearby: bool = false

func _ready() -> void:
	add_to_group("teleport")
	if not body_entered.is_connected(_on_body_entered):  # some scenes connect it already
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):  # some scenes connect it already
		body_exited.connect(_on_body_exited)

func _unhandled_input(event: InputEvent) -> void:
	if _player_nearby and event.is_action_pressed("interact"):
		if is_locked:
			print("Teleport ", this_id, " is locked")
			return
		print("Teleport used: ", this_id, " → ", destination_id)
		_do_teleport()

func _do_teleport() -> void:
	if hold_until.is_valid() and hold_until.call(self):
		return
	go()

func go() -> void:
	var all_teleports = get_tree().get_nodes_in_group("teleport")
	for tp in all_teleports:
		if tp.this_id == destination_id:
			SoundManager.play(SFX_TELEPORT)  # ← add here
			emit_signal("teleport_used", destination_id, _get_player())
			GameManager.player_teleported.emit(this_id, destination_id)
			tp.receive_player(_get_player())
			return

func receive_player(player: Node) -> void:
	# Called by the origin teleport to place the player here
	if player:
		player.global_position = global_position
		if sets_checkpoint:
			GameManager.set_checkpoint(global_position)
		print("Player arrived at: ", this_id)

func _get_player() -> Node:
	return get_tree().get_first_node_in_group("player")

func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		_player_nearby = true
		print("Player near teleport: ", this_id)

func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		_player_nearby = false
