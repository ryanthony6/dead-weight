extends Feature
## Bronze lions round the walls, each fed by the nearest weight plate through a channel in the floor. While the anchor lies on
## the plate its lions breathe sunlight down their lanes. The light burns whoever stands in it, the diver too. After a few seconds
## they are spent, and they only recover with the plate up, so an anchor left lying there does nothing more.

const WARM := 0.7  ## seconds the lanes are marked before the light comes
const WORK := 3.2
const REST := 6.5  ## after a full turn of work; less after a short one
const LEAST := 0.35  ## but at least this much of it
const WIDE := 20.0  ## of a lane
const BEAT := 0.25  ## seconds between two burns
const DAMAGE := 6.0
const HUM := 0.8  ## length of the sound

enum { READY, WARMING, BREATHING, SPENT }


class Lion:
	var cell: Vector2i
	var dir: Vector2i
	var mouth: Vector2
	var end: Vector2  ## where its light meets a wall
	var sprite: Sprite2D
	var mark: Fx.Mark
	var channel: Array[Vector2] = []  ## stones between it and its plate


class Works:
	var plate: WeightPlate
	var lions: Array[Lion] = []
	var phase := READY
	var left := 0.0
	var span := 1.0  ## how long this rest takes in all
	var beat := 0.0
	var hum := 0.0


var works: Array[Works] = []
var _light := Node2D.new()  ## under everyone's feet, so nobody and no shot can hide in it
var _shine := Node2D.new()  ## a little of it on whoever stands there
var _age := 0.0


func setup(cells: Array[Vector2i]) -> void:
	var plates: Array[Vector2] = []
	var lions: Array[Vector2i] = []
	if cells.is_empty():
		_find_places(plates, lions)
	for c in cells:
		if world.room.marks[c] == "L":
			lions.append(c)
		elif world.room.marks.get(c + Vector2i.LEFT) != "P" and world.room.marks.get(c + Vector2i.UP) != "P":  # marked as a block of two by two
			plates.append(Vector2(c + Vector2i.ONE) * Room.T)
	for at in plates:
		var w := Works.new()
		w.plate = WeightPlate.put(world, at)
		works.append(w)
	for c in lions:
		_add_lion(c)
	for w: Works in works.filter(func(w: Works) -> bool: return w.lions.is_empty()):  # nothing to work, so no plate
		w.plate.take_out()
		works.erase(w)
	_light.material = Art.unlit()
	_light.draw.connect(_draw_light)
	add_child(_light)
	_shine.material = Art.unlit(true)
	_shine.z_index = 1
	_shine.draw.connect(_draw_shine)
	add_child(_shine)


## Two plates and a lion for each, for rooms whose layout has none.
func _find_places(plates: Array[Vector2], lions: Array[Vector2i]) -> void:
	var room := world.room
	for c in land.open_spots(8, 70.0, true):
		var at := room.centre(c)
		var alone := not Room.DIRS.any(func(d: Vector2i) -> bool: return room.marks.has(c + d))  # not halfway onto a spear floor
		if alone and plates.size() < 2 and plates.all(func(q: Vector2) -> bool: return q.distance_to(at) > 140.0):
			plates.append(at)
	var options := []
	for y in range(5, room.size.y - 4):
		for x in [1, room.size.x - 2]:
			var c := Vector2i(x, y)
			var way := 1 if x == 1 else -1
			if room.marks.has(c) or plates.any(func(q: Vector2) -> bool: return q.distance_to(room.centre(c)) < 50.0):
				continue
			var n := 0
			while room.value(c + Vector2i(n * way, 0)) in [0, Room.PIT, Room.PROP]:
				n += 1
			if n >= 12 and [Vector2i.ZERO, Vector2i.UP, Vector2i.DOWN].all(func(d: Vector2i) -> bool: return room.value(c + d) == 0):
				options.append([n + randf() * 8.0, c])
	options.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for o: Array in options:
		var c: Vector2i = o[1]
		if lions.size() < plates.size() and lions.all(func(q: Vector2i) -> bool: return absi(q.y - c.y) >= 4 and q.x != c.x):
			lions.append(c)


func _add_lion(c: Vector2i) -> void:
	if works.is_empty():
		return
	var l := Lion.new()
	l.cell = c
	for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:  # it has its back to a wall
		if world.room.value(c - d) == Room.WALL:
			l.dir = d
			break
	var at := world.room.centre(c)
	l.sprite = stand("lion", 9, at + Vector2(0, 7), Vector2(0, -12))
	l.sprite.flip_h = l.dir.x < 0
	block(c, Vector2(16, 14))
	l.mouth = at + Vector2(l.dir) * 10.0
	l.end = l.mouth
	while not world.room.wall_at(l.end + Vector2(l.dir) * 4.0):
		l.end += Vector2(l.dir) * 4.0
	var best := works[0]
	for w in works:
		if w.plate.position.distance_to(at) < best.plate.position.distance_to(at):
			best = w
	best.lions.append(l)
	_lay_channel(l, best.plate.position, at)
	_pose(l, 0)


## Along the lane first, then across to the plate.
func _lay_channel(l: Lion, plate: Vector2, at: Vector2) -> void:
	var bend := Vector2(plate.x, at.y) if l.dir.x != 0 else Vector2(at.x, plate.y)
	for leg: Array in [[at, bend], [bend, plate]]:
		var from: Vector2 = leg[0]
		var n := int(from.distance_to(leg[1]) / 8.0)
		for i in n:
			var p := from.move_toward(leg[1], i * 8.0)
			var under := absf(p.x - plate.x) < 18.0 and absf(p.y - plate.y) < 18.0
			if not under and world.room.value(world.room.cell(p)) in [0, Room.PROP]:
				l.channel.append(p)


