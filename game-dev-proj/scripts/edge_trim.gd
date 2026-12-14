#edge_trim.gd
# Draws a lit brick lip along every face of the parent TileMapLayer that
# borders open air, like Level 1's orange/purple wall edges. Put it as a child
# of a level's Ground (or a secret cover / false floor layer, so the trim fades
# with it). Cells in `occluders` count as solid but get no trim from this node,
# so hidden rooms behind covers don't show an outline.
@tool
class_name EdgeTrim
extends Node2D

## Outermost pixel row on floors (top faces).
@export var highlight := Color(1.0, 0.72, 0.42):
	set(v): highlight = v; _rebuild()
## Main lip colour on every exposed face.
@export var accent := Color(0.78, 0.38, 0.2):
	set(v): accent = v; _rebuild()
## Mortar between lip bricks.
@export var joint := Color(0.36, 0.16, 0.12):
	set(v): joint = v; _rebuild()
## Inner shadow line under the lip.
@export var shadow := Color(0.34, 0.22, 0.48):
	set(v): shadow = v; _rebuild()
## Pixels between brick joints.
@export_range(3, 16) var brick := 6:
	set(v): brick = v; _rebuild()
## Other TileMapLayers whose cells count as solid (secret covers, false
## floors, Ground when this trim sits on a cover).
@export var occluders: Array[NodePath] = []:
	set(v): occluders = v; _rebuild()
## Skip faces that only touch the void outside the level (air reachable from
## beyond the level's bounding box). Turn off for levels open to the sky.
@export var skip_outside := true:
	set(v): skip_outside = v; _rebuild()
## Only full-tile, two-way collision tiles count as wall (for old TileMaps
## whose wall layer also holds backdrop tiles and thin platforms).
@export var collision_only := false:
	set(v): collision_only = v; _rebuild()
## Baked in the editor (dir, x, y, w, h per run) so phones don't redo it.
@export_storage var baked := PackedFloat32Array()

var _tex: Dictionary = {}  # dir -> ImageTexture

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_make_textures()
	if Engine.is_editor_hint():
		var layer := get_parent()
		if (layer is TileMapLayer or layer is TileMap) and not layer.changed.is_connected(_rebuild):
			layer.changed.connect(_rebuild)
		_rebuild()
	queue_redraw()

func _rebuild() -> void:
	if not is_inside_tree():
		return
	_make_textures()
	queue_redraw()
	if not Engine.is_editor_hint():
		return
	var layer = get_parent()
	if not (layer is TileMapLayer or layer is TileMap) or layer.tile_set == null:
		return
	var cells := _cells_of(layer)
	var solid := cells.duplicate()
	for p in occluders:
		var o = get_node_or_null(p)
		if not (o is TileMapLayer or o is TileMap):
			continue
		for c in _cells_of(o):
			# Map the occluder's cell into this layer's grid.
			var w: Vector2 = o.to_global(o.map_to_local(c))
			var mc: Vector2i = layer.local_to_map(layer.to_local(w))
			solid[mc] = true
	var outside := _outside_air(solid) if skip_outside else {}
	var ts: Vector2 = Vector2(layer.tile_set.tile_size)
	var out := PackedFloat32Array()
	# dir: 0 top (floor), 1 bottom (ceiling), 2 left wall face, 3 right wall face
	var dirs := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
	for d in 4:
		var horiz: bool = d < 2
		var exposed := []
		for c in cells:
			var nb: Vector2i = c + dirs[d]
			if not solid.has(nb) and not outside.has(nb):
				exposed.append(c)
		# Merge neighbours along the face into one run.
		exposed.sort_custom(func(a, b):
			return [a.y, a.x] < [b.y, b.x] if horiz else [a.x, a.y] < [b.x, b.y])
		var i := 0
		while i < exposed.size():
			var start: Vector2i = exposed[i]
			var n := 1
			var step := Vector2i.RIGHT if horiz else Vector2i.DOWN
			while i + n < exposed.size() and exposed[i + n] == start + step * n:
				n += 1
			var tl: Vector2 = layer.map_to_local(start) - ts / 2.0
			var depth: float = _depth(d)
			var r: Rect2
			match d:
				0: r = Rect2(tl, Vector2(ts.x * n, depth))
				1: r = Rect2(tl + Vector2(0, ts.y - depth), Vector2(ts.x * n, depth))
				2: r = Rect2(tl, Vector2(depth, ts.y * n))
				3: r = Rect2(tl + Vector2(ts.x - depth, 0), Vector2(depth, ts.y * n))
			out.append_array([d, r.position.x, r.position.y, r.size.x, r.size.y])
			i += n
	baked = out

