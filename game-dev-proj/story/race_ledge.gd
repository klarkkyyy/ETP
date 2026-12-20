# race_ledge.gd
# A stone of the Warden's way up the last spire (Level 16): it holds Ren, but
# once the Warden has stood on it, it goes, and stays gone until the leg is run
# again. Ahead of him, Ren has the quick way; behind him, the long way round.
extends "res://traps/crumble_ledge.gd"

var _race: Node


func _ready() -> void:
	super._ready()
	add_to_group("race_ledge")
	respawn = 0.0        # gone until Ren respawns (crumble_ledge's own rule)


func _stood_on() -> bool:
	if _race == null:
		_race = get_tree().get_first_node_in_group("first_light_race")
	if not is_instance_valid(_race):
		_race = null
		return false
	return _race.warden_stands() and _on_top(_race.warden_position())
