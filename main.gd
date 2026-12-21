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

# ---------------- NPC settings ----------------
const PORTRAIT_DIR := "res://portraits/NPC"
const RESTORATION_CSV := "res://restoration.csv"
const ENTICEMENTS_CSV := "res://enticements.csv"
const NPC_COUNT := 5
const NPC_LEVEL := 1               # all restorers are level 1 for now
const PRICE_VARIATION := 0.15      # each restorer charges +/-15% of the base price
const MONSTER_DIR := "res://portraits/Monsters"
const MONSTER_COUNT := 5
const THUMB := 48             # thumbnail size in pixels
const IMAGE_EXTS := ["png", "jpg", "jpeg", "webp", "svg", "bmp", "tga"]

# ---------------- Vitality ----------------
const VIT_START_MIN := 60
const VIT_START_MAX := 70
const VIT_MAX := 100
const RESTORE_SPREAD := 0.25

# ---------------- Gold ----------------
const GOLD_START_MIN := 100
const GOLD_START_MAX := 150
const COST_PER_LEVEL := 3     # gold per point of average Vitality restored (15-25 range -> 20 * 3 = 60 gold)  # a level-20 item restores 15-25 (unless the CSV has min/max columns)

const WALL := 0
const FLOOR := 1
const DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
const AXES: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN]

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

# NPC state
var portraits: Array[Dictionary] = []     # {tex, name}
var restorations: Array[Dictionary] = []  # {text, level, has_level, food, w}
var enticements: Array[Dictionary] = []   # {text, level, has_level, food, w}
var npcs: Array[Dictionary] = []          # {portrait, room, benefit, enticement, level, price_mult}
var monster_pics: Array[Dictionary] = []  # {tex, name}
var monsters: Array[Dictionary] = []      # {portrait, room}
var last_near_room := -1                  # room the player was last in/at the door of
var door_front := {}                      # corridor cell in front of a door -> room id
var vitality := 0
var gold := 0
var popup_npc: Dictionary = {}
var toast_text := ""
var toast_time := 0.0

# Popup UI
var popup_root: ColorRect
var popup_name: Label
var popup_image: TextureRect
var popup_benefit: Label
var popup_entice: Label
var popup_range: Label
var popup_accept: Button
var popup_sub: Label
var popup_decline: Button


func _ready() -> void:
	RenderingServer.set_default_clear_color(COL_BG)
	_build_popup()
	portraits = _load_portraits(PORTRAIT_DIR)
	monster_pics = _load_portraits(MONSTER_DIR)
	restorations = _load_weighted_csv(RESTORATION_CSV)
	enticements = _load_weighted_csv(ENTICEMENTS_CSV)
	rng.randomize()
	vitality = rng.randi_range(VIT_START_MIN, VIT_START_MAX)   # kept across new mazes
	gold = rng.randi_range(GOLD_START_MIN, GOLD_START_MAX)       # kept across new mazes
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

	_build_door_fronts()
	_place_npcs()
	_close_popup()

	player = entrance
	player_draw = _cell_center(player)
	path.clear()
	won = false
	last_near_room = -1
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
	if not won and not popup_root.visible:
		_handle_arrow_keys(delta)
		_follow_path(delta)
	player_draw = player_draw.lerp(_cell_center(player), minf(1.0, delta * 20.0))
	toast_time = maxf(0.0, toast_time - delta)
	if not won and not popup_root.visible:
		_check_monster_encounter()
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
	if popup_root.visible:
		if event.is_action_pressed("ui_cancel"):
			_close_popup()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		generate()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if won:
			return
		# Clicking a visible portrait opens it
		var mouse := get_local_mouse_position()
		for npc in npcs:
			if _npc_visible(npc) and _npc_thumb_rect(npc).has_point(mouse):
				_open_popup(npc)
				return
		for m in monsters:
			if _npc_visible(m) and _npc_thumb_rect(m).has_point(mouse):
				_open_monster_popup(m)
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

	# NPC thumbnails (only when the player is in the room or at its doorway)
	for npc in npcs:
		if not _npc_visible(npc):
			continue
		var box := _npc_thumb_rect(npc)
		var tex: Texture2D = npc.portrait.tex
		draw_rect(box.grow(2), Color("c9a44c"))
		draw_rect(box, Color("1e1924"))
		draw_texture_rect(tex, _fit_rect(tex.get_size(), box), false)
	for m in monsters:
		if not _npc_visible(m):
			continue
		var mbox := _npc_thumb_rect(m)
		var mtex: Texture2D = m.portrait.tex
		draw_rect(mbox.grow(2), Color("d04040"))
		draw_rect(mbox, Color("1e1924"))
		draw_texture_rect(mtex, _fit_rect(mtex.get_size(), mbox), false)

	# Player icon
	draw_circle(player_draw, CELL * 0.4, Color.BLACK)
	draw_circle(player_draw, CELL * 0.33, COL_PLAYER)
	draw_circle(player_draw + Vector2(-CELL * 0.1, -CELL * 0.1), CELL * 0.08, Color.WHITE)

	# HUD
	var font := ThemeDB.fallback_font
	var o := _origin()
	draw_string(font, o + Vector2(0, -8), "DungeonMaze  -  Arrows or click to move  -  Click a portrait to meet them  -  R: new maze",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 16, COL_TEXT)
	# Vitality bar (top right)
	var bar := Rect2(o + Vector2(_total_size().x - 200, -26), Vector2(200, 18))
	var frac := float(vitality) / VIT_MAX
	draw_rect(bar, Color("2a2430"))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), Color("4fbf6a").lerp(Color("d04040"), 1.0 - frac))
	draw_rect(bar, COL_TEXT, false, 1.0)
	draw_string(font, bar.position + Vector2(-140, 14), "Vitality %d / %d" % [vitality, VIT_MAX],
			HORIZONTAL_ALIGNMENT_RIGHT, 130, 16, COL_TEXT)
	draw_string(font, bar.position + Vector2(-280, 14), "Gold %d" % gold,
			HORIZONTAL_ALIGNMENT_RIGHT, 120, 16, Color("e8c56a"))
	if toast_time > 0.0:
		draw_string(font, bar.position + Vector2(0, 40), toast_text,
				HORIZONTAL_ALIGNMENT_CENTER, 200, 18, Color(0.45, 0.9, 0.55, minf(1.0, toast_time)))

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
			"level": NPC_LEVEL,
			"price_mult": rng.randf_range(1.0 - PRICE_VARIATION, 1.0 + PRICE_VARIATION),
		})

	# Monsters go in rooms that have no restorer
	monsters.clear()
	var mpics := monster_pics.duplicate()
	_shuffle(mpics)
	var free_rooms := room_ids.slice(count)
	for n in mini(MONSTER_COUNT, mini(free_rooms.size(), mpics.size())):
		monsters.append({"portrait": mpics[n], "room": free_rooms[n]})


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


