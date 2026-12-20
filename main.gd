extends Node2D
## DungeonMaze - random 2D maze with rooms (Godot 4.x)
## - Thin walls: walls are drawn as narrow lines between cells
## - Every cell is used: rooms first, then corridors fill ALL remaining space
## - 10 rectangular rooms; half of them have exactly ONE doorway
## - Corridors with 90-degree turns only, some dead ends
## - One entrance (left edge, green) and one exit (right edge, red)
## - Move with arrow keys, or click a cell in a straight, unobstructed line
## - R = new maze. Reaching the exit generates a new maze automatically.
##
## Internally the grid uses "tiles": odd/odd coordinates are cells, tiles with an
## even coordinate are the walls between them (FLOOR there = open passage).

# ---------------- Settings ----------------
const W := 95                 # grid width in tiles (odd)  -> 47 cells across
const H := 59                 # grid height in tiles (odd) -> 29 cells down
const CELL := 22              # pixel size of a cell
const WALL_T := 4             # pixel thickness of a wall
const ROOM_COUNT := 10
const ROOM_MIN := 5           # room size limits in tiles (odd numbers; 5 tiles = 3 cells)
const ROOM_MAX_W := 13
const ROOM_MAX_H := 11
const WINDING := 0.35         # 0 = twisty corridors, 1 = long straight corridors
const BRAID_CHANCE := 0.55    # chance a dead end gets connected into a loop (0 = many dead ends)
const EXTRA_DOOR_CHANCE := 0.08  # chance of extra doors on multi-door rooms
const MOVE_DELAY := 0.1       # seconds between steps while an arrow key is held
const STEP_TIME := 0.06       # seconds per cell when walking to a clicked point

const WALL := 0
const FLOOR := 1
const DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

# Colors
const COL_BG := Color("0d0b10")
const COL_WALL := Color("1a1520")
const COL_CORRIDOR := Color("8a7f6e")
const COL_ROOM := Color("b8a98c")
const COL_ROOM_SINGLE := Color("a99a7c")   # rooms with a single doorway (slightly darker)
const COL_DOOR := Color("c07a3a")
const COL_ENTRANCE := Color("3fbf5f")
const COL_EXIT := Color("d04040")
const COL_HOVER := Color(1.0, 0.9, 0.3, 0.35)
const COL_PLAYER := Color("2f7fff")
const COL_TEXT := Color("e8e0d0")

# ---------------- State ----------------
var tiles := PackedInt32Array()     # WALL or FLOOR
var regions := PackedInt32Array()   # region id per tile (-1 = wall)
var is_room := PackedByteArray()
var is_door := PackedByteArray()
var rooms: Array[Rect2i] = []       # room i has region id i
var single_door_rooms := {}         # region id -> true
var region_count := 0
var uf_parent: Array[int] = []

var entrance := Vector2i()          # first cell inside the left opening
var exit_pos := Vector2i()          # last cell before the right opening
var player := Vector2i()
var player_draw := Vector2()
var path: Array[Vector2i] = []
var move_timer := 0.0
var step_timer := 0.0
var won := false
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	RenderingServer.set_default_clear_color(COL_BG)
	generate()


# =====================================================================
#  GENERATION
# =====================================================================
func generate() -> void:
	rng.randomize()
	tiles.resize(W * H); tiles.fill(WALL)
	regions.resize(W * H); regions.fill(-1)
	is_room.resize(W * H); is_room.fill(0)
	is_door.resize(W * H); is_door.fill(0)
	rooms.clear()
	single_door_rooms.clear()
	region_count = 0

	_place_rooms()

	# Fill every remaining cell with maze corridors (all space used)
	for y in range(1, H, 2):
		for x in range(1, W, 2):
			if tiles[_i(x, y)] == WALL:
				_grow_maze(Vector2i(x, y))

	_connect_regions()
	_braid_some_dead_ends()
	_make_entrance_and_exit()

	player = entrance
	player_draw = _cell_center(player)
	path.clear()
	won = false
	queue_redraw()


