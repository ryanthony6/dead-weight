class_name Drop
extends Node2D
## The bonus stage between two depths: sink down the shaft, collect pearls, mind the wreckage.
## `await play(to_depth)` runs it from the first bubble to standing on the next sea bed.
## The last ones, to the city and to the hall of tides, are quieter: less to collect, less to dodge, and something is down there.
## It draws on its own CanvasLayer in screen pixels, so it needs no camera. Shaft space is 480 wide.

signal landed

enum { JUNK, MINE, FISH, PEARL, CRATE }

const NAMES := {JUNK: "the wreckage", MINE: "a mine", FISH: "a school of fish"}  ## for the end page

const WIDE := 480.0
const LEFT := 128.0  ## how far the diver can go to either side
const RIGHT := 352.0
const STOP_AT := 22.0  ## seconds after which nothing new is added below
const SLOW := 122.0  ## sinking speeds, px/s
const FAST := 232.0
const STEER := 172.0
const BODY := 6.5  ## smaller than the diver looks
const BEST := 3.0  ## highest multiplier
const WORTH := 0.35  ## what one pearl pays at x1; a clean, fast run brings home about two charms' worth
const LOSS := 5  ## pearls a hit knocks loose, on top of the air it costs
const GRACE := 1.0
const LINKS := 9
const FATHOM := 13.0  ## pixels
const NOT_YET := 1.0e9
const HUSH := Vector2(11.5, 19.0)  ## last drops: seconds between which nothing is in the shaft but you and it
const TO_ATLANTIS := 4  ## `_from` on the way to Atlantis: it gets lighter instead of darker
const TO_TIDE := 5  ## and from there to the Throne of Tides, between golden walls with water running down them
const ROW := 27  ## height of one course of carved stone


class Thing:
	var kind: int
	var pos: Vector2
	var home: Vector2
	var frame := 0
	var angle := 0.0
	var reach := 0.0  ## mines: how far they wander; fish: their speed, signed
	var phase := 0.0
	var close := INF  ## nearest the diver has come
	var passed := false
	var lit := false


class Loose:  ## a pearl knocked out of the diver's hands
	var pos: Vector2
	var vel: Vector2
	var age := 0.0


var brain: Callable  ## bots: called every step instead of reading the controls, sets `steer` and `heavy`
var steer := 0.0
var heavy := false
var gained := 0
var hits := 0
var god := false  ## dev

var _from := 0
var _next_theme := "reef"
var _carved_at := NOT_YET  ## shaft depth where the rock turns into masonry
var _stars: Array[Vector2] = []  ## carved into the wall picture, for their glow
var _carved: Array[Sprite2D] = []
var _time := 0.0
var _deep := 0.0  ## the diver's depth in shaft pixels
var _x := 240.0
var _vx := 0.0
var _speed := SLOW
var _mult := 1.0
var _best_mult := 1.0
var _part := 0.0  ## fraction of a pearl still owed
var _chain_count := 0  ## pearls in a row, raises the pitch
var _chain_wait := 0.0
var _next := 0.0  ## where the next stretch of shaft starts
var _last_part := -1
var _floor := NOT_YET
var _state := &"sink"  ## sink, slack (the anchor is down), stand, dead
var _rest := 0.0
var _grace := 0.0
var _freeze := 0.0
var _shake := 0.0
var _spin := 0.0
var _lean := 0.0  ## 0..1, how hard we are diving, smoothed
var _pop := 0.0
var _view := Vector2(480, 270)
var _scroll := 0.0
var _screen_y := 80.0
var _whale_heard := false
var _crossed := false  ## past the edge of the masonry

var _things: Array[Thing] = []
var _loose: Array[Loose] = []
var _rope: PackedVector2Array = []
var _rope_was: PackedVector2Array = []
var _streaks: PackedVector3Array = []  ## x, y, length factor
var _plants := []

var _layer := CanvasLayer.new()
var _far: Array[Sprite2D] = []
var _near: Array[Sprite2D] = []
var _root := Node2D.new()  ## centred on wide windows, shakes
var _distance := Node2D.new()
var _shaft := Node2D.new()  ## moves up as we sink
var _lit := Node2D.new()  ## the same, but drawn over the darkness, so nothing can hide in it
var _marks := Node2D.new()
var _ground := Node2D.new()
var _stuff := Node2D.new()
var _line := Node2D.new()
var _diver: Sprite2D
var _fx := Fx.new()
var _glow := Node2D.new()
var _score := Node2D.new()
var _rays: ColorRect
var _dark: ColorRect
var _font: Font


# --------------------------------------------------------------------------- API
func play(to_depth: int) -> void:
	_from = {Game.ATLANTIS: TO_ATLANTIS, Game.TIDE: TO_TIDE}.get(to_depth, clampi(to_depth - 1, 0, 3))
	_next_theme = Game.THEMES[to_depth]
	_font = load("res://assets/fonts/dw.fnt")
	_view = get_viewport_rect().size
	_build()
	for i in LINKS:
		_rope.append(Vector2(_x, _deep + 10.0 + i * 5.0))
	_rope_was = _rope.duplicate()
	for i in 34:
		_streaks.append(Vector3(randf_range(96, 384), randf() * _view.y, randf_range(0.4, 1.0)))
	_next = _view.y + 30.0
	_track()
	if not _quiet():
		Sfx.ambience(&"")
		Sfx.music(&"drop", 0.4)
	else:  # no music on the way down to the last of them
		Sfx.stop_music(2.0)
		Sfx.ambience(&"midnight" if _from == 3 else &"atlantis")
	set_physics_process(true)
	await landed


func _ready() -> void:
	set_physics_process(false)  # until play()


func _quiet() -> bool:
	return _from in [3, TO_TIDE]