## Room the player is inside or standing at the doorway of (-1 = none).
func _near_room() -> int:
	var idx := _i(player.x, player.y)
	if is_room[idx]:
		return regions[idx]
	return door_front.get(player, -1)


## Visible when the player is inside the NPC's/monster's room or at its doorway.
func _npc_visible(npc: Dictionary) -> bool:
	var room_id: int = npc.room
	return _near_room() == room_id


## Each time the player arrives at (or enters) a monster's room, show it.
func _check_monster_encounter() -> void:
	var near := _near_room()
	if near == last_near_room:
		return
	last_near_room = near
	if near == -1:
		return
	for m in monsters:
		if m.room == near:
			_open_monster_popup(m)
			return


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

	popup_sub = Label.new()
	popup_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	popup_sub.add_theme_font_size_override("font_size", 17)
	popup_sub.add_theme_color_override("font_color", Color("a99a7c"))
	box.add_child(popup_sub)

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

	popup_range = Label.new()
	popup_range.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	popup_range.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	popup_range.add_theme_font_size_override("font_size", 18)
	popup_range.add_theme_color_override("font_color", COL_TEXT)
	box.add_child(popup_range)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 16)
	box.add_child(buttons)

	popup_accept = Button.new()
	popup_accept.text = "  Accept  "
	popup_accept.pressed.connect(_accept_offer)
	buttons.add_child(popup_accept)

	popup_decline = Button.new()
	popup_decline.text = "  Decline  "
	popup_decline.pressed.connect(_close_popup)
	buttons.add_child(popup_decline)

	popup_root.hide()


func _open_popup(npc: Dictionary) -> void:
	_set_popup_image(npc.portrait.tex)
	popup_sub.text = "Restorer  -  Level %d" % npc.level
	for c in [popup_benefit, popup_entice, popup_range, popup_accept]:
		c.show()
	popup_decline.text = "  Decline  "

	popup_name.text = npc.portrait.name
	popup_benefit.text = _benefit_text(npc.benefit)
	var ent: Dictionary = npc.enticement
	popup_entice.text = ("\"%s\"" % ent.text) if not ent.is_empty() else ""
	_fill_offer(npc)
	path.clear()
	popup_root.show()


## Monster encounter: just the big picture and name.
func _open_monster_popup(m: Dictionary) -> void:
	_set_popup_image(m.portrait.tex)
	popup_name.text = m.portrait.name
	popup_sub.text = "Monster"
	for c in [popup_benefit, popup_entice, popup_range, popup_accept]:
		c.hide()
	popup_decline.text = "  Continue  "
	popup_npc = {}
	path.clear()
	popup_root.show()


func _set_popup_image(tex: Texture2D) -> void:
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
	popup_range.custom_minimum_size.x = text_w


