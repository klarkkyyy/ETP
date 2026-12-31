#level_list.gd
# The levels in play order, for the level select. A level starts either at a
# lantern ("start", a node path in game.tscn) or at its level_standalone start
# ("level", the level's root node in game.tscn). A level is unlocked once Ren
# touches one of its lanterns (see `id_for`). `goal` levels have an echo goal
# and a star.
class_name LevelList

const THUMBS = "res://MENU/level_thumbs/%s.png"

const LEVELS = [
	{"id": "level_1", "label": "LEVEL 1", "start": "level 1/roomSections/room1/SavePoint2", "goal": true},
	{"id": "level_2", "label": "LEVEL 2", "level": "Level_2", "goal": true},
	{"id": "level_3", "label": "LEVEL 3", "level": "Level_3", "goal": true},
	{"id": "level_4", "label": "LEVEL 4", "level": "Level_4", "goal": true},
	{"id": "level_5", "label": "LEVEL 5", "level": "Level_5", "goal": true},
	{"id": "boss", "label": "BOSS", "start": "boss/SavePoint2"},
	{"id": "level_6", "label": "LEVEL 6", "level": "Level_6", "goal": true},
	{"id": "level_7", "label": "LEVEL 7", "level": "Level_7", "goal": true},
	{"id": "level_8", "label": "LEVEL 8", "level": "Level_8", "goal": true},
	{"id": "level_9", "label": "LEVEL 9", "level": "Level_9", "goal": true},
	{"id": "level_10", "label": "LEVEL 10", "level": "Level_10", "goal": true},
	{"id": "boss_2", "label": "BOSS 2", "level": "Boss_2", "goal": true},
	{"id": "level_11", "label": "LEVEL 11", "level": "Level_11", "goal": true},
	{"id": "level_12", "label": "LEVEL 12", "level": "Level_12", "goal": true},
	{"id": "level_13", "label": "LEVEL 13", "level": "Level_13", "goal": true},
	{"id": "level_14", "label": "LEVEL 14", "level": "Level_14"},
	{"id": "level_15", "label": "LEVEL 15", "level": "Level_15", "goal": true},
	{"id": "level_16", "label": "FINAL", "level": "Level_16"},
]

## game.tscn's top-level node for each level -> level id ("tutorial" for the
## opening area, which comes before every level)
const ROOTS = {
	"outside": "tutorial", "start": "tutorial", "tutorial": "tutorial",
	"level 1": "level_1", "Level_2": "level_2", "Level_3": "level_3", "boss": "boss",
	"Level_4": "level_4", "Level_5": "level_5", "Level_6": "level_6",
	"Level_7": "level_7", "Level_8": "level_8", "Level_9": "level_9",
	"Level_10": "level_10", "Boss_2": "boss_2", "Level_11": "level_11",
	"Level_12": "level_12", "Level_13": "level_13", "Level_14": "level_14",
	"Level_15": "level_15", "Level_16": "level_16",
}

static func entry(id: String) -> Dictionary:
	for e in LEVELS:
		if e["id"] == id:
			return e
	return {}

## The level a node in the game belongs to ("" for the tutorial area etc.).
static func id_for(node: Node) -> String:
	var game := node.get_tree().current_scene
	while node and node.get_parent() != game:
		node = node.get_parent()
	return ROOTS.get(str(node.name), "") if node else ""

## Where Ren starts the level `id` in the running game.
static func start_position(game: Node, id: String) -> Vector2:
	var e := entry(id)
	if e.has("level"):
		return game.get_node(NodePath(e["level"]))._start_node().global_position
	return game.get_node(NodePath(e["start"])).global_position

## The world's track where the level `id` is, for when Ren is put there without
## walking through the music triggers on the way (Resume, the level select). A
## level with a `level_music` of its own plays that instead.
static func world_music(id: String) -> String:
	match id:
		"", "tutorial", "level_1", "level_2", "level_3", "level_4", "level_5":
			return "res://audio/bgm/opening_till_level_2.MP3"
		"boss":
			return "res://Level_3/real_Level_3/Assets/Music/slow-2021-08-16_-_8_Bit_Adventure_-_www.FesliyanStudios.com.mp3"
	return "res://audio/sfx/dungeon.mp3"

## The name a goal level's runs, stars and records are kept under: the level
## node's name for levels 4-9, the id for levels 1-3 (EarlyLevels).
static func run_name(id: String) -> String:
	if EarlyLevels.LEVELS.has(id):
		return id
	return entry(id).get("level", id)