func _place_rooms() -> void:
	var attempts := 0
	while rooms.size() < ROOM_COUNT and attempts < 10000:
		attempts += 1
		var rw := rng.randi_range(ROOM_MIN / 2, ROOM_MAX_W / 2) * 2 + 1
		var rh := rng.randi_range(ROOM_MIN / 2, ROOM_MAX_H / 2) * 2 + 1
		var rx := rng.randi_range(0, (W - 2 - rw) / 2) * 2 + 1
		var ry := rng.randi_range(0, (H - 2 - rh) / 2) * 2 + 1
		var r := Rect2i(rx, ry, rw, rh)

		var overlaps := false
		for other in rooms:
			if other.grow(2).intersects(r):   # keep a corridor between rooms
				overlaps = true
				break
		if overlaps:
			continue

		rooms.append(r)
		var id := _new_region()
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				_carve(Vector2i(x, y), id)
				is_room[_i(x, y)] = 1

	if rooms.size() < ROOM_COUNT:
		push_warning("Only placed %d rooms - grid may be too small." % rooms.size())

	# Pick half of the rooms to have exactly one doorway
	var ids: Array[int] = []
	for n in rooms.size():
		ids.append(n)
	for k in range(ids.size() - 1, 0, -1):
		var j := rng.randi_range(0, k)
		var t := ids[k]; ids[k] = ids[j]; ids[j] = t
	for n in rooms.size() / 2:
		single_door_rooms[ids[n]] = true


## Recursive-backtracker corridor generator (steps of 2 = 90-degree turns).
func _grow_maze(start: Vector2i) -> void:
	var id := _new_region()
	_carve(start, id)
	var stack: Array[Vector2i] = [start]
	var last_dir := Vector2i.ZERO

	while not stack.is_empty():
		var cell: Vector2i = stack.back()
		var open: Array[Vector2i] = []
		for d in DIRS:
			var n := cell + d * 2
			if _is_inner(n) and tiles[_i(n.x, n.y)] == WALL:
				open.append(d)

		if open.is_empty():
			stack.pop_back()
			last_dir = Vector2i.ZERO
			continue

		var d: Vector2i
		if last_dir in open and rng.randf() < WINDING:
			d = last_dir
		else:
			d = open[rng.randi() % open.size()]

		_carve(cell + d, id)
		_carve(cell + d * 2, id)
		stack.append(cell + d * 2)
		last_dir = d


## Opens doors so everything is connected.
## Pass 1: connect everything except single-door rooms (spanning tree + a few extras).
## Pass 2: give each single-door room exactly one door.
## Pass 3: safety net in case anything is still cut off.
func _connect_regions() -> void:
	uf_parent.clear()
	for n in region_count:
		uf_parent.append(n)

	var connectors: Array[Vector2i] = []
	var conn_regions: Array[Vector2i] = []
	for y in range(1, H - 1):
		for x in range(1, W - 1):
			if tiles[_i(x, y)] != WALL:
				continue
			var a := -1
			var b := -1
			if tiles[_i(x - 1, y)] == FLOOR and tiles[_i(x + 1, y)] == FLOOR:
				a = regions[_i(x - 1, y)]; b = regions[_i(x + 1, y)]
			elif tiles[_i(x, y - 1)] == FLOOR and tiles[_i(x, y + 1)] == FLOOR:
				a = regions[_i(x, y - 1)]; b = regions[_i(x, y + 1)]
			if a != -1 and a != b:
				connectors.append(Vector2i(x, y))
				conn_regions.append(Vector2i(a, b))

	for k in range(connectors.size() - 1, 0, -1):
		var j := rng.randi_range(0, k)
		var tc := connectors[k]; connectors[k] = connectors[j]; connectors[j] = tc
		var tr := conn_regions[k]; conn_regions[k] = conn_regions[j]; conn_regions[j] = tr

	# Pass 1
	for k in connectors.size():
		var a := conn_regions[k].x
		var b := conn_regions[k].y
		if single_door_rooms.has(a) or single_door_rooms.has(b):
			continue
		var c := connectors[k]
		if _uf_find(a) != _uf_find(b):
			_open_door(c, a)
			_uf_union(a, b)
		elif rng.randf() < EXTRA_DOOR_CHANCE and not _door_nearby(c):
			_open_door(c, a)

	# Pass 2
	var done := {}
	for k in connectors.size():
		var a := conn_regions[k].x
		var b := conn_regions[k].y
		var room := a if single_door_rooms.has(a) else (b if single_door_rooms.has(b) else -1)
		if room == -1 or done.has(room):
			continue
		_open_door(connectors[k], a)
		_uf_union(a, b)
		done[room] = true

	# Pass 3 (rarely does anything)
	for k in connectors.size():
		var a := conn_regions[k].x
		var b := conn_regions[k].y
		if _uf_find(a) != _uf_find(b):
			_open_door(connectors[k], a)
			_uf_union(a, b)


