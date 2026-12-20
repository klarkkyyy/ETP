#settings.gd (autoload "Settings")
# The player's own settings (MENU/settings_screen.gd): music and sound volume,
# and whether the screen shakes. Kept in their own file, so NEW GAME and the
# save don't touch them.
# Sound goes through two buses: "Music" (MusicManager and the menu's tune) and
# "SFX". Anything that plays on Master is moved to SFX as it enters the tree,
# so a new sound follows the slider without setting anything up. First in the
# autoload list, to be there before any other autoload makes a player.
extends Node

const PATH := "user://settings.cfg"
const MUSIC := &"Music"
const SFX := &"SFX"

var music := 1.0          # 0-1, as on the slider; 1 = the game's own mix
var sfx := 1.0
var screen_shake := true


func _enter_tree() -> void:
	get_tree().node_added.connect(_route)
	_load()


func set_music(v: float) -> void:
	music = clampf(v, 0.0, 1.0)
	_apply(MUSIC, music)


func set_sfx(v: float) -> void:
	sfx = clampf(v, 0.0, 1.0)
	_apply(SFX, sfx)


func set_screen_shake(on: bool) -> void:
	screen_shake = on


## Squared, so the middle of the slider sounds like the middle.
func _apply(bus: StringName, v: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i < 0:
		return
	AudioServer.set_bus_mute(i, v <= 0.0)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v * v, 0.0001)))


func _route(node: Node) -> void:
	if (node is AudioStreamPlayer or node is AudioStreamPlayer2D) and node.bus == &"Master":
		node.bus = SFX


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("sound", "music", music)
	cfg.set_value("sound", "sfx", sfx)
	cfg.set_value("screen", "shake", screen_shake)
	cfg.save(PATH)


func _load() -> void:
	var cfg := ConfigFile.new()
	cfg.load(PATH)   # no file yet: the defaults below
	set_music(float(cfg.get_value("sound", "music", 1.0)))
	set_sfx(float(cfg.get_value("sound", "sfx", 1.0)))
	screen_shake = bool(cfg.get_value("screen", "shake", true))