# ------------------------------------------------------------------------- scenery
func _build() -> void:
	add_child(_layer)
	_layer.layer = 2
	var back := ColorRect.new()
	back.color = Color("080c18")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(back)
	var middle := _tiled(Art.tex("drop_bg"))
	middle.region_rect.position.x = 100
	middle.region_rect.size.x = 280
	middle.position.x = 100
	var behind := Node2D.new()
	_layer.add_child(behind)
	behind.add_child(middle)
	_far = [middle]
	_layer.move_child(behind, 1)

	var walls := Art.tex("drop_bg") if DisplayServer.get_name() == "headless" else _wall_texture()
	# the same walls again, further off and further in
	for side in 2:
		var s := _tiled(walls)
		s.region_rect.position.x = 0 if side == 0 else 240
		s.region_rect.size.x = 240
		s.position.x = 24 if side == 0 else 216
		s.flip_h = false
		behind.add_child(s)
		_far.append(s)
	behind.add_child(_distance)
	_distance.draw.connect(_draw_distance)
	_rays = _rect("beams")
	_rays.material.set_shader_parameter("beams", PackedVector4Array([Vector4(20, 46, 330, 0.4), Vector4(118, 30, 300, 2.1),
		Vector4(190, 58, 380, 4.0), Vector4(330, 34, 290, 5.2)]))
	_rays.material.set_shader_parameter("count", 4)
	_rays.material.set_shader_parameter("slant", 0.32)

	_layer.add_child(_root)
	for piece: Array in [[0.0, 240.0, 0.0, false], [240.0, 240.0, 240.0, false], [0.0, 96.0, -96.0, true], [384.0, 96.0, 480.0, true]]:
		var s := _tiled(walls)
		s.region_rect.position.x = piece[0]
		s.region_rect.size.x = piece[1]
		s.position.x = piece[2]
		s.flip_h = piece[3]
		_root.add_child(s)
		_near.append(s)
	if _quiet():
		_carved_at = 1650.0 if _from == 3 else 330.0
		var stone := _carve()
		for piece: Array in [[0.0, 240.0, 0.0, false], [240.0, 240.0, 240.0, false], [0.0, 96.0, -96.0, true], [384.0, 96.0, 480.0, true]]:
			var s := _tiled(stone)
			s.region_rect.position.x = piece[0]
			s.region_rect.size.x = piece[1]
			s.position.x = piece[2]
			s.flip_h = piece[3]
			_root.add_child(s)
			_carved.append(s)
	_root.add_child(_shaft)
	_ground.draw.connect(_draw_ground)
	_stuff.draw.connect(_draw_things)
	_line.draw.connect(_draw_rope)
	_diver = Art.sprite("diver_sink", 4, true)
	_marks.draw.connect(_draw_marks)
	for n: Node in [_marks, _ground]:
		_shaft.add_child(n)
	_dark = _rect("lamp_dark")
	_layer.add_child(_lit)
	for n: Node in [_fx.decal_layer, _stuff, _line, _fx.floor_layer, _diver, _fx]:
		_lit.add_child(n)
	_glow.material = Art.unlit(true)
	_glow.draw.connect(_draw_glow)
	_score.draw.connect(_draw_score)
	_layer.add_child(_glow)
	var edge := _rect("vignette")
	edge.material.set_shader_parameter("amount", 0.55)
	_layer.add_child(_score)
	for i in 13:
		_plants.append([randf_range(-90, 570), randi() % 4, randf() < 0.5])


func _rect(shader: String) -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/fx/%s.gdshader" % shader)
	r.material = m
	_layer.add_child(r)
	return r


## A sprite that repeats downward; scrolling only moves its region.
func _tiled(t: Texture2D) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = t
	s.centered = false
	s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	s.region_enabled = true
	s.region_rect = Rect2(0, 0, WIDE, _view.y + 8.0)
	s.position.y = -4.0
	return s


## drop_bg with the open water cut out, so the walls can move on their own.
static func _wall_texture() -> Texture2D:
	var img := Art.tex("drop_bg").get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var water := {}
	for h in ["0a1220", "0c1627", "0e1b2f", "102138", "122841"]:
		water[Color(h).to_rgba32()] = true
	for y in img.get_height():
		for way: int in [-1, 1]:
			var x := 240
			var rock := 0  # three pixels in a row that aren't water: that is the wall
			while x >= 0 and x < 480 and rock < 3:
				rock = 0 if water.has(img.get_pixel(x, y).to_rgba32()) else rock + 1
				x += way
			var edge := x - way * 3
			img.fill_rect(Rect2i(edge + 1, y, 240 - edge, 1) if way < 0 else Rect2i(240, y, edge - 240, 1), Color.TRANSPARENT)
	return ImageTexture.create_from_image(img)


## Courses of big worked blocks, one star cut into every few, stepping in and out of the open water.
func _carve() -> Texture2D:
	var img := Image.create_empty(int(WIDE), ROW * 10, false, Image.FORMAT_RGBA8)
	var gold := _from == TO_TIDE
	var faces := [Color("132a31"), Color("173239"), Color("112630"), Color("1b3a3d")]
	if gold:
		faces = [Color("6e4a20"), Color("825a28"), Color("5d3e1d"), Color("93682e")]
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for row in 10:
		for side in 2:
			var y := row * ROW
			var edge: int = 88 + [0, 9, 3, 14, 6, 0, 12, 4, 17, 7][(row + side * 4) % 10]
			var x := -(row % 2) * 19
			while x < edge:
				var w := mini(38, edge - x)
				if edge - x - w < 10:
					w = edge - x
				var face: Color = faces[rng.randi() % 4]
				var at := x if side == 0 else int(WIDE) - x - w
				img.fill_rect(Rect2i(at, y, w, ROW), Color("060d12"))
				img.fill_rect(Rect2i(at + 1, y + 1, w - 2, ROW - 2), face)
				img.fill_rect(Rect2i(at + 1, y + 1, w - 2, 1), face.lightened(0.16))
				img.fill_rect(Rect2i(at + 1, y + 1, 1, ROW - 2), face.lightened(0.09))
				img.fill_rect(Rect2i(at + 1, y + ROW - 3, w - 2, 2), face.darkened(0.3))
				for i in 5:  # chips and slime
					var p := Vector2i(at + rng.randi_range(2, maxi(3, w - 5)), y + rng.randi_range(3, ROW - 6))
					img.fill_rect(Rect2i(p, Vector2i(rng.randi_range(1, 4), 1)), face.darkened(0.25) if i % 2 else Color("3f6b58" if gold else "23504a"))
				if w >= 30 and rng.randf() < 0.42:
					var c := Vector2(at + w / 2, y + ROW / 2)
					_stars.append(c)
					if gold:
						_cut_trident(img, c)
					else:
						_cut_star(img, c, 9.0, rng.randf_range(-0.2, 0.2))
				x += w
			# the lit inner edge
			var rim := edge - 1 if side == 0 else int(WIDE) - edge
			img.fill_rect(Rect2i(rim, y, 1, ROW), Color("d29a3a" if gold else "3b6f68"))
			img.fill_rect(Rect2i(rim, y, 1, 2), Color("fde79a" if gold else "79d3b2"))
	return ImageTexture.create_from_image(img)


## Five strokes, corner to corner, slightly wrong.
func _cut_star(img: Image, c: Vector2, r: float, turn: float) -> void:
	for i in 5:
		var a := c + Vector2.from_angle(turn - PI / 2.0 + i * TAU / 5.0) * r
		var b := c + Vector2.from_angle(turn - PI / 2.0 + (i + 2) * TAU / 5.0) * (r + (2.0 if i == 3 else 0.0))
		for k in 20:
			var p := Vector2i(a.lerp(b, k / 19.0).round())
			if p.x >= 0 and p.x < img.get_width() and p.y >= 0 and p.y < img.get_height():
				img.set_pixelv(p, Color("4f9a6a"))
				if p.y + 1 < img.get_height():
					img.set_pixel(p.x, p.y + 1, Color("081214"))


func _cut_trident(img: Image, c: Vector2) -> void:
	for r: Rect2i in [Rect2i(-6, -8, 2, 7), Rect2i(-1, -9, 2, 18), Rect2i(4, -8, 2, 7), Rect2i(-6, -2, 12, 2)]:
		img.fill_rect(Rect2i(r.position + Vector2i(c) + Vector2i.ONE, r.size), Color("3a2410"))
		img.fill_rect(Rect2i(r.position + Vector2i(c), r.size), Color("fde79a"))


