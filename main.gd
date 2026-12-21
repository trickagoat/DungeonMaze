extends Node2D
## DungeonMaze - random 2D maze with rooms (Godot 4.x)
<<<<<<< HEAD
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

# ---------------- NPC settings ----------------
const PORTRAIT_DIR := "res://portraits/NPC"
const RESTORATION_CSV := "res://restoration.csv"
const ENTICEMENTS_CSV := "res://enticements.csv"
const NPC_COUNT := 5
const THUMB := 48             # thumbnail size in pixels
const IMAGE_EXTS := ["png", "jpg", "jpeg", "webp", "svg", "bmp", "tga"]
=======
## - Every tile is used: rooms first, then corridors fill ALL remaining space
## - 10 rectangular rooms, corridors with 90-degree turns only
## - One entrance (left edge, green) and one exit (right edge, red)
## - Some dead ends (BRAID_CHANCE controls how many get looped closed)
## - Move with arrow keys, or click a tile in a straight, unobstructed line
## - R = new maze. Reaching the exit generates a new maze automatically.

# ---------------- Settings ----------------
const W := 63                 # grid width in tiles (must be odd)
const H := 39                 # grid height in tiles (must be odd)
const TILE := 20              # pixel size of one tile
const ROOM_COUNT := 10
const ROOM_MIN := 3           # room size limits (odd numbers)
const ROOM_MAX_W := 9
const ROOM_MAX_H := 7
const WINDING := 0.35         # 0 = twisty corridors, 1 = long straight corridors
const BRAID_CHANCE := 0.55    # chance a dead end gets connected into a loop (0 = many dead ends)
const EXTRA_DOOR_CHANCE := 0.08  # chance a room gets an additional door
const MOVE_DELAY := 0.09      # seconds between steps while an arrow key is held
const STEP_TIME := 0.045      # seconds per tile when walking to a clicked point
>>>>>>> c4dbdc66b74a3eb510270295f5d7207d545f7368

const WALL := 0
const FLOOR := 1
const DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
<<<<<<< HEAD
const AXES: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN]

# Colors
const COL_BG := Color("0d0b10")
const COL_WALL := Color("1a1520")
const COL_CORRIDOR := Color("8a7f6e")
const COL_ROOM := Color("b8a98c")
const COL_ROOM_SINGLE := Color("a99a7c")   # rooms with a single doorway (slightly darker)
const COL_DOOR := Color("c07a3a")
=======

# Colors
const COL_BG := Color("0d0b10")
const COL_WALL := Color("2a2430")
const COL_CORRIDOR := Color("8a7f6e")
const COL_ROOM := Color("b8a98c")
const COL_DOOR := Color("6b4a2e")
>>>>>>> c4dbdc66b74a3eb510270295f5d7207d545f7368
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
<<<<<<< HEAD
var rooms: Array[Rect2i] = []       # room i has region id i
var single_door_rooms := {}         # region id -> true
var region_count := 0
var uf_parent: Array[int] = []

var entrance := Vector2i()          # first cell inside the left opening
var exit_pos := Vector2i()          # last cell before the right opening
=======
var rooms: Array[Rect2i] = []
var region_count := 0
var uf_parent: Array[int] = []

var entrance := Vector2i()
var exit_pos := Vector2i()
>>>>>>> c4dbdc66b74a3eb510270295f5d7207d545f7368
var player := Vector2i()
var player_draw := Vector2()
var path: Array[Vector2i] = []
var move_timer := 0.0
var step_timer := 0.0
var won := false
var rng := RandomNumberGenerator.new()

<<<<<<< HEAD
# NPC state
var portraits: Array[Dictionary] = []     # {tex, name}
var restorations: Array[Dictionary] = []  # {text, level, has_level, food, w}
var enticements: Array[Dictionary] = []   # {text, level, has_level, food, w}
var npcs: Array[Dictionary] = []          # {portrait, room, benefit, enticement}
var door_front := {}                      # corridor cell in front of a door -> room id

# Popup UI
var popup_root: ColorRect
var popup_name: Label
var popup_image: TextureRect
var popup_benefit: Label
var popup_entice: Label