## Connect some corridor dead ends to a neighbouring corridor so only
## "some" dead ends remain. Never touches rooms, so door counts stay intact.
func _braid_some_dead_ends() -> void:
	for y in range(1, H, 2):
		for x in range(1, W, 2):
			var c := Vector2i(x, y)
			if is_room[_i(x, y)] or _floor_neighbors(c) != 1:
				continue
			if rng.randf() > BRAID_CHANCE:
				continue
			var options: Array[Vector2i] = []
			for d in DIRS:
				var wpos := c + d
				var n := c + d * 2
				if _is_inner(n) and tiles[_i(wpos.x, wpos.y)] == WALL \
						and tiles[_i(n.x, n.y)] == FLOOR and not is_room[_i(n.x, n.y)]:
					options.append(wpos)
			if not options.is_empty():
				_carve(options[rng.randi() % options.size()], regions[_i(x, y)])


## Entrance/exit open onto corridor cells (never into a room, so a
## single-door room keeps exactly one doorway).
func _make_entrance_and_exit() -> void:
	entrance = Vector2i(1, _random_edge_row(1))
	exit_pos = Vector2i(W - 2, _random_edge_row(W - 2))
	tiles[_i(0, entrance.y)] = FLOOR
	tiles[_i(W - 1, exit_pos.y)] = FLOOR


func _random_edge_row(x: int) -> int:
	var candidates: Array[int] = []
	for y in range(1, H, 2):
		if not is_room[_i(x, y)]:
			candidates.append(y)
	if candidates.is_empty():
		return 1
	return candidates[rng.randi() % candidates.size()]


# ---------------- Generation helpers ----------------
func _i(x: int, y: int) -> int:
	return y * W + x