# ----------------------------------------------------------------- what is in the way
## Every stretch leaves a gap you can reach at full speed. `m` mirrors it.
func _add_stretch() -> void:
	if _quiet() and _time > HUSH.x - 3.2 and _time < HUSH.y - 1.0:  # what is added now is met later
		_next += 90.0
		return
	var easy := _time < 5.0
	var pool := [0, 2, 3] if easy else [1, 2, 3, 4, 5, 6, 7, 8]
	if _quiet():
		pool = [0, 1, 2, 5, 6]  # no fish, no crates
		_next += randf_range(110.0, 210.0)
	pool.erase(_last_part)
	_last_part = pool.pick_random()
	var m := randf() < 0.5
	var y := _next
	match _last_part:
		0:  # a pearl line that swings across
			_pearls(y, m, func(t: float) -> Vector2: return Vector2(0.5 + 0.34 * sin(t * PI * 1.5), t * 190.0), 7)
			_next += 230.0
		1:  # wreckage from alternate sides, pearls hugging the ends
			for i in 3:
				var side := m if i % 2 == 0 else not m
				var at := y + i * 215.0
				_junk(0.10, at, side, [0, 1][i % 2], 0.06)
				_junk(0.31, at + 6.0, side, [2, 0][i % 2], -0.05)
				_junk(0.52, at + 1.0, side, [1, 2][i % 2], 0.04)
				_pearls(at - 26.0, side, func(t: float) -> Vector2: return Vector2(0.72 + 0.06 * sin(t * PI), t * 56.0), 3)
			_next += 600.0
		2:  # a gate with a mine behind it
			_junk(0.12, y, false, 2, 0.0)
			_junk(0.12, y, true, 0, 0.08)
			_pearls(y - 40.0, false, func(t: float) -> Vector2: return Vector2(0.5, t * 72.0), 4)
			_mine(0.5, y + 150.0, m)
			_pearls(y + 92.0, m, func(t: float) -> Vector2: return Vector2(0.5 + 0.21 * sin(t * PI), t * 116.0), 5)
			_next += 330.0
		3:  # crates, for whoever can steer the anchor
			for p: Vector2 in [Vector2(0.28, 0), Vector2(0.5, 74), Vector2(0.72, 148)]:
				_crate(p.x, y + p.y, m)
			_next += 250.0
		4:  # a school of fish crossing a straight drop of pearls
			_pearls(y, m, func(t: float) -> Vector2: return Vector2(0.62, t * 180.0), 7)
			_school(y + 70.0, m, 6)
			_school(y + 178.0, not m, 5)
			_next += 300.0
		5:  # a net with a ring of pearls
			_junk(0.5, y + 44.0, m, 3, 0.0)
			_pearls(y, m, func(t: float) -> Vector2:
				return Vector2(0.5 - 0.215 * cos(t * TAU * 0.92 + 0.12), 44.0 - 40.0 * sin(t * TAU * 0.92 + 0.12)), 8)
			_next += 210.0
		6:  # wandering mines
			for i in 3:
				_mine(0.24 + 0.26 * i, y + i * 118.0, m, 30.0)
				_pearls(y + i * 118.0 + 30.0, m, func(t: float) -> Vector2: return Vector2(0.70 - 0.24 * i + 0.1 * t, t * 40.0), 2)
			_next += 400.0
		7:  # a long slide along broken spars
			for i in 4:
				_junk(0.13 + 0.12 * i, y + 56.0 + i * 62.0, m, [1, 0, 1, 0][i], 0.16)
			_pearls(y, m, func(t: float) -> Vector2: return Vector2(0.36 + 0.50 * t, t * 218.0), 8)
			_next += 380.0
		8:  # the chimney: tight, rich, best taken fast
			for i in 3:
				_mine(0.21, y + i * 92.0, false)
				_mine(0.79, y + i * 92.0 + 30.0, false)
			_pearls(y - 30.0, m, func(t: float) -> Vector2: return Vector2(0.5 + 0.07 * sin(t * TAU), t * 260.0), 9)
			_next += 370.0


func _spot(u: float, mirror: bool) -> float:
	return lerpf(LEFT - 8.0, RIGHT + 8.0, 1.0 - u if mirror else u)


func _add(kind: int, u: float, y: float, mirror: bool) -> Thing:
	var t := Thing.new()
	t.kind = kind
	t.pos = Vector2(_spot(u, mirror), y)
	t.home = t.pos
	t.phase = randf() * TAU
	_things.append(t)
	return t


func _junk(u: float, y: float, mirror: bool, frame: int, tilt: float) -> void:
	var t := _add(JUNK, u, y, mirror)
	t.frame = frame
	t.angle = -tilt if mirror else tilt


func _mine(u: float, y: float, mirror: bool, wander := 0.0) -> void:
	_add(MINE, u, y, mirror).reach = wander


func _crate(u: float, y: float, mirror: bool) -> void:
	_add(CRATE, u, y, mirror)


func _school(y: float, mirror: bool, count: int) -> void:
	var kind := randi() % 3
	for i in count:
		var t := _add(FISH, -0.14 - 0.055 * i, y + (i % 2) * 9.0, mirror)
		t.frame = kind
		t.reach = -84.0 if mirror else 84.0
		t.phase = i * 0.7


## `path` maps 0..1 to (u, pixels below y).
func _pearls(y: float, mirror: bool, path: Callable, count: int) -> void:
	if _quiet():
		count = ceili(count * 0.6)
	for i in count:
		var p: Vector2 = path.call(i / float(maxi(count - 1, 1)))
		_add(PEARL, p.x, y + p.y, mirror).phase = i * 0.5


# --------------------------------------------------------------------------- running
func _physics_process(dt: float) -> void:
	_shake = move_toward(_shake, 0.0, dt * (5.0 + _shake * 6.0))
	_view = get_viewport_rect().size
	if _freeze > 0.0:
		_freeze -= dt
		_track()
		return
	_time += dt
	_grace = maxf(0.0, _grace - dt)
	_spin = move_toward(_spin, 0.0, dt * 1.6)
	_pop = maxf(0.0, _pop - dt * 4.0)
	_chain_wait -= dt
	if _chain_wait <= 0.0:
		_chain_count = 0
	_read_controls()
	match _state:
		&"sink": _sink(dt)
		&"slack": _settle(dt)
		&"stand": _stand(dt)
		&"dead": _perish(dt)
	_swing(dt)
	_move_things(dt)
	_fx.tick(dt)
	_animate(dt)
	_track()


func _read_controls() -> void:
	if brain.is_valid():
		brain.call()
		return
	steer = Input.get_axis("move_left", "move_right")
	heavy = Input.is_action_pressed("attack") or Input.is_action_pressed("move_down")


