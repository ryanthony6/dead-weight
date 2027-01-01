class_name Room
extends Node2D
## Tiles of one room: grid, baked picture, wall collision and a flow field that leads to the player.

const T := 16
const MARGIN := 9  ## tiles of solid wall painted outside the room, for wide windows
const WALL := 1
const PROP := 2
const PIT := 3  ## walkers go round it; the anchor and bullets fly over
const FAR := 9999

const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
const RIM := {"wreck": Color("7d5049"), "reef": Color("d97a7e"), "trench": Color("565a94"), "midnight": Color("3f6f8f"), "city": Color("5c9440"), "base": Color("ad8c63"), "atlantis": Color("e0b04c"), "tide": Color("d29a3a")}

var size: Vector2i
var rect: Rect2
var theme := "wreck"
var layout := ""
var prop_cells := {}  ## Vector2i -> &"crate" or &"keg", for World to fill
var marks := {}  ## Vector2i -> layout character, for Terrain and Objective
var has_pits := false
var door_spots: Array[Vector2] = []  ## where the player stands to use each door
var start: Vector2

var _grid: PackedByteArray
var _dist: PackedInt32Array
var _flow_from := Vector2i(-1, -1)
var _open: PackedInt32Array  ## like _dist, but zipping over pits counts
var _open_stale := true


## `plan` comes from Terrain.plan().
func build(plan: Dictionary, depth: int, doors: int) -> void:
	theme = Game.THEMES[depth]
	layout = plan.id
	var rows: Array[String] = plan.rows
	size = Vector2i(rows[0].length() + 2, rows.size() + 3)
	rect = Rect2(T, 2 * T, rows[0].length() * T, rows.size() * T)
	_grid.resize(size.x * size.y)
	_grid.fill(WALL)
	for y in rows.size():
		for x in rows[y].length():
			var c := Vector2i(x + 1, y + 2)
			match rows[y][x]:
				"#": pass
				"o": _grid[_at(c)] = PIT
				".": _grid[_at(c)] = 0
				"c", "k":
					_grid[_at(c)] = 0
					prop_cells[c] = &"crate" if rows[y][x] == "c" else &"keg"
				_:
					_grid[_at(c)] = 0
					marks[c] = rows[y][x]

	start = Vector2(rect.get_center().x, rect.end.y - 20)
	_clear_around(start, 2)
	for i in doors:
		var x := rect.position.x + rect.size.x * (i + 1.0) / (doors + 1.0)
		x = roundf(x / T) * T
		door_spots.append(Vector2(x, rect.position.y))
		_clear_around(door_spots[i] + Vector2(0, 12), 1)
	has_pits = PIT in _grid
	_make_collision()
	if DisplayServer.get_name() != "headless":
		_bake()


func _clear_around(p: Vector2, r: int) -> void:
	var c := cell(p)
	for y in range(c.y - r, c.y + r + 1):
		for x in range(c.x - r - 1, c.x + r + 1):
			var q := Vector2i(x, y)
			if rect.has_point(Vector2(q * T) + Vector2(8, 8)):
				_grid[_at(q)] = 0
				prop_cells.erase(q)
				marks.erase(q)


# ------------------------------------------------------------- grid queries
func _at(c: Vector2i) -> int:
	return c.y * size.x + c.x


func cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / T), floori(p.y / T))


func centre(c: Vector2i) -> Vector2:
	return Vector2(c * T) + Vector2(8, 8)


func value(c: Vector2i) -> int:
	if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y:
		return WALL
	return _grid[_at(c)]


func solid_at(pos: Vector2) -> bool:
	return value(cell(pos)) != 0


func wall_at(pos: Vector2) -> bool:
	return value(cell(pos)) == WALL


func pit_at(pos: Vector2) -> bool:
	return has_pits and value(cell(pos)) == PIT


func set_prop(c: Vector2i, on: bool) -> void:
	_put(c, PROP if on else 0)


func open_pit(c: Vector2i) -> void:
	has_pits = true
	_put(c, PIT)


func close_pit(c: Vector2i) -> void:
	_put(c, 0)
	has_pits = PIT in _grid