func _in_bounds(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < W and p.y < H

func _is_inner(p: Vector2i) -> bool:
	return p.x > 0 and p.y > 0 and p.x < W - 1 and p.y < H - 1

func _is_cell(p: Vector2i) -> bool:
	return p.x % 2 == 1 and p.y % 2 == 1

func _new_region() -> int:
	region_count += 1
	return region_count - 1

func _carve(p: Vector2i, id: int) -> void:
	tiles[_i(p.x, p.y)] = FLOOR
	regions[_i(p.x, p.y)] = id

func _open_door(p: Vector2i, id: int) -> void:
	_carve(p, id)
	is_door[_i(p.x, p.y)] = 1

func _door_nearby(p: Vector2i) -> bool:
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var q := p + Vector2i(dx, dy)
			if _in_bounds(q) and is_door[_i(q.x, q.y)]:
				return true
	return false

func _floor_neighbors(p: Vector2i) -> int:
	var count := 0
	for d in DIRS:
		var q := p + d
		if _in_bounds(q) and tiles[_i(q.x, q.y)] == FLOOR:
			count += 1
	return count

func _uf_find(a: int) -> int:
	while uf_parent[a] != a:
		uf_parent[a] = uf_parent[uf_parent[a]]
		a = uf_parent[a]
	return a

func _uf_union(a: int, b: int) -> void:
	uf_parent[_uf_find(a)] = _uf_find(b)


# =====================================================================
#  MOVEMENT & INPUT  (player always stands on a cell; one step = one cell)
# =====================================================================
func _process(delta: float) -> void:
	if not won:
		_handle_arrow_keys(delta)
		_follow_path(delta)
	player_draw = player_draw.lerp(_cell_center(player), minf(1.0, delta * 20.0))
	queue_redraw()


func _handle_arrow_keys(delta: float) -> void:
	var d := Vector2i.ZERO
	if Input.is_action_pressed("ui_left"): d = Vector2i.LEFT
	elif Input.is_action_pressed("ui_right"): d = Vector2i.RIGHT
	elif Input.is_action_pressed("ui_up"): d = Vector2i.UP
	elif Input.is_action_pressed("ui_down"): d = Vector2i.DOWN

	if d == Vector2i.ZERO:
		move_timer = 0.0
		return

	path.clear()
	move_timer -= delta
	if move_timer <= 0.0:
		_try_step(d)
		move_timer = MOVE_DELAY


func _follow_path(delta: float) -> void:
	if path.is_empty():
		return
	step_timer -= delta
	if step_timer <= 0.0:
		player = path.pop_front()
		step_timer = STEP_TIME
		_check_exit()


func _try_step(d: Vector2i) -> void:
	var between := player + d
	var n := player + d * 2
	if _in_bounds(n) and tiles[_i(between.x, between.y)] == FLOOR and tiles[_i(n.x, n.y)] == FLOOR:
		player = n
		_check_exit()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		generate()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if won:
			return
		var p := _los_path(player, _mouse_cell())
		if not p.is_empty():
			path = p
			step_timer = 0.0


## Cells from `from` to `to` if they share a row or column with no wall
## between them (line of sight). Empty array otherwise.
func _los_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if to == from or not _in_bounds(to) or not _is_cell(to):
		return result
	if from.x != to.x and from.y != to.y:
		return result
	var d := Vector2i(signi(to.x - from.x), signi(to.y - from.y))
	var cur := from
	while cur != to:
		var between := cur + d
		if tiles[_i(between.x, between.y)] != FLOOR:
			return [] as Array[Vector2i]
		cur += d * 2
		result.append(cur)
	return result


func _check_exit() -> void:
	if player == exit_pos and not won:
		won = true
		path.clear()
		await get_tree().create_timer(1.5).timeout
		generate()


# =====================================================================
#  DRAWING  (odd index = cell size, even index = thin wall size)
# =====================================================================
func _axis_pos(i: int) -> float:
	return (i / 2) * (CELL + WALL_T) + (WALL_T if i % 2 == 1 else 0)

func _axis_size(i: int) -> float:
	return CELL if i % 2 == 1 else WALL_T

func _total_size() -> Vector2:
	return Vector2((W / 2) * (CELL + WALL_T) + WALL_T, (H / 2) * (CELL + WALL_T) + WALL_T)

func _origin() -> Vector2:
	return ((get_viewport_rect().size - _total_size()) / 2.0).floor()

func _tile_rect(p: Vector2i) -> Rect2:
	return Rect2(_origin() + Vector2(_axis_pos(p.x), _axis_pos(p.y)),
			Vector2(_axis_size(p.x), _axis_size(p.y)))

func _cell_center(p: Vector2i) -> Vector2:
	return _tile_rect(p).get_center()

func _axis_index(v: float) -> int:
	var k := floori(v / (CELL + WALL_T))
	var rem := v - k * (CELL + WALL_T)
	return 2 * k + (1 if rem >= WALL_T else 0)

func _mouse_cell() -> Vector2i:
	var lp := get_local_mouse_position() - _origin()
	if lp.x < 0 or lp.y < 0:
		return Vector2i(-1, -1)
	return Vector2i(_axis_index(lp.x), _axis_index(lp.y))   # walls give even indices -> ignored


func _draw() -> void:
	draw_rect(Rect2(_origin(), _total_size()), COL_WALL)

	for y in H:
		for x in W:
			var idx := _i(x, y)
			if tiles[idx] != FLOOR:
				continue
			var col := COL_CORRIDOR
			if is_door[idx]:
				col = COL_DOOR
			elif is_room[idx]:
				col = COL_ROOM_SINGLE if single_door_rooms.has(regions[idx]) else COL_ROOM
			draw_rect(_tile_rect(Vector2i(x, y)), col)

	draw_rect(_tile_rect(entrance), COL_ENTRANCE)
	draw_rect(_tile_rect(Vector2i(0, entrance.y)), COL_ENTRANCE)
	draw_rect(_tile_rect(exit_pos), COL_EXIT)
	draw_rect(_tile_rect(Vector2i(W - 1, exit_pos.y)), COL_EXIT)

	# Highlight where a click would take you
	if not won:
		var hover := _los_path(player, _mouse_cell())
		var prev := player
		for p in hover:
			draw_rect(_tile_rect((prev + p) / 2), COL_HOVER)
			draw_rect(_tile_rect(p), COL_HOVER)
			prev = p

	# Player icon
	draw_circle(player_draw, CELL * 0.4, Color.BLACK)
	draw_circle(player_draw, CELL * 0.33, COL_PLAYER)
	draw_circle(player_draw + Vector2(-CELL * 0.1, -CELL * 0.1), CELL * 0.08, Color.WHITE)

	# HUD
	var font := ThemeDB.fallback_font
	var o := _origin()
	draw_string(font, o + Vector2(0, -8), "DungeonMaze  -  Arrows or click to move  -  R: new maze",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 16, COL_TEXT)
	if won:
		var center := o + _total_size() / 2.0
		draw_rect(Rect2(center - Vector2(150, 35), Vector2(300, 60)), Color(0, 0, 0, 0.75))
		draw_string(font, center + Vector2(-150, 8), "You escaped!",
				HORIZONTAL_ALIGNMENT_CENTER, 300, 28, COL_TEXT)