func _sink(dt: float) -> void:
	var open := _floor == NOT_YET
	var hard := heavy and open and _grace <= 0.55
	_speed = move_toward(_speed, FAST if hard else SLOW, dt * (260.0 if hard else 200.0))
	_lean = lerpf(_lean, 1.0 if hard else 0.0, 1.0 - exp(-5.0 * dt))
	if open:
		_mult = minf(BEST, _mult + dt * 0.17) if hard else maxf(1.0, _mult - dt * 0.22)
		_best_mult = maxf(_best_mult, _mult)
	_vx = move_toward(_vx, steer * STEER, dt * (1050.0 if steer else 620.0))
	_x += _vx * dt
	if _x < LEFT or _x > RIGHT:
		_x = clampf(_x, LEFT, RIGHT)
		_vx *= -0.25
	_deep += _speed * dt
	if open:
		if _time > STOP_AT:
			_floor = maxf(_next, _scroll + _view.y + 20.0) + 70.0
		else:
			while _next < _deep + _view.y + 60.0:
				_add_stretch()
	elif _rope[-1].y >= _floor - 7.0:
		_state = &"slack"
		_shake = 5.0
		Sfx.play(&"slam", 0.0, 1.0, 0.85)
		Sfx.play(&"thunk")
		var at := Vector2(_rope[-1].x, _floor)
		for way: float in [-1.0, 1.0]:  # dust rolls out to both sides
			_fx.burst(at + Vector2(6.0 * way, -3), Art.CREAM, 16, 190.0, {dir = Vector2(way, -0.16), spread = 0.35, life = 0.7, size = 3.0})
		_fx.burst(at, Color("ad8c63"), 20, 150.0, {dir = Vector2.UP, spread = 2.2, life = 0.7, size = 3.0})
		_fx.bubbles(at, 14)
	if _quiet() and not _crossed and _deep > _carved_at:
		_crossed = true
		Sfx.ambience(&"city" if _from == 3 else &"tide", 4.0)
		if _from == 3:
			Sfx.play(&"whisper", 0.0, -6.0)
	if not _whale_heard and _time > (8.5 if not _quiet() else HUSH.x + 1.0):  # something enormous goes by
		_whale_heard = true
		if _from == 3:
			Sfx.play(&"sleeper_breath", 0.0, -2.0, 0.8)
		elif _from == TO_TIDE:  # he heard you
			Sfx.play(&"poseidon_roar", 0.0, -16.0, 0.6)
		else:
			Sfx.play(&"whale_call", 0.0, -15.0, 0.8)


## The anchor is down, the diver drifts after it.
func _settle(dt: float) -> void:
	_speed = move_toward(_speed, 74.0, dt * 420.0)
	_lean = lerpf(_lean, 0.0, 1.0 - exp(-6.0 * dt))
	_vx = move_toward(_vx, 0.0, dt * 300.0)
	_x = clampf(_x + _vx * dt, LEFT, RIGHT)
	_deep += _speed * dt
	if _deep >= _floor - 10.0:
		_deep = _floor - 10.0
		_state = &"stand"
		_shake = 1.5
		_pop = 1.0
		_diver.texture = Art.tex("diver")
		_diver.hframes = Player.FRAMES
		_diver.frame = 11
		Sfx.play(&"land")
		if gained > 0:
			Sfx.play(&"buy", 0.0, -4.0)
		_fx.burst(Vector2(_x, _floor - 1), Color("ad8c63"), 14, 90.0, {dir = Vector2.UP, spread = 3.0, life = 0.5})
		_fx.bubbles(Vector2(_x, _floor - 14), 10)


func _stand(dt: float) -> void:
	_rest += dt
	if _rest > 1.5:
		set_physics_process(false)
		landed.emit()


## The chain is a row of points; the anchor at the end is far heavier than the links.
func _swing(dt: float) -> void:
	var last := LINKS - 1
	var tau_dt := dt * dt
	for i in range(1, LINKS):
		var drag := 1.1 if i == last else 5.0
		var move := (_rope[i] - _rope_was[i]) * maxf(0.0, 1.0 - drag * dt)
		_rope_was[i] = _rope[i]
		_rope[i] += move + Vector2(sin(_time * 3.0 + i) * 14.0, 620.0) * tau_dt
	var link := lerpf(5.2, 6.6, _lean)
	for n in 7:
		_rope[0] = Vector2(_x - _vx * 0.012, _deep + 11.0)
		for i in range(1, LINKS):
			var d := _rope[i] - _rope[i - 1]
			var far := d.length()
			if far <= link or far < 0.01:
				continue
			var fix := d * (1.0 - link / far)
			var share := 1.0 if i == 1 else (0.9 if i == last else 0.5)  # how much the upper point gives
			if i > 1:
				_rope[i - 1] += fix * share
				_rope[i] -= fix * (1.0 - share)
			else:
				_rope[i] -= fix
		if _floor != NOT_YET:
			for i in range(1, LINKS):
				_rope[i].y = minf(_rope[i].y, _floor - (6.0 if i == last else 2.0))
	# whatever the links couldn't settle, so a sudden dive never stretches the chain
	for i in range(1, LINKS):
		var d := _rope[i] - _rope[i - 1]
		if d.length() > link * 1.15:
			_rope[i] = _rope[i - 1] + d.normalized() * link * 1.15


## Pixels between a hazard and a diver at `me`; zero or less is a hit.
func _gap(t: Thing, me: Vector2) -> float:
	match t.kind:
		MINE: return t.pos.distance_to(me) - BODY - 7.5
		FISH: return t.pos.distance_to(me) - BODY - 3.0
	var arm := Vector2(14.0 if t.frame == 3 else 17.0, 0).rotated(t.angle)
	var near := Geometry2D.get_closest_point_to_segment(me, t.pos - arm, t.pos + arm)
	return near.distance_to(me) - BODY - (8.0 if t.frame >= 2 else 4.5)


func _move_things(dt: float) -> void:
	var me := Vector2(_x, _deep - 2.0)
	var hook := _rope[-1]
	var magnet := 26.0 + 46.0 * Game.run.stacks(&"magpie")
	for i in range(_things.size() - 1, -1, -1):
		var t := _things[i]
		if t.pos.y < _scroll - 60.0:
			_things.remove_at(i)
			continue
		if t.pos.y > _scroll + _view.y + 40.0 or _state == &"dead":
			continue
		var gap := INF
		match t.kind:
			JUNK:
				t.pos.y = t.home.y + sin(_time * 1.4 + t.phase) * 2.0
				gap = _gap(t, me)
			MINE:
				t.pos.x = clampf(t.home.x + sin(_time * 1.5 + t.phase) * t.reach, LEFT, RIGHT)
				gap = _gap(t, me)
				var warn := gap < 52.0
				if warn and not t.lit:
					Sfx.play(&"mine_beep", 0.0, -6.0, 1.15)
				t.lit = warn
				if t.pos.distance_to(hook) < 14.0:
					_blow(t)
					_things.remove_at(i)
					if gap < 26.0:
						_crash(t)
					else:
						_bonus(3, t.pos, "Clear!")
					continue
			FISH:
				t.pos += Vector2(t.reach, sin(_time * 5.0 + t.phase) * 16.0) * dt
				gap = _gap(t, me)
				if t.pos.distance_to(hook) < 16.0:
					t.pos.y += 40.0 * dt * signf(t.pos.y - hook.y)
			PEARL:
				var d := me - t.pos
				if d.length() < magnet:
					t.pos += d.normalized() * minf(d.length(), (magnet - d.length() + 20.0) * 7.0 * dt)
				if d.length() < 13.0 and _grace < 0.6:
					_things.remove_at(i)
					_collect(t.pos)
				continue
			CRATE:
				t.pos.y = t.home.y + sin(_time * 1.2 + t.phase) * 3.0
				if t.pos.distance_to(hook) < 17.0 or t.pos.distance_to(me) < 15.0:
					_things.remove_at(i)
					_open_crate(t.pos)
				continue
		t.close = minf(t.close, gap)
		if gap <= 0.0 and _grace <= 0.0:
			if t.kind == MINE:
				_blow(t)
			elif t.kind == JUNK:
				_fx.burst(t.pos, Art.WOOD if t.frame != 2 else Art.SILVER, 16, 140.0, {size = 3.0, life = 0.6})
				Sfx.play(&"crate")
			_things.remove_at(i)
			_crash(t)
		elif not t.passed and t.pos.y < me.y - 10.0:
			t.passed = true
			if t.close < 9.0 and t.kind != FISH and _grace <= 0.0:
				_mult = minf(BEST, _mult + 0.2)
				_fx.text(me + Vector2(30, 2), "Close!", Art.MINT)
				_fx.ring(me, 16.0, Color(Art.MINT, 0.7), 0.2, 1.0)
				Sfx.play(&"catch", 0.0, -5.0, 1.3)
	for i in range(_loose.size() - 1, -1, -1):
		var p := _loose[i]
		p.age += dt
		p.vel = p.vel * (1.0 - 1.6 * dt) + Vector2(0, 90.0 * dt)
		p.pos += p.vel * dt
		if p.age > 1.1:
			_loose.remove_at(i)