func _ready() -> void:
	RenderingServer.set_default_clear_color(COL_BG)
	_build_popup()
	portraits = _load_portraits()
	restorations = _load_weighted_csv(RESTORATION_CSV)
	enticements = _load_weighted_csv(ENTICEMENTS_CSV)
=======

func _ready() -> void:
	RenderingServer.set_default_clear_color(COL_BG)
>>>>>>> c4dbdc66b74a3eb510270295f5d7207d545f7368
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
<<<<<<< HEAD
	single_door_rooms.clear()
=======
>>>>>>> c4dbdc66b74a3eb510270295f5d7207d545f7368
	region_count = 0

	_place_rooms()

<<<<<<< HEAD
	# Fill every remaining cell with maze corridors (all space used)
=======
	# Fill every remaining odd cell with maze corridors (all space used)
>>>>>>> c4dbdc66b74a3eb510270295f5d7207d545f7368
	for y in range(1, H, 2):
		for x in range(1, W, 2):
			if tiles[_i(x, y)] == WALL:
				_grow_maze(Vector2i(x, y))

	_connect_regions()
	_braid_some_dead_ends()
	_make_entrance_and_exit()

<<<<<<< HEAD
	_build_door_fronts()
	_place_npcs()
	_close_popup()

	player = entrance
	player_draw = _cell_center(player)
=======
	player = entrance
	player_draw = _tile_center(player)
>>>>>>> c4dbdc66b74a3eb510270295f5d7207d545f7368
	path.clear()
	won = false
	queue_redraw()


func _place_rooms() -> void:
	var attempts := 0
	while rooms.size() < ROOM_COUNT and attempts < 10000:
		attempts += 1
<<<<<<< HEAD
=======
		# Odd sizes at odd positions keep rooms aligned with the corridor grid
>>>>>>> c4dbdc66b74a3eb510270295f5d7207d545f7368
		var rw := rng.randi_range(ROOM_MIN / 2, ROOM_MAX_W / 2) * 2 + 1
		var rh := rng.randi_range(ROOM_MIN / 2, ROOM_MAX_H / 2) * 2 + 1
		var rx := rng.randi_range(0, (W - 2 - rw) / 2) * 2 + 1
		var ry := rng.randi_range(0, (H - 2 - rh) / 2) * 2 + 1
		var r := Rect2i(rx, ry, rw, rh)

		var overlaps := false
		for other in rooms:
<<<<<<< HEAD
			if other.grow(2).intersects(r):   # keep a corridor between rooms
=======
			if other.grow(2).intersects(r):   # leave space for a corridor between rooms
>>>>>>> c4dbdc66b74a3eb510270295f5d7207d545f7368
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

<<<<<<< HEAD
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
=======

## Recursive-backtracker corridor generator. Moves in steps of 2 so all
## corridors are 1 tile wide and every turn is 90 degrees.
>>>>>>> c4dbdc66b74a3eb510270295f5d7207d545f7368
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


<<<<<<< HEAD
## Opens doors so everything is connected.
## Pass 1: connect everything except single-door rooms (spanning tree + a few extras).
## Pass 2: give each single-door room exactly one door.
## Pass 3: safety net in case anything is still cut off.
=======
## Opens doors so every room and corridor region joins into one connected
## dungeon (spanning tree via union-find), plus a few optional extra doors.
>>>>>>> c4dbdc66b74a3eb510270295f5d7207d545f7368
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

<<<<<<< HEAD
=======
	# Shuffle (keep the two arrays in sync)
>>>>>>> c4dbdc66b74a3eb510270295f5d7207d545f7368
	for k in range(connectors.size() - 1, 0, -1):
		var j := rng.randi_range(0, k)
		var tc := connectors[k]; connectors[k] = connectors[j]; connectors[j] = tc
		var tr := conn_regions[k]; conn_regions[k] = conn_regions[j]; conn_regions[j] = tr

<<<<<<< HEAD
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
=======
	for k in connectors.size():
		var c := connectors[k]
		var ra := _uf_find(conn_regions[k].x)
		var rb := _uf_find(conn_regions[k].y)
		if ra != rb:
			_open_door(c, conn_regions[k].x)
			uf_parent[ra] = rb
		elif rng.randf() < EXTRA_DOOR_CHANCE and not _door_nearby(c):
			_open_door(c, conn_regions[k].x)


