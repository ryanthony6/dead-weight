extends Feature
## Rows of holes in the floor. Now and then a band of them lights up, the spears come out, and the next band follows, across the
## whole room and always the same way. Three bands of four are safe, so there is always one to step to. They take anyone, not only the diver.

const BAND := 2  ## tiles
const BANDS := 4  ## until the pattern repeats
const LAPS := 2  ## in one go
const STEP := 0.75  ## seconds from one band to the next
const TELL := 0.9
const UP := 0.35
const STING := 0.12  ## they only wound on the way out; whoever rolls in after that slips between the shafts
const REST := 3.2
const DAMAGE := 14.0


class Row:  ## stands among the actors, so spears can be in front of somebody and behind somebody else
	var node := Node2D.new()
	var cells: Array[Vector2i] = []


var _cells: Array[Vector2i] = []
var _band := {}  ## Vector2i -> 0..3, in the order they come up
var _rows: Array[Row] = []
var _way := Vector2i.RIGHT
var _clock := -REST
var _told := 0  ## bands that have lit up in this go
var _risen := 0  ## and those that have come out
var _glow := Node2D.new()


func setup(cells: Array[Vector2i]) -> void:
	_cells = cells if not cells.is_empty() else _find_floor()
	var rows := {}
	for c in _cells:
		if not rows.has(c.y):
			var r := Row.new()
			r.node.position.y = (c.y + 1) * Room.T - 2
			r.node.draw.connect(_draw_row.bind(r))
			world._actors.add_child(r.node)
			rows[c.y] = r
			_rows.append(r)
		rows[c.y].cells.append(c)
	_glow.material = Art.unlit()
	_glow.draw.connect(_draw_glow)
	add_child(_glow)
	_turn()


## Two beds of it, for rooms whose layout has none.
func _find_floor() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for at in land.open_spots(2, 150.0, true):
		for y in range(-1, 3):
			for x in range(-4, 4):
				var c := at + Vector2i(x, y)
				if world.room.value(c) == 0 and not world.room.marks.has(c) and c not in out and not land.crowded(world.room.centre(c)) \
						and world.room.centre(c).distance_to(world.room.start) > 40.0:
					out.append(c)
	for c in out:
		world.room.marks[c] = "s"  # so nothing else settles on them
	return out


## Another direction for the next go.
func _turn() -> void:
	var ways := [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]
	ways.erase(_way)
	_way = ways.pick_random()
	for c in _cells:
		_band[c] = band_of(c, _way)


static func band_of(c: Vector2i, way: Vector2i) -> int:
	return posmod(floori((c.x * way.x + c.y * way.y) / float(BAND)), BANDS)


func tick(dt: float) -> void:
	if world.is_clear and _told == _risen and not _is_up():  # quiet once the room is won
		return
	_clock += dt
	if _told < LAPS * BANDS and _clock >= _told * STEP and not world.is_clear:
		Sfx.play(&"spears_ready", 0.04, -4.0 if _told == 0 else -10.0)
		_told += 1
	if _risen < _told and _clock >= _risen * STEP + TELL:
		_risen += 1
		_strike()
	if _is_up():
		var p := world.player
		var c := world.room.cell(p.global_position)
		if _band.get(c, -1) == _last() and _clock < _since(_risen - 1) + STING:
			p.take_hit(world.room.centre(c), "the spears")
	elif _risen == LAPS * BANDS and _clock > _since(_risen - 1) + UP:
		_told = 0
		_risen = 0
		_clock = -REST
		_turn()
	for r in _rows:
		r.node.queue_redraw()
	_glow.queue_redraw()


func _since(n: int) -> float:
	return n * STEP + TELL


func _last() -> int:
	return (_risen - 1) % BANDS


func _is_up() -> bool:
	return _risen > 0 and _clock < _since(_risen - 1) + UP


func _strike() -> void:
	var near := INF
	for c in _cells:
		if _band[c] == _last():
			near = minf(near, world.room.centre(c).distance_to(world.player.global_position))
	Sfx.play(&"spears_up", 0.05, -2.0 if near < 120.0 else -8.0)
	world.shake(1.2 if near < 60.0 else 0.4)
	for e: Enemy in world.enemies.duplicate():
		if not e.gone and _band.get(world.room.cell(e.global_position), -1) == _last():
			if e.hurt(Hit.new(&"blast", DAMAGE * land.power(), Vector2.ZERO, 0.0, e.global_position)) and not e.dead and not e.boss:
				e.stun = maxf(e.stun, 0.35)


## 0..1 while a band is lit but not out yet, else -1.
func _heat(band: int) -> float:
	for n in range(_risen, _told):
		if n % BANDS == band:
			return clampf((_clock - n * STEP) / TELL, 0.0, 1.0)
	return -1.0


## Worse the sooner they come, so the bot knows which way to step when two bands are lit.
func peril(at: Vector2) -> float:
	var band: int = _band.get(world.room.cell(at), -1)
	if band < 0:
		return 0.0
	if _is_up() and band == _last():
		return 2.4
	var k := _heat(band)
	return 0.0 if k < 0.0 else 0.6 + 1.8 * k


# ------------------------------------------------------------------------ looks
func _draw() -> void:
	var t := Art.tex("spear_floor")
	for c in _cells:
		draw_texture_rect_region(t, Rect2(Vector2(c * Room.T), Vector2(16, 16)), Art.cell(t, 0, 2))


func _draw_glow() -> void:
	var t := Art.tex("spear_floor")
	for c in _cells:
		var k := _heat(_band[c])
		if k < 0.0:
			continue
		var at := Vector2(c * Room.T)
		if k > 0.3:
			_glow.draw_texture_rect_region(t, Rect2(at, Vector2(16, 16)), Art.cell(t, 1, 2))
		_glow.draw_rect(Rect2(at, Vector2(16, 16)), Color(Art.RED, 0.2))
		_glow.draw_rect(Rect2(at + Vector2(8, 8) * (1.0 - k), Vector2(16, 16) * k), Color(Art.RED, 0.34))


func _draw_row(r: Row) -> void:
	if not _is_up():
		return
	var t := Art.tex("spear_rise")
	var age := _clock - _since(_risen - 1)
	var frame := 0 if age < 0.05 or age > UP - 0.07 else 1
	for c in r.cells:
		if _band[c] == _last():
			r.node.draw_texture_rect_region(t, Rect2(c.x * Room.T - 1, -31, 18, 36), Art.cell(t, frame, 2))