# --------------------------------------------------------------------------- pearls
func _pay(amount: float) -> void:
	_part += amount * World.PEARLS * (1.0 + 0.3 * Game.run.stacks(&"magpie"))
	var whole := int(_part)
	_part -= whole
	gained += whole
	Game.run.pearls += whole
	_pop = 1.0


func _collect(at: Vector2) -> void:
	_pay(WORTH * _mult)
	Sfx.play(&"pearl", 0.0, 1.0, 1.0 + 0.045 * mini(_chain_count, 12))
	_chain_count += 1
	_chain_wait = 0.7
	_fx.burst(at, Art.CREAM, 4, 50.0, {life = 0.25})


func _bonus(amount: int, at: Vector2, why: String) -> void:
	_pay(amount)
	_fx.text(at + Vector2(0, -8), why, Art.GOLD)


func _open_crate(at: Vector2) -> void:
	Sfx.play(&"crate")
	_fx.burst(at, Art.WOOD, 12, 120.0, {size = 3.0})
	_fx.burst(at, Color("ad8c63"), 8, 90.0)
	for i in 3:  # below you, so there is time to catch them
		var t := _add(PEARL, 0.5, at.y + 26.0 + 9.0 * i, false)
		t.pos.x = clampf(at.x + (i - 1) * 13.0, LEFT, RIGHT)


func _blow(t: Thing) -> void:
	Sfx.play(&"keg", 0.05, -2.0)
	_shake = maxf(_shake, 3.0)
	_fx.disc(t.pos, 26.0, Art.CREAM, 0.1)
	_fx.disc(t.pos, 20.0, Art.ORANGE, 0.2)
	_fx.ring(t.pos, 34.0, Art.GOLD, 0.3, 3.0)
	_fx.burst(t.pos, Art.ORANGE, 18, 170.0, {life = 0.5, size = 3.0})


func _crash(what: Thing) -> void:
	if _grace > 0.0 or _state == &"dead":
		return
	hits += 1
	_grace = GRACE
	_freeze = 0.09
	_shake = maxf(_shake, 4.5)
	_spin = 1.0
	_mult = 1.0
	_chain_count = 0
	_vx = 130.0 * (1.0 if _x >= what.pos.x else -1.0)
	_speed = SLOW * 0.55
	Sfx.play(&"hurt")
	var at := Vector2(_x, _deep)
	_fx.ring(at, 28.0, Art.RED, 0.3, 3.0)
	_fx.bubbles(at, 12)
	var lost := mini(LOSS, Game.run.pearls)
	Game.run.pearls -= lost
	gained = maxi(0, gained - lost)
	if lost > 0:
		_fx.text(at + Vector2(24, 2), "-%d" % lost, Art.CORAL, 10, 0.9)
	for i in lost:
		var p := Loose.new()
		p.pos = at
		p.vel = Vector2.from_angle(randf_range(-2.7, -0.4)) * randf_range(90, 180) + Vector2(0, SLOW * 0.6)
		_loose.append(p)
	_hurt(at, what)


## The same rules as in a room: a ward takes the blow, and there may be a second wind.
func _hurt(at: Vector2, what: Thing) -> void:
	var run := Game.run
	if run.shield > 0:
		run.shield -= 1
		Sfx.play(&"ward_pop")
		_fx.ring(at, 20.0, Art.MINT, 0.3)
		return
	if god:
		return
	run.hp -= 1
	run.streak = 0
	_fx.text(at + Vector2(-26, 2), "-1 air", Art.RED, 10, 0.9)
	if run.hp > 0:
		return
	if run.revive:
		run.revive = false
		run.hp = 2
		_grace = 2.2
		_fx.text(at + Vector2(0, -20), "Second wind", Art.MINT, 10, 1.4)
		return
	run.killer = NAMES[what.kind]
	_state = &"dead"
	_rest = 0.0
	_spin = 0.0
	_diver.texture = Art.tex("diver_down")
	_diver.hframes = 4
	Sfx.play(&"die")


## Limp, and slower and slower.
func _perish(dt: float) -> void:
	_rest += dt
	_speed = move_toward(_speed, 26.0, dt * 90.0)
	_vx = move_toward(_vx, 0.0, dt * 200.0)
	_x = clampf(_x + _vx * dt, LEFT, RIGHT)
	_lean = lerpf(_lean, 0.0, 1.0 - exp(-6.0 * dt))
	_deep = minf(_deep + _speed * dt, _floor - 10.0)
	if _rest > 1.8:
		set_physics_process(false)
		landed.emit()


# ----------------------------------------------------------------------------- looks
func _animate(dt: float) -> void:
	_diver.position = Vector2(_x, _deep - 1.0)
	if _state == &"stand":
		_diver.position.y -= 1.0
		_diver.rotation = 0.0
		_diver.frame = 11 if _rest < 0.35 else int(_rest * 4.0) % 4
		var squash := maxf(0.0, 0.3 - _rest) * 0.9
		_diver.scale = Vector2(1.0 + squash, 1.0 - squash)
	elif _state == &"dead":
		_diver.frame = mini(3, int(_rest * 5.0))
		_diver.rotation = 0.0
		_diver.scale = Vector2.ONE
		if randf() < dt * 6.0:
			_fx.bubbles(Vector2(_x, _deep - 6.0), 2)
	else:
		_diver.frame = int(_time * (5.0 + 7.0 * _lean)) % 4
		_diver.rotation = clampf(-_vx * 0.0016, -0.3, 0.3) + _spin * _spin * TAU * 1.0
		_diver.scale = Vector2(1.0 - 0.09 * _lean, 1.0 + 0.11 * _lean)
		if randf() < dt * (4.0 + 12.0 * _lean):
			_fx.bubbles(Vector2(_x + randf_range(-3, 3), _deep - 12.0), 1)
	var m: ShaderMaterial = _diver.material
	m.set_shader_parameter("flash", maxf(0.0, (_grace - 0.8) * 5.0))
	m.set_shader_parameter("flash_color", Art.RED)
	_diver.modulate.a = 0.4 if _state != &"dead" and _grace > 0.0 and _grace < 0.85 and int(_time * 18.0) % 2 else 1.0
	for i in _streaks.size():
		var s := _streaks[i]
		s.y -= _speed * (0.7 + 0.9 * s.z) * dt
		if s.y < -50.0:
			s = Vector3(randf_range(96, 384), _view.y + randf_range(0, 40), randf_range(0.4, 1.0))
		_streaks[i] = s