## A perfect maze has lots of dead ends. Connect some of them to a
## neighbouring corridor so only "some" remain. No space is wasted.
>>>>>>> c4dbdc66b74a3eb510270295f5d7207d545f7368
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
<<<<<<< HEAD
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
=======
				var wsel := options[rng.randi() % options.size()]
				_carve(wsel, regions[_i(x, y)])


func _make_entrance_and_exit() -> void:
	var ey := rng.randi_range(0, (H - 3) / 2) * 2 + 1
	var xy := rng.randi_range(0, (H - 3) / 2) * 2 + 1
	entrance = Vector2i(0, ey)
	exit_pos = Vector2i(W - 1, xy)
	tiles[_i(entrance.x, entrance.y)] = FLOOR
	tiles[_i(exit_pos.x, exit_pos.y)] = FLOOR
>>>>>>> c4dbdc66b74a3eb510270295f5d7207d545f7368


# ---------------- Generation helpers ----------------
func _i(x: int, y: int) -> int:
	return y * W + x

func _in_bounds(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < W and p.y < H

func _is_inner(p: Vector2i) -> bool:
	return p.x > 0 and p.y > 0 and p.x < W - 1 and p.y < H - 1

<<<<<<< HEAD
func _is_cell(p: Vector2i) -> bool:
	return p.x % 2 == 1 and p.y % 2 == 1

=======
>>>>>>> c4dbdc66b74a3eb510270295f5d7207d545f7368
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

<<<<<<< HEAD
func _uf_union(a: int, b: int) -> void:
	uf_parent[_uf_find(a)] = _uf_find(b)


# =====================================================================
#  MOVEMENT & INPUT  (player always stands on a cell; one step = one cell)
# =====================================================================
func _process(delta: float) -> void:
	if not won and not popup_root.visible:
		_handle_arrow_keys(delta)
		_follow_path(delta)
	player_draw = player_draw.lerp(_cell_center(player), minf(1.0, delta * 20.0))
=======

# =====================================================================
#  MOVEMENT & INPUT
# =====================================================================
func _process(delta: float) -> void:
	if not won:
		_handle_arrow_keys(delta)
		_follow_path(delta)
	player_draw = player_draw.lerp(_tile_center(player), minf(1.0, delta * 20.0))
>>>>>>> c4dbdc66b74a3eb510270295f5d7207d545f7368
	queue_redraw()


func _handle_arrow_keys(delta: float) -> void:
	var d := Vector2i.ZERO
	if Input.is_action_pressed("ui_left"): d = Vector2i.LEFT
	elif Input.is_action_pressed("ui_right"): d = Vector2i.RIGHT
	elif Input.is_action_pressed("ui_up"): d = Vector2i.UP
	elif Input.is_action_pressed("ui_down"): d = Vector2i.DOWN

	if d == Vector2i.ZERO:
<<<<<<< HEAD
		move_timer = 0.0
		return

	path.clear()
=======
		move_timer = 0.0          # next key press responds instantly
		return

	path.clear()                  # keyboard overrides a click-walk
>>>>>>> c4dbdc66b74a3eb510270295f5d7207d545f7368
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
<<<<<<< HEAD
	var between := player + d
	var n := player + d * 2
	if _in_bounds(n) and tiles[_i(between.x, between.y)] == FLOOR and tiles[_i(n.x, n.y)] == FLOOR:
=======
	var n := player + d
	if _in_bounds(n) and tiles[_i(n.x, n.y)] == FLOOR:
>>>>>>> c4dbdc66b74a3eb510270295f5d7207d545f7368
		player = n
		_check_exit()


func _unhandled_input(event: InputEvent) -> void:
<<<<<<< HEAD
	if popup_root.visible:
		if event.is_action_pressed("ui_cancel"):
			_close_popup()
		return
=======
>>>>>>> c4dbdc66b74a3eb510270295f5d7207d545f7368
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		generate()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if won:
			return
<<<<<<< HEAD
		# Clicking a visible portrait opens it
		var mouse := get_local_mouse_position()
		for npc in npcs:
			if _npc_visible(npc) and _npc_thumb_rect(npc).has_point(mouse):
				_open_popup(npc)
				return
		var p := _los_path(player, _mouse_cell())
=======
		var p := _los_path(player, _mouse_tile())
>>>>>>> c4dbdc66b74a3eb510270295f5d7207d545f7368
		if not p.is_empty():
			path = p
			step_timer = 0.0


<<<<<<< HEAD
## Cells from `from` to `to` if they share a row or column with no wall
## between them (line of sight). Empty array otherwise.
func _los_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if to == from or not _in_bounds(to) or not _is_cell(to):
=======
## Path from `from` to `to` if they share a row or column with only floor
## between them (line of sight). Empty array otherwise.
func _los_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if to == from or not _in_bounds(to) or tiles[_i(to.x, to.y)] != FLOOR:
>>>>>>> c4dbdc66b74a3eb510270295f5d7207d545f7368
		return result
	if from.x != to.x and from.y != to.y:
		return result
	var d := Vector2i(signi(to.x - from.x), signi(to.y - from.y))
	var cur := from
	while cur != to:
<<<<<<< HEAD
		var between := cur + d
		if tiles[_i(between.x, between.y)] != FLOOR:
			return [] as Array[Vector2i]
		cur += d * 2
=======
		cur += d
		if tiles[_i(cur.x, cur.y)] != FLOOR:
			return [] as Array[Vector2i]
>>>>>>> c4dbdc66b74a3eb510270295f5d7207d545f7368
		result.append(cur)
	return result


func _check_exit() -> void:
	if player == exit_pos and not won:
		won = true
		path.clear()
		await get_tree().create_timer(1.5).timeout
		generate()


# =====================================================================
<<<<<<< HEAD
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
=======
#  DRAWING
# =====================================================================
func _origin() -> Vector2:
	return ((get_viewport_rect().size - Vector2(W, H) * TILE) / 2.0).floor()

func _tile_center(p: Vector2i) -> Vector2:
	return _origin() + (Vector2(p) + Vector2(0.5, 0.5)) * TILE

func _mouse_tile() -> Vector2i:
	var lp := (get_local_mouse_position() - _origin()) / TILE
	return Vector2i(floori(lp.x), floori(lp.y))


func _draw() -> void:
	var o := _origin()
	var ts := Vector2(TILE, TILE)
	draw_rect(Rect2(o, Vector2(W, H) * TILE), COL_WALL)
>>>>>>> c4dbdc66b74a3eb510270295f5d7207d545f7368

	for y in H:
		for x in W:
			var idx := _i(x, y)
			if tiles[idx] != FLOOR:
				continue
			var col := COL_CORRIDOR
<<<<<<< HEAD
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

	# NPC thumbnails (only when the player is in the room or at its doorway)
	for npc in npcs:
		if not _npc_visible(npc):
			continue
		var box := _npc_thumb_rect(npc)
		var tex: Texture2D = npc.portrait.tex
		draw_rect(box.grow(2), Color("c9a44c"))
		draw_rect(box, Color("1e1924"))
		draw_texture_rect(tex, _fit_rect(tex.get_size(), box), false)

	# Player icon
	draw_circle(player_draw, CELL * 0.4, Color.BLACK)
	draw_circle(player_draw, CELL * 0.33, COL_PLAYER)
	draw_circle(player_draw + Vector2(-CELL * 0.1, -CELL * 0.1), CELL * 0.08, Color.WHITE)

	# HUD
	var font := ThemeDB.fallback_font
	var o := _origin()
	draw_string(font, o + Vector2(0, -8), "DungeonMaze  -  Arrows or click to move  -  Click a portrait to meet them  -  R: new maze",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 16, COL_TEXT)
	if won:
		var center := o + _total_size() / 2.0
		draw_rect(Rect2(center - Vector2(150, 35), Vector2(300, 60)), Color(0, 0, 0, 0.75))
		draw_string(font, center + Vector2(-150, 8), "You escaped!",
				HORIZONTAL_ALIGNMENT_CENTER, 300, 28, COL_TEXT)


# =====================================================================
#  NPCs: placement and visibility
# =====================================================================
func _place_npcs() -> void:
	npcs.clear()
	var room_ids := []
	for n in rooms.size():
		room_ids.append(n)
	_shuffle(room_ids)
	var pics := portraits.duplicate()
	_shuffle(pics)

	var count := mini(NPC_COUNT, mini(room_ids.size(), pics.size()))
	for n in count:
		var benefit := _pick_weighted(restorations)
		var food: bool = benefit.get("food", false)
		# Food benefits get food enticements, everything else gets non-food ones
		var pool := enticements.filter(func(e): return e.food == food)
		if pool.is_empty():
			pool = enticements
		npcs.append({
			"portrait": pics[n],
			"room": room_ids[n],
			"benefit": benefit,
			"enticement": _pick_weighted(pool),
		})


## Map each corridor cell that sits directly outside a room's door to that room.
func _build_door_fronts() -> void:
	door_front.clear()
	for y in H:
		for x in W:
			if not is_door[_i(x, y)]:
				continue
			var p := Vector2i(x, y)
			for d in AXES:
				var a := p - d
				var b := p + d
				if not (_in_bounds(a) and _in_bounds(b)):
					continue
				var a_room := is_room[_i(a.x, a.y)] == 1
				var b_room := is_room[_i(b.x, b.y)] == 1
				if a_room and not b_room:
					door_front[b] = regions[_i(a.x, a.y)]
				elif b_room and not a_room:
					door_front[a] = regions[_i(b.x, b.y)]


## Visible when the player is inside the NPC's room or standing at its doorway.
func _npc_visible(npc: Dictionary) -> bool:
	var room_id: int = npc.room
	var idx := _i(player.x, player.y)
	if is_room[idx] and regions[idx] == room_id:
		return true
	return door_front.get(player, -1) == room_id


func _npc_thumb_rect(npc: Dictionary) -> Rect2:
	var r: Rect2i = rooms[npc.room]
	var a := _tile_rect(r.position)
	var b := _tile_rect(r.end - Vector2i.ONE)
	var center := (a.position + b.end) / 2.0
	return Rect2(center - Vector2(THUMB, THUMB) / 2.0, Vector2(THUMB, THUMB))


## Largest rect with the texture's aspect ratio that fits inside `box`.
func _fit_rect(tex_size: Vector2, box: Rect2) -> Rect2:
	var s := minf(box.size.x / tex_size.x, box.size.y / tex_size.y)
	var sz := tex_size * s
	return Rect2(box.position + (box.size - sz) / 2.0, sz)


func _shuffle(arr: Array) -> void:
	for k in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, k)
		var t = arr[k]
		arr[k] = arr[j]
		arr[j] = t


