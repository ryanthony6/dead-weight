class_name KingSparks
extends Feature
## The younger king's lightning. Every line of it lies on the floor as a thin mark first and burns a moment later,
## exactly there, as far as the next wall.

const HOT := 4.0  ## half the width that burns
const TRUNK := 58.0  ## how far a fork runs before it splits
const SPLIT := 0.4  ## and by how much
const FAR := 320.0
const BLUE := Color("3a78d8")
const PALE := Color("8ad8ff")


class Bolt:
	var lines: Array[PackedVector2Array] = []
	var guide := 0.6  ## seconds left as a mark
	var tell := 0.6  ## out of this many
	var burn := 0.28
	var who := ""
	var lit := false


var list: Array[Bolt] = []
var _light := Node2D.new()
var _age := 0.0


static func install(w: World) -> KingSparks:
	var s := KingSparks.new()
	s.world = w
	s.land = w.terrain
	s.material = Art.unlit()
	w.terrain.add_child(s)
	w.terrain.parts.append(s)
	s._light.material = Art.unlit()
	s._light.z_index = 1
	s._light.draw.connect(s._draw_light)
	w._actors.add_child(s._light)
	return s


func remove() -> void:
	world.terrain.parts.erase(self)
	_light.queue_free()
	queue_free()


## Straight on, and then three ways.
func fork(from: Vector2, dir: Vector2, guide: float, who: String) -> void:
	var b := _bolt(guide, who)
	var at := from + dir * _open(from, dir, TRUNK)
	b.lines.append(PackedVector2Array([from, at]))
	if from.distance_to(at) < TRUNK - 5.0:
		return
	for side: float in [-1.0, 0.0, 1.0]:
		_run(b, at, dir.rotated(side * SPLIT))


## Out from the planted spear to all sides.
func star(at: Vector2, count: int, turn: float, guide: float, who: String) -> void:
	var b := _bolt(guide, who)
	for i in count:
		_run(b, at, Vector2.from_angle(turn + i * TAU / count))


func clear() -> void:
	list.clear()
	_light.queue_redraw()
	queue_redraw()


func _bolt(guide: float, who: String) -> Bolt:
	var b := Bolt.new()
	b.guide = guide
	b.tell = guide
	b.who = who
	list.append(b)
	return b


func _run(b: Bolt, from: Vector2, dir: Vector2) -> void:
	b.lines.append(PackedVector2Array([from, from + dir * _open(from, dir, FAR)]))


func _open(from: Vector2, dir: Vector2, most: float) -> float:
	var d := 0.0
	while d < most and not world.room.wall_at(from + dir * d):
		d += 4.0
	return minf(d, most)


func tick(dt: float) -> void:
	_age += dt
	for b: Bolt in list.duplicate():
		if b not in list:  # put out by the one before it
			continue
		if b.guide > 0.0:
			b.guide -= dt
			continue
		if not b.lit:
			b.lit = true
			world.shake(1.6)
			Sfx.play(&"zap", 0.08, -1.0)
			for l in b.lines:
				world.fx.burst(l[1], PALE, 3, 90.0, {life = 0.3})
		b.burn -= dt
		if b.burn <= 0.0:
			list.erase(b)
			continue
		for l in b.lines:
			world.hurt_player_segment(l[0], l[1], HOT, b.who)
	_light.queue_redraw()
	queue_redraw()


# --------------------------------------------------------------------- drawing
func _draw() -> void:
	for b in list:
		if b.guide <= 0.0:
			continue
		var near := 1.0 - b.guide / b.tell
		for l in b.lines:
			draw_line(l[0], l[1], Color(Art.RED, 0.12 + 0.14 * near), HOT * 2.0)
			draw_line(l[0], l[1], Color(Art.RED, 0.95 if int(_age * 26.0) % 3 else 0.5), 1.0)
			var at := l[0].lerp(l[1], fmod(_age * 1.7, 1.0))  # a spark running ahead along it
			draw_rect(Rect2((at - Vector2.ONE).round(), Vector2(2, 2)), Color.WHITE)


func _draw_light() -> void:
	var beat := int(_age * 24.0)
	for b in list:
		if b.guide > 0.0:
			continue
		var k := minf(1.0, b.burn * 9.0)
		for i in b.lines.size():
			var zig := _zigzag(b.lines[i][0], b.lines[i][1], beat * 7 + i)
			for w: Array in [[9.0, Color(BLUE, 0.35 * k)], [5.0, Color(BLUE, 0.9 * k)], [3.0, Color(PALE, k)], [1.0, Color(1, 1, 1, k)]]:
				_light.draw_polyline(zig, w[1], w[0])


func _zigzag(a: Vector2, b: Vector2, salt: int) -> PackedVector2Array:
	var n := maxi(2, int(a.distance_to(b) / 11.0))
	var side := a.direction_to(b).orthogonal()
	var out := PackedVector2Array([a])
	for i in range(1, n):
		out.append(a.lerp(b, i / float(n)) + side * (fposmod(sin((salt + i * 13) * 12.9898) * 43758.5, 1.0) - 0.5) * 9.0)
	out.append(b)
	return out


# ------------------------------------------------------------------- for the bot
func peril(at: Vector2) -> float:
	var worst := 0.0
	for b in list:
		for l in b.lines:
			if near_segment(at, l[0], l[1]) < HOT + 9.0:
				worst = 1.8
	return worst