## Puts the picture where the diver is. A dive moves the view down to show more of what is coming.
func _track() -> void:
	_screen_y = lerpf(_view.y * 0.33, _view.y * 0.235, _lean)
	_scroll = minf(_deep - _screen_y, _floor - _view.y * 0.80)
	var side := roundf((_view.x - WIDE) / 2.0)
	var s := _shake * float(Game.settings.shake)
	var jolt := Vector2(randf_range(-s, s), randf_range(-s, s)).round()
	_root.position = Vector2(side, 0) + jolt
	_glow.position = _root.position
	_score.position = Vector2(side, 0)
	_far[0].get_parent().position.x = side
	var down := roundf(_scroll)
	_shaft.position.y = -down
	_lit.position = _root.position + Vector2(0, -down)
	_stuff.modulate = Color.WHITE.lerp(Color(0.72, 0.76, 0.9), _time / 25.0)
	for w in _near:
		w.region_rect.position.y = down
		w.region_rect.size.y = _view.y + 8.0
		w.position.y = 0.0
	for w in _carved:
		var top := maxf(0.0, _carved_at - down)
		w.visible = top < _view.y
		w.position.y = top
		w.region_rect.position.y = down + top
		w.region_rect.size.y = _view.y + 8.0
	for i in _far.size():
		_far[i].region_rect.position.y = roundf(_scroll * (0.25 if i == 0 else 0.55)) + (0.0 if i == 0 else 90.0)
		_far[i].region_rect.size.y = _view.y + 8.0

	var t := clampf(_time / 25.0, 0.0, 1.0)
	var light: Color = [Color(1.22, 1.16, 1.12), Color(1.15, 0.92, 1.22), Color(0.72, 0.8, 1.05), Color(0.5, 0.62, 0.8), Color(0.72, 0.8, 1.05), Color(1.25, 1.12, 0.9)][_from]
	var deep: Color = [Color(0.95, 0.72, 1.0), Color(0.55, 0.6, 0.95), Color(0.3, 0.42, 0.62), Color(0.5, 0.85, 0.72), Color(1.3, 1.16, 0.9), Color(0.8, 0.86, 1.15)][_from]
	var tone := light.lerp(deep, t)
	for w in _near:
		w.modulate = tone
	_far[0].modulate = Color(tone.r * 1.05, tone.g * 1.25, tone.b * 1.2).lerp(tone * 0.8, t)
	for i in range(1, _far.size()):
		_far[i].modulate = Color(tone.r * 0.55, tone.g * 0.62, tone.b * 0.7)
	var shine := maxf(0.0, 1.0 - t * ([2.0, 3.2, 99.0, 99.0, 2.0, 1.2][_from] as float))
	_rays.visible = shine > 0.0
	_rays.material.set_shader_parameter("size", _view)
	_rays.material.set_shader_parameter("power", 0.16 * shine)
	_dark.material.set_shader_parameter("lamp", Vector2(side + _x, _deep - _scroll + 22.0))
	_dark.material.set_shader_parameter("reach", 175.0 - 45.0 * t)
	_dark.material.set_shader_parameter("amount", ([0.35, 0.6, 0.76, 0.72, 0.15, 0.3][_from] as float) * smoothstep(0.1, 0.9, t) + 0.12)
	for n: CanvasItem in [_distance, _marks, _stuff, _line, _ground, _glow, _score]:
		n.queue_redraw()


## A long way behind the shaft: something swims past.
func _draw_distance() -> void:
	if _from == 3:
		_draw_it()
		return
	if _from == 2:
		_draw_light()
		return
	if _from == TO_ATLANTIS:
		_draw_city()
		return
	if _from == TO_TIDE:
		_draw_king()
		return
	var k := (_time - 8.0) / 9.0
	if k <= 0.0 or k >= 1.0:
		return
	var t := Art.tex("whale")
	var at := Vector2(lerpf(330.0, 60.0, k), 150.0 - 40.0 * k + sin(_time * 0.8) * 5.0).round()
	var a := sin(k * PI) * 0.34
	_distance.draw_texture_rect_region(t, Rect2(at, Vector2(-160, 66)), Rect2(480, 0, 160, 66), Color(0.35, 0.6, 0.75, a))


## A small warm light keeps level for a while. Then you see what holds it.
func _draw_light() -> void:
	var k := (_time - 8.0) / 9.0
	if k <= 0.0 or k >= 1.0:
		return
	var at := Vector2(lerpf(110.0, 330.0, k), 150.0 + sin(_time * 1.3) * 12.0).round()
	var a := smoothstep(0.0, 0.12, k) * (1.0 - smoothstep(0.86, 0.9, k))  # and goes out
	var fish := smoothstep(0.55, 0.75, k) * a * 0.5
	_distance.draw_texture_rect_region(Art.tex("lantern"), Rect2(at - Vector2(111, 70), Vector2(128, 96)), Rect2(0, 0, 128, 96), Color(0.4, 0.55, 0.7, fish))
	for r: float in [34.0, 13.0]:
		_distance.draw_texture_rect(Art.tex("glow"), Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(Art.GOLD, a * 0.55))


## Atlantis, far below and coming closer. The hill behind it rises more slowly than the temple in front.
func _draw_city() -> void:
	var k := smoothstep(4.0, 25.0, _time)
	var t := Art.tex("far_city")
	var low := _view.y + 12.0
	_distance.draw_texture_rect(Art.tex("light"), Rect2(40, low - 250.0 * k, 400, 300), false, Color(1.0, 0.84, 0.5, 0.75 * k))
	for i in 2:
		var at := Vector2(90, low - (150.0 if i == 0 else 165.0) * k).round()
		_distance.draw_texture_rect_region(t, Rect2(at, Vector2(300, 170)), Rect2(300 * i, 0, 300, 170), Color(1.0, 0.96, 0.84, 0.75 if i == 0 else 1.0))


## The king on his throne, from far above: a light first, and then how big he is. It is only what the water shows of him.
func _draw_king() -> void:
	var k := smoothstep(5.0, 24.0, _time)
	if k <= 0.0:
		return
	var low := _view.y + 250.0 - 232.0 * k
	_distance.draw_texture_rect(Art.tex("light"), Rect2(10, low - 380.0, 460, 480), false, Color(0.62, 0.86, 1.0, 0.95 * k))
	var tone := Color(0.78, 0.94, 1.0, 0.35 + 0.5 * k)
	_distance.draw_texture_rect(Art.tex("throne"), Rect2(120, low - 208.0, 240, 208), false, Color(tone, tone.a * 0.8))
	var king := Art.tex("poseidon_tall")
	_distance.draw_texture_rect_region(king, Rect2(88, low - 278.0 + roundf(sin(_time * 0.9) * 2.0), 304, 300), Art.cell(king, 12, 15), tone)