func _put(c: Vector2i, v: int) -> void:
	_grid[_at(c)] = v
	_flow_from = Vector2i(-1, -1)
	_open_stale = true


## True when a circle fits here without touching anything solid.
func fits(pos: Vector2, r: float) -> bool:
	for d: Vector2i in DIRS:
		if solid_at(pos + Vector2(d).normalized() * r):
			return false
	return not solid_at(pos)


## Closest place to `pos` where a circle of radius r fits.
func nearest_fit(pos: Vector2, r: float) -> Vector2:
	if fits(pos, r):
		return pos
	for ring in range(1, 48):
		for i in 16:
			var p := pos + Vector2.from_angle(i * TAU / 16.0) * ring * 4.0
			if fits(p, r):
				return p
	return rect.get_center()


func line_clear(a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / 6.0)
	for i in n + 1:
		if solid_at(a.lerp(b, i / float(maxi(n, 1)))):
			return false
	return true


## Like line_clear, but looks over pits.
func sees(a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / 6.0)
	for i in n + 1:
		var v := value(cell(a.lerp(b, i / float(maxi(n, 1)))))
		if v == WALL or v == PROP:
			return false
	return true


# ---------------------------------------------------------------- flow field
func update_flow(target: Vector2) -> void:
	var c := cell(target)
	if c == _flow_from or value(c) != 0:
		return
	_flow_from = c
	_dist = flood(target)


## Walking distance, in tiles, from everywhere to `target`.
func flood(target: Vector2, over_pits := false) -> PackedInt32Array:
	var dist := PackedInt32Array()
	dist.resize(_grid.size())
	dist.fill(FAR)
	var queue: Array[Vector2i] = [cell(target)]
	dist[_at(queue[0])] = 0
	var head := 0
	while head < queue.size():
		var q := queue[head]
		head += 1
		var d := dist[_at(q)] + 1
		for i in 4:
			var n: Vector2i = q + DIRS[i]
			if dist[_at(n)] > d and (value(n) == 0 or (over_pits and value(n) == PIT)):
				dist[_at(n)] = d
				queue.append(n)
	return dist


## False for pockets the diver can't get to. `on_foot` leaves out what only the zip reaches.
func reachable(pos: Vector2, on_foot := false) -> bool:
	if value(cell(pos)) != 0:
		return false
	if on_foot or not has_pits:
		return _dist[_at(cell(pos))] < FAR
	if _open_stale:
		_open_stale = false
		_open = flood(start, true)
	return _open[_at(cell(pos))] < FAR


## Unit vector along the shortest path to the diver.
func flow_dir(pos: Vector2) -> Vector2:
	return downhill(_dist, pos)


func downhill(dist: PackedInt32Array, pos: Vector2) -> Vector2:
	var c := cell(pos)
	var best := FAR if value(c) != 0 else dist[_at(c)]
	var out := Vector2.ZERO
	for d: Vector2i in DIRS:
		var n := c + d
		if value(n) != 0:
			continue
		if d.x != 0 and d.y != 0 and (value(c + Vector2i(d.x, 0)) != 0 or value(c + Vector2i(0, d.y)) != 0):
			continue
		if dist[_at(n)] < best:
			best = dist[_at(n)]
			out = centre(n) - pos
	return out.normalized()


# ----------------------------------------------------------------- collision
func _make_collision() -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var used := {}
	for y in size.y:
		for x in size.x:
			if _grid[_at(Vector2i(x, y))] != WALL or used.has(Vector2i(x, y)):
				continue
			var w := 1
			while x + w < size.x and _grid[_at(Vector2i(x + w, y))] == WALL and not used.has(Vector2i(x + w, y)):
				w += 1
			var h := 1
			while y + h < size.y and _row_is_wall(x, y + h, w, used):
				h += 1
			for j in h:
				for i in w:
					used[Vector2i(x + i, y + j)] = true
			var shape := RectangleShape2D.new()
			shape.size = Vector2(w, h) * T
			var cs := CollisionShape2D.new()
			cs.shape = shape
			cs.position = Vector2(x + w / 2.0, y + h / 2.0) * T
			body.add_child(cs)