# Wall cells of a TileMapLayer, or of every layer of an old TileMap.
func _cells_of(node) -> Dictionary:
	var out := {}
	if node is TileMapLayer:
		for c in node.get_used_cells():
			if not collision_only or _is_wall(node.get_cell_tile_data(c), node.tile_set):
				out[c] = true
	elif node is TileMap:
		for l in node.get_layers_count():
			for c in node.get_used_cells(l):
				if not collision_only or _is_wall(node.get_cell_tile_data(l, c), node.tile_set):
					out[c] = true
	return out

func _is_wall(td: TileData, ts: TileSet) -> bool:
	if td == null or ts.get_physics_layers_count() == 0:
		return false
	var size := Vector2(ts.tile_size)
	for i in td.get_collision_polygons_count(0):
		if td.is_collision_polygon_one_way(0, i):
			continue
		var pts := td.get_collision_polygon_points(0, i)
		if pts.is_empty():
			continue
		var lo := pts[0]
		var hi := pts[0]
		for q in pts:
			lo = lo.min(q)
			hi = hi.max(q)
		if hi.x - lo.x >= size.x * 0.9 and hi.y - lo.y >= size.y * 0.9:
			return true
	return false

# Open cells connected to the area beyond the level's bounding box.
func _outside_air(solid: Dictionary) -> Dictionary:
	var lo := Vector2i(1 << 30, 1 << 30)
	var hi := -lo
	for c in solid:
		lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
		hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
	lo -= Vector2i.ONE
	hi += Vector2i.ONE
	var seen := {}
	var stack: Array[Vector2i] = [lo]
	seen[lo] = true
	var steps := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
	while not stack.is_empty():
		var c: Vector2i = stack.pop_back()
		for s in steps:
			var n: Vector2i = c + s
			if n.x < lo.x or n.y < lo.y or n.x > hi.x or n.y > hi.y:
				continue
			if seen.has(n) or solid.has(n):
				continue
			seen[n] = true
			stack.append(n)
	return seen

func _depth(d: int) -> float:
	return 4.0 if d == 0 else 3.0

# Each face gets a tiny repeating strip: rows from the open side inward.
func _make_textures() -> void:
	_tex.clear()
	var dark := joint
	var dim_accent := accent.darkened(0.25)
	var ceil_shadow := shadow.darkened(0.3)
	# Rows listed from the open-air side inward.
	var rows := {
		0: [highlight, accent, accent, shadow],
		1: [dim_accent, ceil_shadow, ceil_shadow.darkened(0.3)],
		2: [accent, dim_accent, shadow],
		3: [accent, dim_accent, shadow],
	}
	for d in 4:
		var col: Array = rows[d]
		var horiz: bool = d < 2
		var depth := col.size()
		var img := Image.create(brick if horiz else depth, depth if horiz else brick, false, Image.FORMAT_RGBA8)
		for along in brick:
			for k in depth:
				var c: Color = col[k]
				# Brick joint: last pixel of each brick, on the lip rows only.
				if along == brick - 1 and k < depth - 1:
					c = dark
				var inward := k
				var x: int; var y: int
				match d:
					0: x = along; y = inward
					1: x = along; y = depth - 1 - inward
					2: x = inward; y = along
					3: x = depth - 1 - inward; y = along
				img.set_pixel(x, y, c)
		_tex[d] = ImageTexture.create_from_image(img)

func _draw() -> void:
	if _tex.is_empty():
		return
	for i in range(0, baked.size(), 5):
		draw_texture_rect(_tex[int(baked[i])], Rect2(baked[i + 1], baked[i + 2], baked[i + 3], baked[i + 4]), true)