func _pose(l: Lion, look: int) -> void:
	l.sprite.frame = (0 if l.dir.x != 0 else (3 if l.dir.y > 0 else 6)) + look


# ------------------------------------------------------------------------ running
func tick(dt: float) -> void:
	_age += dt
	for w in works:
		w.plate.wanted = w.phase != SPENT and w.lions.any(_has_prey)
		match w.phase:
			READY:
				if w.plate.pressed:
					_go(w, WARMING, WARM)
					for l in w.lions:
						l.mark = world.fx.warn_line(l.mouth, l.end, WIDE, WARM)
			WARMING:
				w.left -= dt
				if not w.plate.pressed:
					for l in w.lions:
						world.fx.cancel(l.mark)
					_go(w, READY, 0.0)
				elif w.left <= 0.0:
					_go(w, BREATHING, WORK)
					w.beat = 0.0
					w.hum = 0.0
					world.shake(2.0)
					world.charge(0.02)
			BREATHING:
				w.left -= dt
				_burn(w, dt)
				if w.left <= 0.0 or not w.plate.pressed:
					w.span = REST * maxf(LEAST, 1.0 - maxf(w.left, 0.0) / WORK)
					_go(w, SPENT, w.span)
			SPENT:
				if not w.plate.pressed:
					w.left -= dt
				w.plate.rested = 1.0 - w.left / w.span
				if w.left <= 0.0:
					_go(w, READY, 0.0)
	_light.queue_redraw()
	_shine.queue_redraw()


func _go(w: Works, phase: int, seconds: float) -> void:
	w.phase = phase
	w.left = seconds
	w.plate.tired = phase == SPENT
	for l in w.lions:
		_pose(l, 1 if phase == BREATHING else (2 if phase == SPENT else 0))
	queue_redraw()


func _has_prey(l: Lion) -> bool:
	return not world.touching(l.mouth, l.end, WIDE / 2.0 - 4.0).is_empty()


func _burn(w: Works, dt: float) -> void:
	w.hum -= dt
	if w.hum <= 0.0:
		w.hum = HUM
		Sfx.play(&"sunbeam", 0.0, -3.0)
	w.beat -= dt
	var strikes := w.beat <= 0.0
	if strikes:
		w.beat = BEAT
	var burnt := {}  # two lights in one lane burn no worse than one
	for l in w.lions:
		if strikes:
			for e in world.touching(l.mouth, l.end, WIDE / 2.0 - 4.0):
				if burnt.has(e):
					continue
				burnt[e] = true
				e.hurt(Hit.new(&"blast", DAMAGE * land.power(), Vector2.ZERO, 0.0, l.mouth))
				world.fx.burst(e.global_position + Vector2(0, -6), Art.GOLD, 3, 60.0, {rise = 60.0})
			for p in world._props:
				if not p.gone and near_segment(p.position, l.mouth, l.end) < WIDE / 2.0:
					p.smash()
		world.hurt_player_segment(l.mouth, l.end, WIDE / 2.0 - Player.HURT_RADIUS, "a lion's breath")
		if randf() < dt * 20.0:
			world.fx.burst(l.mouth.lerp(l.end, randf()), Art.CREAM, 1, 20.0, {life = 0.6, rise = 30.0})


func crowded(pos: Vector2) -> bool:
	return works.any(func(w: Works) -> bool: return w.lions.any(func(l: Lion) -> bool: return world.room.centre(l.cell).distance_to(pos) < 26.0))


## The marked lanes the bot sees by itself. This is for the light.
func peril(at: Vector2) -> float:
	for w in works:
		if w.phase == BREATHING:
			for l in w.lions:
				if near_segment(at, l.mouth, l.end) < WIDE / 2.0 + 8.0:
					return 1.6
	return 0.0


# ------------------------------------------------------------------------ looks
func _draw() -> void:
	for w in works:
		var tone: Color = [Color("977a4c"), Color("f8c450"), Color("fdeea0"), Color("7f9cae")][w.phase]
		for l in w.lions:
			for p in l.channel:
				draw_rect(Rect2(p - Vector2(2, 2), Vector2(5, 5)), Color("6f8ca0"))
				draw_rect(Rect2(p - Vector2(1, 1), Vector2(3, 3)), tone)


func _draw_light() -> void:
	for w in works:
		if w.phase != BREATHING:
			continue
		var open := minf(1.0, minf((WORK - w.left) / 0.12, w.left / 0.35))
		for l in w.lions:
			var side := Vector2(l.dir).orthogonal()
			var wide := WIDE * open * (1.0 + 0.05 * sin(_age * 21.0))
			_light.draw_line(l.mouth, l.end, Color(Art.GOLD, 0.45), wide)
			_light.draw_line(l.mouth, l.end, Color("fdeea0", 0.75), wide * 0.55)
			_light.draw_line(l.mouth, l.end, Color(1, 1, 1, 0.85), wide * 0.2)
			for s: float in [-0.5, 0.5]:  # hard edges, or it is lost on the pale floor
				_light.draw_line(l.mouth + side * wide * s, l.end + side * wide * s, Color(Art.ORANGE, 0.9), 1.0)
			var glow := Art.tex("glow")
			for at: Vector2 in [l.mouth, l.end]:
				_light.draw_texture_rect(glow, Rect2(at - Vector2(20, 20) * open, Vector2(40, 40) * open), false, Color("fdeea0", 0.8))


func _draw_shine() -> void:
	for w in works:
		if w.phase == BREATHING:
			for l in w.lions:
				_shine.draw_line(l.mouth, l.end, Color(Art.GOLD, 0.16), WIDE)