## Weighted random pick; each row's weight is 1 / level, so big benefits are rare.
func _pick_weighted(items: Array) -> Dictionary:
	if items.is_empty():
		return {}
	var total := 0.0
	for it in items:
		total += it.w
	var r := rng.randf() * total
	for it in items:
		r -= it.w
		if r <= 0.0:
			return it
	return items.back()


# =====================================================================
#  Popup
# =====================================================================
func _build_popup() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	popup_root = ColorRect.new()
	popup_root.color = Color(0, 0, 0, 0.65)
	popup_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	popup_root.mouse_filter = Control.MOUSE_FILTER_STOP
	popup_root.gui_input.connect(_on_dim_input)
	layer.add_child(popup_root)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup_root.add_child(center)

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("1e1924")
	sb.border_color = Color("c9a44c")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)

	popup_name = Label.new()
	popup_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	popup_name.add_theme_font_size_override("font_size", 30)
	popup_name.add_theme_color_override("font_color", COL_TEXT)
	box.add_child(popup_name)

	popup_image = TextureRect.new()
	popup_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	popup_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box.add_child(popup_image)

	popup_benefit = Label.new()
	popup_benefit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	popup_benefit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	popup_benefit.add_theme_font_size_override("font_size", 22)
	popup_benefit.add_theme_color_override("font_color", Color("6fdc8c"))
	box.add_child(popup_benefit)

	popup_entice = Label.new()
	popup_entice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	popup_entice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	popup_entice.add_theme_font_size_override("font_size", 19)
	popup_entice.add_theme_color_override("font_color", Color("e8c56a"))
	box.add_child(popup_entice)

	var close := Button.new()
	close.text = "Close"
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(_close_popup)
	box.add_child(close)

	popup_root.hide()