func _fill_offer(npc: Dictionary) -> void:
	popup_npc = npc
	var r := _restore_range(npc.benefit)
	var room := VIT_MAX - vitality
	var lines := "Vitality now: %d / %d\n" % [vitality, VIT_MAX]
	if npc.benefit.is_empty():
		lines += "Nothing to restore."
	elif room <= 0:
		lines += "Would restore %d - %d, but your Vitality is already full." % [r.x, r.y]
	elif r.y > room:
		lines += "Would restore %d - %d Vitality\n(only +%d - %d fits under the max of %d; full price still applies)" % [
				r.x, r.y, mini(r.x, room), room, VIT_MAX]
	else:
		lines += "Would restore %d - %d Vitality  ->  %d - %d / %d" % [
				r.x, r.y, vitality + r.x, vitality + r.y, VIT_MAX]
	var price := _price(npc)
	if not npc.benefit.is_empty():
		lines += "\nCost: %d gold   (you have %d)" % [price, gold]
		if gold < price:
			lines += "\nYou can't afford this."
	popup_range.text = lines
	popup_accept.text = "  Buy for %d gold  " % price
	popup_accept.disabled = npc.benefit.is_empty() or room <= 0 or gold < price


## Min/max Vitality this benefit restores (before capping at VIT_MAX).
func _restore_range(b: Dictionary) -> Vector2i:
	if b.is_empty():
		return Vector2i.ZERO
	if b.get("has_range", false):
		var a := roundi(b.min)
		return Vector2i(a, maxi(a, roundi(b.max)))
	var level: float = b.level
	var lo := maxi(1, roundi(level * (1.0 - RESTORE_SPREAD)))
	var hi := maxi(lo, roundi(level * (1.0 + RESTORE_SPREAD)))
	return Vector2i(lo, hi)


func _accept_offer() -> void:
	if popup_npc.is_empty():
		return
	var r := _restore_range(popup_npc.benefit)
	var price := _price(popup_npc)
	if gold < price:
		return
	gold -= price
	var before := vitality
	vitality = mini(VIT_MAX, vitality + rng.randi_range(r.x, r.y))
	toast_text = "+%d Vitality  -%d gold" % [vitality - before, price]
	toast_time = 2.5
	_close_popup()            # the restorer stays in its room; you can buy again


## Price = average Vitality restored x COST_PER_LEVEL x this restorer's markup.
func _price(npc: Dictionary) -> int:
	var b: Dictionary = npc.get("benefit", {})
	if b.is_empty():
		return 0
	var r := _restore_range(b)
	var mult: float = npc.get("price_mult", 1.0)
	return maxi(1, roundi((r.x + r.y) / 2.0 * COST_PER_LEVEL * mult))


func _benefit_text(b: Dictionary) -> String:
	if b.is_empty():
		return "(no restoration.csv data found)"
	var kind: String = "Food" if b.food else "Restorative"
	return "%s: %s" % [kind, b.text]


func _close_popup() -> void:
	popup_npc = {}
	if popup_root:
		popup_root.hide()


func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_close_popup()


# =====================================================================
#  Loading portraits and CSV data
# =====================================================================
func _load_portraits(folder: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var dir := DirAccess.open(folder)
	if dir == null:
		push_warning("Portrait folder not found: " + folder)
		return out
	var seen := {}
	for f in dir.get_files():
		# Exported games list "x.png.import"/".remap" instead of "x.png"
		var file: String = f.trim_suffix(".import").trim_suffix(".remap")
		if seen.has(file) or not IMAGE_EXTS.has(file.get_extension().to_lower()):
			continue
		seen[file] = true
		var p := folder + "/" + file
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
		push_warning("No images found in " + folder)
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
	# Optional explicit range columns ("min"/"max" in the header)
	var min_col := -1
	var max_col := -1
	for c in numeric:
		var h := _cell(header, c).to_lower()
		if min_col == -1 and h.contains("min"):
			min_col = c
		elif max_col == -1 and h.contains("max"):
			max_col = c
	if min_col == -1 or max_col == -1:
		min_col = -1
		max_col = -1

	var level_col := -1
	for c in numeric:
		if c == min_col or c == max_col:
			continue
		var h := _cell(header, c).to_lower()
		for key in ["level", "vital", "value", "point", "strength", "amount", "power", "restore"]:
			if h.contains(key):
				level_col = c
				break
		if level_col != -1:
			break
	if level_col == -1:
		for c in numeric:
			if c != min_col and c != max_col:
				level_col = c
				break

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
		var lo: float = _cell(r, min_col).to_float() if min_col != -1 else 0.0
		var hi: float = _cell(r, max_col).to_float() if max_col != -1 else 0.0
		if level_col == -1 and min_col != -1:
			level = (lo + hi) / 2.0   # weight by the average when only min/max exist
		var cat: String = _cell(r, cat_col).to_lower() if cat_col != -1 else ""
		var food := cat.contains("food") and not (cat.contains("non") or cat.contains("not"))
		out.append({
			"text": text,
			"level": level,
			"has_level": level_col != -1 or min_col != -1,
			"has_range": min_col != -1,
			"min": lo,
			"max": hi,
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