## The one that sleeps. You sink past its face, twice as wide as the shaft, and it almost wakes.
func _draw_it() -> void:
	var k := (_time - HUSH.x) / (HUSH.y - HUSH.x)
	if k <= 0.0 or k >= 1.0:
		return
	var y := lerpf(_view.y + 30.0, -330.0, k)
	var a := smoothstep(0.0, 0.18, k) * (1.0 - smoothstep(0.82, 1.0, k))
	var stir := smoothstep(0.36, 0.44, k) * (1.0 - smoothstep(0.58, 0.64, k))  # how far its eyes are open
	var t := Art.tex("sleeper_head")
	var frame := 1 if stir > 0.5 else 0
	var tone := Color(0.34, 0.5, 0.52, a * 0.75)
	# the crown has no edge, it comes out of the dark
	for i in 8:
		_distance.draw_texture_rect_region(t, Rect2(48, y + i * 8.0, 384, 8), Rect2(frame * 192, i * 4, 192, 4), Color(tone, tone.a * i / 8.0))
	_distance.draw_texture_rect_region(t, Rect2(48, y + 64.0, 384, 208), Rect2(frame * 192, 32, 192, 104), tone)


## Fathoms painted on the rock. Nobody measured past the masonry.
func _draw_marks() -> void:
	var step := 10.0 * FATHOM * 2.0
	var first := int(floorf(_scroll / step))
	for i in range(first, first + 3):
		var y := i * step + 60.0
		if i >= 0 and y < _floor - 20.0 and y < _carved_at - 20.0:
			var n: int = 20 + i * 20 + [0, 1, 2, 3, 2, 3][_from] * 260
			_marks.draw_rect(Rect2(66, y, 16, 1), Color(Art.CREAM, 0.4))
			_marks.draw_string(_font, Vector2(40, y + 4), str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(Art.CREAM, 0.4))


func _draw_things() -> void:
	if _carved_at != NOT_YET and absf(_carved_at - _scroll - 200.0) < 400.0:  # fallen rock where the walls change
		var rock := Art.tex("drop_junk")
		for i in 6:
			_stuff.draw_texture_rect_region(rock, Rect2(-8.0 + i * 20.0 + (258.0 if i > 2 else 0.0) + 40.0 * int(i > 2), _carved_at - 14.0 + (i % 2) * 6.0, 48, 24), Art.cell(rock, 2, 4), Color(0.45, 0.55, 0.62))
	var end := _scroll + _view.y + 30.0
	for t in _things:
		if t.pos.y > end:
			continue
		match t.kind:
			JUNK:
				var tex := Art.tex("drop_junk")
				_stuff.draw_set_transform(t.pos.round(), t.angle + sin(_time * 0.9 + t.phase) * 0.03)
				_stuff.draw_texture_rect_region(tex, Rect2(-24, -12, 48, 24), Art.cell(tex, t.frame, 4))
			MINE:
				var tex := Art.tex("mine")
				_stuff.draw_set_transform(t.pos.round())
				_stuff.draw_line(Vector2(0, 11), Vector2(sin(_time + t.phase) * 3.0, 34), Color(Art.INK, 0.6), 1.0)
				_stuff.draw_texture_rect_region(tex, Rect2(-11, -11, 22, 22), Art.cell(tex, 1 if t.lit and int(_time * 12.0) % 2 else 0, 3))
			FISH:
				var tex := Art.tex("fish")
				_stuff.draw_set_transform(t.pos.round())
				_stuff.draw_texture_rect_region(tex, Rect2(-5, -4, 10.0 * signf(t.reach), 8), Art.cell(tex, t.frame * 2 + int(_time * 9.0 + t.phase) % 2, 6))
			PEARL:
				_draw_pearl(t.pos, int(_time * 7.0 + t.phase * 2.0) % 4, 1.0)
			CRATE:
				_stuff.draw_set_transform(t.pos.round(), sin(_time * 1.1 + t.phase) * 0.12)
				_stuff.draw_texture(Art.tex("crate"), Vector2(-9, -11))
	for p in _loose:
		_draw_pearl(p.pos, int(p.age * 14.0) % 4, 1.0 - p.age / 1.1)
	_stuff.draw_set_transform(Vector2.ZERO)


func _draw_pearl(at: Vector2, frame: int, a: float) -> void:
	var tex := Art.tex("pearl")
	_stuff.draw_set_transform(Vector2.ZERO)
	_stuff.draw_texture_rect_region(tex, Rect2((at - Vector2(5, 5)).round(), Vector2(10, 10)), Art.cell(tex, frame, 4), Color(1, 1, 1, a))


func _draw_rope() -> void:
	var tex := Art.tex("chain")
	var i := 0
	var left := 2.0  ## to the next link
	for n in range(1, LINKS):
		var a := _rope[n - 1]
		var d := _rope[n] - a
		var far := d.length()
		while left < far:
			_line.draw_set_transform((a + d * left / far).round(), d.angle())
			_line.draw_texture_rect_region(tex, Rect2(-3, -3, 6, 6), Art.cell(tex, i % 2, 2))
			i += 1
			left += Anchor.LINK
		left -= far
	var sheet := Art.tex("anchor_rot")
	var way := (_rope[-1] - _rope[-3]).angle() if _state == &"sink" else PI / 2.0
	var turn := posmod(roundi(way / (TAU / 16.0)), 16)
	var row := Anchor.KINDS.find(Game.run.anchor)
	_line.draw_set_transform(Vector2.ZERO)
	_line.draw_texture_rect_region(sheet, Rect2((_rope[-1] - Vector2(12, 12)).round(), Vector2(24, 24)), Rect2(turn * 24, row * 24, 24, 24))


## The next depth, seen from the side.
func _draw_ground() -> void:
	if _floor == NOT_YET:
		return
	var theme := _next_theme if ResourceLoader.exists(Art.DIR + "tiles_%s.png" % _next_theme) else "trench"
	var tiles := Art.tex("tiles_" + theme)
	var plants := Art.tex("plants_" + theme)
	for p: Array in _plants:
		var wide := -16.0 if p[2] else 16.0
		_ground.draw_texture_rect_region(plants, Rect2(roundf(p[0]), _floor - 23.0, wide, 24), Art.cell(plants, p[1], 4))
	for x in range(-7, 38):
		var at := Vector2(x * 16, _floor)
		var bump := posmod(x * 7, 3) - 1
		_ground.draw_texture_rect_region(tiles, Rect2(at.x, at.y + bump, 16, 16), Rect2((x * 5 % 4 + 4) % 4 * 16, 0, 16, 16))
		for k in range(1, 6):
			_ground.draw_texture_rect_region(tiles, Rect2(at.x, at.y + k * 16 - 1, 16, 16),
				Rect2((posmod(x * 3 + k * 5, 4)) * 16, 16, 16, 16), Color.WHITE.darkened(0.1 * k))
		_ground.draw_rect(Rect2(at.x, at.y + bump, 16, 1), _rim().lightened(0.25))
		_ground.draw_rect(Rect2(at.x, at.y + bump + 1, 16, 1), _rim())


