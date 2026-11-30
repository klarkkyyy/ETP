# chime_gate.gd — opens a door when all of its bells ring at once (Level 12,
# The Chimes). The moment the last bell joins the chord the door opens,
# and it stays open `hold` seconds after the chord breaks (longer while the
# bells keep ringing together), so there's time to get through. It won't
# close on Ren or an echo standing in the doorway. With `ordered` it wants a
# tune: the bells struck in the order they're listed (first one first), and
# a chord in the wrong order only gets a sour thud. A single bell makes a
# "ring it and run" door, open while it rings.
# Wire it in the level: `bells` (chime_bell.gd nodes) and `door` (door.tscn).
extends Node

signal chord   # every bell ringing at once, the moment it happens

const SFX_SOUR = "res://audio/sfx/stone_door_close.mp3"

@export var bells: Array[NodePath] = []
@export var door: NodePath
@export var hold: float = 4.0
## The bells must have been struck in the listed order.
@export var ordered: bool = false
## Unlocked when the chord is struck with every bell's ring starting within
## `pitch_window` seconds of the others.
@export var pitch_achievement: String = ""
@export var pitch_window: float = 0.5

var is_open := false
var _left := 0.0
var _was_chord := false
var _was_sour := false
var _bells: Array = []
var _door: Node2D


func _ready() -> void:
	for p in bells:
		var b := get_node_or_null(p)
		if b:
			_bells.append(b)
	_door = get_node_or_null(door) as Node2D


func is_chord() -> bool:
	return _all_ringing() and (not ordered or _in_order())


func _all_ringing() -> bool:
	if _bells.is_empty():
		return false
	for b in _bells:
		if not b.is_ringing():
			return false
	return true


## Each bell struck before the next one in the list.
func _in_order() -> bool:
	for i in range(1, _bells.size()):
		var before: float = _bells[i - 1].ring_time - _bells[i - 1].ringing   # seconds since struck
		var after: float = _bells[i].ring_time - _bells[i].ringing
		if before <= after:
			return false
	return true


func _physics_process(delta: float) -> void:
	var all := _all_ringing()
	var now := all and (not ordered or _in_order())
	if ordered and all and not now and not _was_sour:
		SoundManager.play(SFX_SOUR, -6.0, 0.6)   # all ringing, wrong order
	_was_sour = ordered and all and not now
	if now and not _was_chord:
		chord.emit()
		if pitch_achievement != "" and _struck_together():
			Achievements.unlock(pitch_achievement)
	_was_chord = now
	if now:
		_left = hold
		if not is_open:
			is_open = true
			if _door:
				_door.trigger_open()
		return
	if not is_open:
		return
	var player := get_tree().get_first_node_in_group("player")
	if player and player.get("is_dead"):
		_left = 0.0   # a fall resets it with the bells
	else:
		_left -= delta
	if _left <= 0.0 and not _blocked():
		is_open = false
		if _door:
			_door.trigger_close()


## Every bell started ringing within `pitch_window` of the others.
func _struck_together() -> bool:
	var lo := INF
	var hi := -INF
	for b in _bells:
		var started: float = b.ring_time - b.ringing   # seconds since it was struck
		lo = minf(lo, started)
		hi = maxf(hi, started)
	return hi - lo <= pitch_window


## Ren or an echo in the doorway.
func _blocked() -> bool:
	if _door == null:
		return false
	var c := _door.global_position + Vector2(3, 0)   # door.tscn: a 15 x 48 block centred 3 px right of its origin
	for body in [get_tree().get_first_node_in_group("player")] + get_tree().get_nodes_in_group("echo"):
		if body is Node2D and absf(body.global_position.x - c.x) < 14.0 and absf(body.global_position.y - c.y) < 30.0:
			if not (body.is_in_group("player") and body.get("is_dead")):
				return true
	return false
