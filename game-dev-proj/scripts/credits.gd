#credits.gd
# What the credits say, in one place: the Credits screen on the main menu
# (MENU/credits_screen.gd) and the roll after the ending (story/ending.gd)
# both build from here. Only list what the game really uses and whose author
# we know. CC BY needs the author, the licence, its link and a word on
# changes, so don't trim those lines.

## Who made the game: the team (members' names can be added under it).
const TEAM: Array[String] = ["ProjektReverb"]

## [heading, [[name, details], ...]]
const SECTIONS := [
	["ART", [
		["o_lobster", "Another Metroidvania Asset Pack Vol. 1\nCC BY 4.0 (creativecommons.org/licenses/by/4.0)\nSome of it recoloured, cut up and rearranged\nPlatformer / Metroidvania Asset Pack\no-lobster.itch.io"],
		["Hypnobius", "Grungy Dungeon Floor Tileset\nhypnobius.itch.io"],
		["CraftPix", "Free 2D Top-Down Pixel Dungeon Asset Pack\ncraftpix.net"],
		["Brackeys", "Platformer assets (CC0), with sprites by\nanalogStudios_ and RottingPixels"],
		["Dream Mix", "Pixel Keyboard Keys - for UI\ndreammixgames.itch.io"],
	]],
	["MUSIC", [
		["@Pixverses", "\"A Lonely Cherry Tree\"\n\"Begin Your Journey\"\n\"An Ancient King\"\n\"My Best Friend is a\"\n\"The Oldest Mage\"\n\"A Lost Soul\""],
		["@asealmusic764", "\"Video Game Boss Theme\""],
		["@InfraredScale", "\"RedStone128 - The Final Battle (8-bit Epic)\""],
		["Fesliyan Studios", "\"8 Bit Adventure\"\nMusic used from https://www.FesliyanStudios.com"],
	]],
	["SOUND", [
		["squareal", "\"Car Crash\" (CC0)\nfreesound.org/s/237375"],
	]],
	["FONT", [
		["Yuki (@YukiPixels)", "BoldPixels Font\nCC BY-SA 4.0 (creativecommons.org/licenses/by-sa/4.0)\nlinktr.ee/yukipixels"],
	]],
	["MADE WITH", [
		["Godot Engine", "godotengine.org"],
	]],
]


## The credits as a column of centred labels.
static func column(scale := 1.0) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", int(4 * scale))
	var add := func(text: String, size: int, color: Color) -> void:
		var l := MenuStyle.label(text, int(size * scale), color)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(l)
	var gap := func(px: float) -> void:
		var c := Control.new()
		c.custom_minimum_size.y = px * scale
		col.add_child(c)
	add.call("Echoes of the Past", 30, MenuStyle.TEXT)
	add.call("A game by", 16, MenuStyle.DIM)
	for person in TEAM:
		add.call(person, 20, MenuStyle.TEXT)
	for section in SECTIONS:
		gap.call(22)
		add.call(section[0], 18, MenuStyle.GOLD)
		for entry in section[1]:
			gap.call(4)
			add.call(entry[0], 20, MenuStyle.TEXT)
			add.call(entry[1], 14, MenuStyle.DIM)
	return col


## The engine's licence, which has to come with the game.
static func engine_notice() -> String:
	return "This game uses Godot Engine, available under the following license:\n\n" \
		+ Engine.get_license_text().strip_edges() \
		+ "\n\nPortions of this software are copyright (c) The FreeType Project (www.freetype.org). All rights reserved."