func _row_is_wall(x: int, y: int, w: int, used: Dictionary) -> bool:
	for i in w:
		var c := Vector2i(x + i, y)
		if _grid[_at(c)] != WALL or used.has(c):
			return false
	return true


# ------------------------------------------------------------------- picture
func _bake() -> void:
	var sheet := Art.tex("tiles_" + theme).get_image()
	if sheet.is_compressed():
		sheet.decompress()
	sheet.convert(Image.FORMAT_RGBA8)
	var img := Image.create_empty((size.x + MARGIN * 2) * T, (size.y + MARGIN * 2) * T, false, Image.FORMAT_RGBA8)
	var rim: Color = RIM[theme]
	for y in range(-MARGIN, size.y + MARGIN):
		for x in range(-MARGIN, size.x + MARGIN):
			var c := Vector2i(x, y)
			var at := (c + Vector2i(MARGIN, MARGIN)) * T
			var is_wall := value(c) == WALL
			var tile: Vector2i
			if not is_wall:
				tile = Vector2i(randi() % 4 if randf() < 0.95 else 4 + randi() % 4, 0)
			elif value(c + Vector2i.DOWN) != WALL:
				tile = Vector2i(4 if randf() < 0.85 else 5 + randi() % 3, 1)
			else:
				tile = Vector2i(posmod(x * 5 + y * 11, 4), 1)
			img.blit_rect(sheet, Rect2i(tile * T, Vector2i(T, T)), at)
			if is_wall:
				_paint_wall_edges(img, c, at, rim)
			else:
				if randf() < (0.11 if _by_wall(c) else 0.012):
					img.blend_rect(sheet, Rect2i(Vector2i(randi() % 8, 2) * T, Vector2i(T, T)), at)
				_paint_shadow(img, c, at)
	var pic := Sprite2D.new()
	pic.texture = ImageTexture.create_from_image(img)
	pic.centered = false
	pic.position = Vector2(-MARGIN, -MARGIN) * T
	add_child(pic)


func _by_wall(c: Vector2i) -> bool:
	for i in 4:
		if value(c + DIRS[i]) == WALL:
			return true
	return false


func _paint_wall_edges(img: Image, c: Vector2i, at: Vector2i, rim: Color) -> void:
	var face := value(c + Vector2i.DOWN) != WALL
	if value(c + Vector2i.UP) != WALL:
		_tint(img, Rect2i(at, Vector2i(T, 1)), rim, 0.85)
	if value(c + Vector2i.LEFT) != WALL and not face:
		_tint(img, Rect2i(at, Vector2i(1, T)), rim, 0.6)
	if value(c + Vector2i.RIGHT) != WALL and not face:
		_tint(img, Rect2i(at + Vector2i(T - 1, 0), Vector2i(1, T)), Color.BLACK, 0.35)
	# the far outside fades to black
	var out := maxi(maxi(-c.x, c.x - size.x + 1), maxi(-c.y, c.y - size.y + 1))
	if out > 0:
		_tint(img, Rect2i(at, Vector2i(T, T)), Color("06070f"), clampf(out * 0.22, 0.0, 1.0))


func _paint_shadow(img: Image, c: Vector2i, at: Vector2i) -> void:
	if value(c + Vector2i.UP) == WALL:
		for i in 7:
			_tint(img, Rect2i(at + Vector2i(0, i), Vector2i(T, 1)), Art.INK, 0.5 - i * 0.065)
	if value(c + Vector2i.LEFT) == WALL:
		for i in 3:
			_tint(img, Rect2i(at + Vector2i(i, 0), Vector2i(1, T)), Art.INK, 0.3 - i * 0.08)


func _tint(img: Image, r: Rect2i, color: Color, amount: float) -> void:
	var wash := Image.create_empty(r.size.x, r.size.y, false, Image.FORMAT_RGBA8)
	wash.fill(Color(color, amount))
	img.blend_rect(wash, Rect2i(Vector2i.ZERO, r.size), r.position)