func _open_popup(npc: Dictionary) -> void:
	var tex: Texture2D = npc.portrait.tex
	var vp := get_viewport_rect().size
	var size := tex.get_size()
	# Full size, scaled down only if it would not fit on screen with the text
	var s := minf(1.0, minf(vp.x * 0.8 / size.x, vp.y * 0.6 / size.y))
	var disp := (size * s).floor()
	popup_image.texture = tex
	popup_image.custom_minimum_size = disp

	var text_w := maxf(disp.x, 360.0)
	popup_benefit.custom_minimum_size.x = text_w
	popup_entice.custom_minimum_size.x = text_w

	popup_name.text = npc.portrait.name
	popup_benefit.text = _benefit_text(npc.benefit)
	var ent: Dictionary = npc.enticement
	popup_entice.text = ("\"%s\"" % ent.text) if not ent.is_empty() else ""
	path.clear()
	popup_root.show()


func _benefit_text(b: Dictionary) -> String:
	if b.is_empty():
		return "(no restoration.csv data found)"
	var kind: String = "Food" if b.food else "Restorative"
	if b.has_level:
		return "%s: %s  (+%s Vitality)" % [kind, b.text, String.num(b.level)]
	return "%s: %s" % [kind, b.text]


func _close_popup() -> void:
	if popup_root:
		popup_root.hide()


