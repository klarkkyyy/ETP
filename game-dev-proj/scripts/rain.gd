#rain.gd
# The rain in the Hollow, outside the castle: it is still the night of the
# accident here. Pixel streaks (one world px wide, stepped where they slant,
# like the tiles' own pixels) in two layers, a faint one behind the platforms
# and a brighter one in front, with small splashes where they land. Drops stop
# at the first solid thing under the sky, so none fall inside the rock or
# under a ledge. Only what the camera sees is simulated.
# The sound (SoundManager.rain) plays while Ren is in `zone`, fades as he goes
# through the castle door, and comes back when he steps out again. The opening
# story has started it already, so there it simply carries on.
extends Node2D

## Where it rains (world coordinates); the same area as Darkness.
@export var zone: Rect2
@export var front_drops: int = 90
@export var back_drops: int = 70
@export var front_color: Color = Color(0.66, 0.78, 1.0, 0.42)
@export var back_color: Color = Color(0.5, 0.58, 0.88, 0.22)
@export var volume_db: float = -10.0

const FRONT_Z = 8        # over the foreground tiles (7)
const BACK_Z = -45       # over the trees, behind everything Ren stands on
const SLANT = -0.16      # px sideways per px down
const EDGE = 24.0        # px simulated past the sides of the view
const COLUMN = 4.0       # px between the rays that find the ground
const SPLASH_FRAME = 0.05
const GROUND_TICK = 5    # physics ticks before looking for the ground
const FADE_IN = 1.5
const FADE_OUT = 2.0

var _ground := PackedFloat32Array()   # y of the first solid thing, per column
var _ticks := 0
var _layers: Array[Layer] = []
var _player: Node2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # keeps falling while someone talks
	_layers = [
		Layer.new(self, back_drops, back_color, BACK_Z, 5, 300.0, false),
		Layer.new(self, front_drops, front_color, FRONT_Z, 8, 420.0, true),
	]
	for layer in _layers:
		add_child(layer)


func _exit_tree() -> void:
	SoundManager.rain_stop(1.0)


## Finds the ground, once. Not on the first tick: the tiles aren't in the
## physics world yet and every ray would miss.
func _physics_process(_delta: float) -> void:
	_ticks += 1
	if _ticks < GROUND_TICK:
		return
	var space := get_world_2d().direct_space_state
	for i in ceili(zone.size.x / COLUMN):
		var x := zone.position.x + (i + 0.5) * COLUMN
		var ray := PhysicsRayQueryParameters2D.create(Vector2(x, zone.position.y), Vector2(x, zone.end.y), 1)
		var hit := space.intersect_ray(ray)
		_ground.append(roundf(hit.position.y) if hit else zone.end.y)
	set_physics_process(false)


func _process(delta: float) -> void:
	_update_sound()
	var cam := get_viewport().get_camera_2d()
	if cam == null or _ground.is_empty():
		return
	var size := get_viewport_rect().size / cam.zoom
	var view := Rect2(cam.get_screen_center_position() - size * 0.5, size).grow_individual(EDGE, 0, EDGE, 0)
	var seen := view.intersects(zone)
	for layer in _layers:
		layer.visible = seen
		if seen:
			layer.step(delta, view)


func _update_sound() -> void:
	if Loading.is_loading():
		return   # Ren isn't where the save puts him yet
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return
	if zone.has_point(_player.global_position):
		SoundManager.rain(volume_db, FADE_IN)
	else:
		SoundManager.rain_stop(FADE_OUT)


## Where a drop falling at `x` lands. Outside the zone it never rains.
func ground_at(x: float) -> float:
	var i := floori((x - zone.position.x) / COLUMN)
	return _ground[i] if i >= 0 and i < _ground.size() else -INF


## One depth of rain.
class Layer extends Node2D:
	var _rain: Node2D
	var _color: Color
	var _length: int
	var _speed: float
	var _splashes: bool
	var _drops := PackedVector2Array()   # each streak's lower end
	var _speeds := PackedFloat32Array()
	var _hits: Array[Vector3] = []       # x, y, age
	var _started := false

	func _init(rain: Node2D, count: int, color: Color, z: int, length: int, speed: float, splashes: bool) -> void:
		_rain = rain
		_color = color
		_length = length
		_speed = speed
		_splashes = splashes
		z_index = z
		# lit by nothing: it shows, faintly, in the dark too
		var mat := CanvasItemMaterial.new()
		mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		material = mat
		_drops.resize(count)
		_speeds.resize(count)

	func step(delta: float, view: Rect2) -> void:
		for i in _drops.size():
			if not _started:
				_drops[i] = view.position + Vector2(randf(), randf()) * view.size
				_speeds[i] = _speed * randf_range(0.85, 1.15)
			var fall := _speeds[i] * delta
			var d := _drops[i] + Vector2(fall * SLANT, fall)
			# off one side of the view, back in on the other
			d.x = view.position.x + fposmod(d.x - view.position.x, view.size.x)
			var floor_y: float = _rain.ground_at(d.x)
			if d.y >= floor_y or d.y - _length > view.end.y:
				if _splashes and d.y >= floor_y and d.y - fall <= floor_y + 1.0:
					_hits.append(Vector3(d.x, floor_y, 0.0))
				d = Vector2(view.position.x + randf() * view.size.x, view.position.y - randf() * 40.0)
			_drops[i] = d
		_started = true
		for i in range(_hits.size() - 1, -1, -1):
			_hits[i].z += delta
			if _hits[i].z >= SPLASH_FRAME * 3.0:
				_hits.remove_at(i)
		queue_redraw()

	func _draw() -> void:
		# two stacked pieces, the upper one a pixel over: a slant in whole pixels
		var low := ceili(_length * 0.5)
		var high := _length - low
		for d in _drops:
			if d.y >= _rain.ground_at(d.x):
				continue
			var p := d.floor()
			draw_rect(Rect2(p.x, p.y - low, 1, low), _color)
			draw_rect(Rect2(p.x + 1, p.y - _length, 1, high), Color(_color, _color.a * 0.6))
		for h in _hits:
			var p := Vector2(h.x, h.y).floor()
			match int(h.z / SPLASH_FRAME):
				0:
					draw_rect(Rect2(p.x - 1, p.y - 1, 3, 1), _color)
				1:
					draw_rect(Rect2(p.x - 2, p.y - 2, 1, 1), _color)
					draw_rect(Rect2(p.x + 2, p.y - 2, 1, 1), _color)
				_:
					var faint := Color(_color, _color.a * 0.5)
					draw_rect(Rect2(p.x - 3, p.y - 1, 1, 1), faint)
					draw_rect(Rect2(p.x + 3, p.y - 1, 1, 1), faint)