func _rim() -> Color:
	return Room.RIM.get(_next_theme, Color("3b8f76"))


func _draw_glow() -> void:
	var t := Art.tex("glow")
	var up := Vector2(0, -_scroll)
	_disc(t, Vector2(_x, _deep - 4.0) + up, 64.0, Color(Art.GOLD, 0.10))
	_disc(t, Vector2(_x, _deep - 6.0) + up, 22.0, Color(Art.MINT, 0.22))
	for s in _things:
		if s.pos.y > _scroll + _view.y + 30.0:
			continue
		if s.kind == PEARL:
			_disc(t, s.pos + up, 9.0, Color(Art.CREAM, 0.16))
		elif s.kind == MINE:
			_disc(t, s.pos + up, 24.0 if s.lit else 13.0, Color(Art.RED, 0.55 if s.lit and int(_time * 12.0) % 2 else 0.22))
	if not _carved.is_empty():
		var beat := 0.35 + 0.65 * maxf(0.0, sin(_time * 1.1))
		var tall := float(ROW * 10)
		for c in _stars:
			var y := c.y + ceilf((_scroll - 20.0 - c.y) / tall) * tall
			while y < _scroll + _view.y + 20.0:
				if y > _carved_at + 8.0 and y < _floor:
					_disc(t, Vector2(c.x, y) + up, 19.0, Color(Color("acd152") if _from == 3 else Art.GOLD, 0.16 * beat))
				y += tall
	if _from == TO_TIDE:
		_draw_falls()
	var long := 5.0 + 34.0 * _lean
	for s in _streaks:
		_glow.draw_rect(Rect2(roundf(s.x), roundf(s.y), 1, roundf(long * s.z)), Color(Art.FOAM, (0.10 + 0.22 * _lean) * s.z))
	if _floor != NOT_YET:  # the bed glows a little, so you see it coming
		for i in range(1, 9):
			_glow.draw_rect(Rect2(-112, _floor - _scroll - i * 5.0, WIDE + 224.0, i * 5.0), Color(_rim(), 0.022))


## Water running down both walls, faster than the diver sinks.
func _draw_falls() -> void:
	var top := maxf(0.0, _carved_at - _scroll)
	for i in 14:
		var x := 6.0 + (i % 7) * 12.0 + (i * 5 % 4) * 2.0
		if i > 6:
			x = WIDE - x
		var wide := 3.0 + i * 7 % 4
		_glow.draw_rect(Rect2(x, top, wide, _view.y - top), Color(0.25, 0.6, 0.8, 0.16))
		for j in 5:
			var long := 22.0 + (i * 13 + j * 29) % 40
			var y := fposmod(j * 74.0 + i * 41.0 + _time * (150.0 + i % 3 * 40.0) - _scroll * 0.35, _view.y + 90.0) - 70.0
			if y > top:
				_glow.draw_rect(Rect2(x + (i + j) % int(wide), roundf(y), 1, long), Color(0.75, 0.95, 1.0, 0.4))


func _disc(t: Texture2D, at: Vector2, r: float, tone: Color) -> void:
	_glow.draw_texture_rect(t, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, tone)


func _draw_score() -> void:
	var y := 8.0
	var a := clampf(_time * 2.0 - 0.6, 0.0, 1.0)
	if _state != &"stand":
		var hot := clampf((_mult - 1.0) / (BEST - 1.0), 0.0, 1.0)
		var tone := Art.CREAM.lerp(Art.GOLD, minf(hot * 2.0, 1.0)).lerp(Art.CORAL, maxf(hot * 2.0 - 1.0, 0.0) * 0.6)
		var hop := -1.0 if heavy and int(_time * 14.0) % 2 and _mult < BEST else 0.0
		_words("x%.1f" % _mult, Vector2(240, y + 15.0 + hop), 20, Color(tone, a))
		_score.draw_rect(Rect2(215, y + 19, 50, 4), Color(Art.INK, 0.8 * a))
		_score.draw_rect(Rect2(216, y + 20, roundf(48.0 * hot), 2), Color(tone, a))
		var pearl := Art.tex("pearl")
		var text := "+%d" % gained
		var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 13.0
		var up := -2.0 if _pop > 0.4 else 0.0
		_score.draw_texture_rect_region(pearl, Rect2(roundf(240.0 - w / 2.0), y + 26.0 + up, 10, 10), Art.cell(pearl, 0, 4), Color(1, 1, 1, a))
		_words(text, Vector2(240 + 6, y + 35.0 + up), 10, Color(Art.GOLD if _pop > 0.4 else Art.CREAM, a))
	else:
		var rise := ease(clampf(_rest * 3.0, 0.0, 1.0), 0.3)
		var c := Color(1, 1, 1, rise)
		_words("%d pearls" % gained, Vector2(240, 96.0 - 8.0 * rise), 20, Color(Art.GOLD, c.a))
		if _rest > 0.35:
			_words("Not a scratch" if hits == 0 else "Best multiplier x%.1f" % _best_mult, Vector2(240, 104), 10, Art.CREAM)
	if _from == 0 and _time > 0.7 and _time < 5.0:
		var fade := minf(_time - 0.7, 1.0) * clampf(5.0 - _time, 0.0, 1.0)
		_words("Left and right to steer", Vector2(240, _view.y - 34), 10, Color(Art.CREAM, fade))
		_words("Hold attack to sink faster and earn more", Vector2(240, _view.y - 21), 10, Color(Art.CREAM, fade))


func _words(text: String, at: Vector2, size: int, tone: Color) -> void:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := (at - Vector2(w / 2.0, 0)).round()
	var d := size / 10
	for o: Vector2 in [Vector2(d, 0), Vector2(-d, 0), Vector2(0, d), Vector2(0, -d)]:
		_score.draw_string(_font, p + o, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(Art.INK, tone.a))
	_score.draw_string(_font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, tone)


# --------------------------------------------------------------------------- autopilot
## For automatic runs: `drop.brain = drop.autopilot`. Looks at 15 lanes and takes the best one.
func autopilot() -> void:
	var best := _x
	var score := -INF
	for i in 15:
		var x := lerpf(LEFT, RIGHT, i / 14.0)
		var s := -absf(x - _x) * 0.02
		for t in _things:
			var ahead := t.pos.y - _deep
			if ahead < -14.0 or ahead > 190.0:
				continue
			var off := absf(t.pos.x - x)
			if t.kind == PEARL:
				s += maxf(0.0, 1.0 - off / 22.0) * (1.0 - ahead / 200.0)
			elif t.kind != CRATE:
				var width := 42.0 if t.kind == JUNK else 34.0
				if off < width:
					s -= 6.0 * (1.2 - ahead / 200.0)
				elif (x - t.pos.x) * (_x - t.pos.x) < 0.0 and ahead < 34.0:  # can't cross in time
					s -= 5.0
		if s > score:
			score = s
			best = x
	steer = clampf((best - _x) / 10.0, -1.0, 1.0)
	heavy = score > -1.0