func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_close_popup()


# =====================================================================
#  Loading portraits and CSV data
# =====================================================================
func _load_portraits() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var dir := DirAccess.open(PORTRAIT_DIR)
	if dir == null:
		push_warning("Portrait folder not found: " + PORTRAIT_DIR)
		return out
	var seen := {}
	for f in dir.get_files():
		# Exported games list "x.png.import"/".remap" instead of "x.png"
		var file: String = f.trim_suffix(".import").trim_suffix(".remap")
		if seen.has(file) or not IMAGE_EXTS.has(file.get_extension().to_lower()):
			continue
		seen[file] = true
		var p := PORTRAIT_DIR + "/" + file
		var tex: Texture2D = null
		if ResourceLoader.exists(p):
			tex = load(p) as Texture2D
		if tex == null:   # not imported yet: load the raw image
			var img := Image.load_from_file(ProjectSettings.globalize_path(p))
			if img:
				tex = ImageTexture.create_from_image(img)
		if tex:
			# "old_maggie.png" -> "Old Maggie"
			out.append({"tex": tex, "name": file.get_basename().capitalize()})
	if out.is_empty():
		push_warning("No images found in " + PORTRAIT_DIR)
	return out


## Reads a CSV and works out which column is the text, which is the numeric
## level, and which (if any) is the category (food / non-food).
func _load_weighted_csv(path: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not FileAccess.file_exists(path):
		push_warning("CSV not found: " + path)
		return out
	var f := FileAccess.open(path, FileAccess.READ)
	var rows: Array[PackedStringArray] = []
	while not f.eof_reached():
		var r := f.get_csv_line()
		var empty := true
		for c in r:
			if c.strip_edges() != "":
				empty = false
				break
		if not empty:
			rows.append(r)
	if rows.is_empty():
		return out

	var cols := 0
	for r in rows:
		cols = maxi(cols, r.size())
	var has_header := rows.size() > 1 and not _row_has_number(rows[0]) \
			and (_row_has_number(rows[1]) or _looks_like_header(rows[0]))
	var header: PackedStringArray = rows[0] if has_header else PackedStringArray()
	var data: Array[PackedStringArray] = rows.slice(1) if has_header else rows

	# Numeric columns
	var numeric: Array[int] = []
	for c in cols:
		var any := false
		var all_num := true
		for r in data:
			var v := _cell(r, c)
			if v == "":
				continue
			any = true
			if not v.is_valid_float():
				all_num = false
				break
		if any and all_num:
			numeric.append(c)
	var level_col := -1
	for c in numeric:
		var h := _cell(header, c).to_lower()
		for key in ["level", "vital", "value", "point", "strength", "amount", "power", "restore"]:
			if h.contains(key):
				level_col = c
				break
		if level_col != -1:
			break
	if level_col == -1 and not numeric.is_empty():
		level_col = numeric[0]

	# Category column
	var cat_col := -1
	for c in cols:
		if numeric.has(c):
			continue
		var h := _cell(header, c).to_lower()
		for key in ["categ", "type", "kind", "class", "group"]:
			if h.contains(key):
				cat_col = c
				break
		if cat_col != -1:
			break
	if cat_col == -1:
		for c in cols:
			if numeric.has(c):
				continue
			var distinct := {}
			var mentions_food := false
			for r in data:
				var v := _cell(r, c).to_lower()
				distinct[v] = true
				if v.contains("food"):
					mentions_food = true
			if mentions_food and distinct.size() <= 6:
				cat_col = c
				break

	# Text column: the remaining column with the longest average text
	var text_col := -1
	var best_len := -1.0
	for c in cols:
		if numeric.has(c) or c == cat_col:
			continue
		var total := 0
		for r in data:
			total += _cell(r, c).length()
		var avg := float(total) / maxi(1, data.size())
		if avg > best_len:
			best_len = avg
			text_col = c
	if text_col == -1:
		push_warning("No text column found in " + path)
		return out

	for r in data:
		var text := _cell(r, text_col)
		if text == "":
			continue
		var level: float = _cell(r, level_col).to_float() if level_col != -1 else 1.0
		var cat: String = _cell(r, cat_col).to_lower() if cat_col != -1 else ""
		var food := cat.contains("food") and not (cat.contains("non") or cat.contains("not"))
		out.append({
			"text": text,
			"level": level,
			"has_level": level_col != -1,
			"food": food,
			"w": 1.0 / level if level > 0.0 else 1.0,
		})
	return out


func _cell(r: PackedStringArray, c: int) -> String:
	return r[c].strip_edges() if c >= 0 and c < r.size() else ""

func _row_has_number(r: PackedStringArray) -> bool:
	for c in r:
		if c.strip_edges().is_valid_float():
			return true
	return false

func _looks_like_header(r: PackedStringArray) -> bool:
	for c in r:
		var h: String = c.to_lower()
		for key in ["name", "item", "text", "level", "type", "category", "benefit", "entic", "restor", "vital", "desc"]:
			if h.contains(key):
				return true
	return false
=======
			if is_room[idx]: col = COL_ROOM
			elif is_door[idx]: col = COL_DOOR
			draw_rect(Rect2(o + Vector2(x, y) * TILE, ts), col)

	draw_rect(Rect2(o + Vector2(entrance) * TILE, ts), COL_ENTRANCE)
	draw_rect(Rect2(o + Vector2(exit_pos) * TILE, ts), COL_EXIT)

	# Highlight where a click would take you
	if not won:
		for p in _los_path(player, _mouse_tile()):
			draw_rect(Rect2(o + Vector2(p) * TILE, ts), COL_HOVER)

	# Player icon
	draw_circle(player_draw, TILE * 0.38, Color.BLACK)
	draw_circle(player_draw, TILE * 0.32, COL_PLAYER)
	draw_circle(player_draw + Vector2(-TILE * 0.1, -TILE * 0.1), TILE * 0.08, Color.WHITE)

	# HUD
	var font := ThemeDB.fallback_font
	draw_string(font, o + Vector2(0, -8), "DungeonMaze  -  Arrows or click to move  -  R: new maze",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 16, COL_TEXT)
	if won:
		var msg := "You escaped!"
		var center := o + Vector2(W, H) * TILE / 2.0
		draw_rect(Rect2(center - Vector2(150, 35), Vector2(300, 60)), Color(0, 0, 0, 0.75))
		draw_string(font, center + Vector2(-150, 8), msg, HORIZONTAL_ALIGNMENT_CENTER, 300, 28, COL_TEXT)
>>>>>>> c4dbdc66b74a3eb510270295f5d7207d545f7368
