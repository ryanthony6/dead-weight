class_name Constellation
extends Feature
## Stars the Stargazer pins to the floor and joins up with burning lines. The finished figure shields it
## for as long as it is lit. Then, and not before, the stars are solid: the anchor knocks one out, and the
## two lines that hang on it.

const TELL := 0.8  ## seconds a star twinkles before it is there, and a line shows before it burns
const BEAT := 0.42  ## between one line and the next
const HOT := 3.0  ## half the width that burns
const KEEP := 48.0  ## never pinned closer to the diver than this
const TONE := Color("a6f0b4")


class Star:
	var at := Vector2.ZERO
	var tell := TELL
	var out := false


class Line:
	var a: Star
	var b: Star
	var wait := 0.0  ## until it begins to show
	var tell := TELL


var source := ""
var stars: Array[Star] = []
var lines: Array[Line] = []
var broken := false  ## a star is gone; this figure shields nobody any more
var whole := false  ## every line burns
var left := 0.0  ## seconds it stays lit once it is whole
var _age := 0.0
var _light := Node2D.new()


static func install(w: World, title: String) -> Constellation:
	var f := Constellation.new()
	f.world = w
	f.land = w.terrain
	f.source = title
	w.terrain.add_child(f)
	w.terrain.parts.append(f)
	f._light.material = Art.unlit(true)
	f._light.draw.connect(f._draw_light)
	w.fx.floor_layer.add_child(f._light)
	return f


## Round the middle of the room, alternately far out and nearer in, so that the figure never crosses
## itself and always leaves two wide cells: the inside and the outside.
func pin(count: int, seconds: float) -> void:
	clear()
	left = seconds
	var r := world.room.rect
	var p := world.player.global_position
	var turn := randf() * TAU
	for i in count:
		var way := Vector2.from_angle(turn + i * TAU / count + randf_range(-0.12, 0.12))
		var s := Star.new()
		s.at = r.get_center() + way * (r.size / 2.0 - Vector2(34, 34)) * (0.95 if i % 2 else 0.78)
		var off := s.at - p
		if off.length() < KEEP:
			s.at = p + (off.normalized() if off else way) * KEEP
		s.at = world.room.nearest_fit(s.at.clamp(r.position + Vector2(16, 16), r.end - Vector2(16, 16)), 8.0)
		s.tell = TELL + 0.12 * i
		stars.append(s)
	for i in count:
		var l := Line.new()
		l.a = stars[i]
		l.b = stars[(i + 1) % count]
		l.wait = TELL + 0.12 * count + BEAT * i
		lines.append(l)


func on() -> bool:
	return not stars.is_empty()


func shields() -> bool:
	return whole and not broken


func clear() -> void:
	for s in stars:
		if not s.out:
			world.fx.burst(s.at, TONE, 5, 60.0)
	stars.clear()
	lines.clear()
	broken = false
	whole = false
	_light.queue_redraw()


func remove() -> void:
	clear()
	world.terrain.parts.erase(self)
	_light.queue_free()
	queue_free()


func tick(dt: float) -> void:
	_age += dt
	if not on():
		return
	for s in stars:
		if s.tell > 0.0:
			s.tell -= dt
			if s.tell <= 0.0:
				Sfx.play(&"candle", 0.1, -4.0, 1.4)
				world.fx.burst(s.at, TONE, 8, 90.0)
	var burning := 0
	for l in lines:
		if l.wait > 0.0:
			l.wait -= dt
			if l.wait <= 0.0:
				Sfx.play(&"laser_charge", 0.1, -12.0, 1.4)
			continue
		if l.tell > 0.0:
			l.tell -= dt
			if l.tell <= 0.0:
				Sfx.play(&"shaft", 0.1, -9.0, 1.4)
			continue
		burning += 1
		world.hurt_player_segment(l.a.at, l.b.at, HOT, source)
	if not whole and burning == lines.size():
		whole = true
		world.shake(2.5)
		Sfx.play(&"sight", 0.0, -5.0)
		for s in stars:
			world.fx.ring(s.at, 26.0, TONE, 0.4, 3.0)
	if whole:
		left -= dt
		if left <= 0.0:
			clear()
	_light.queue_redraw()


## Never changes the anchor's flight.
func anchor_hit(anchor: Anchor, from: Vector2, to: Vector2) -> bool:
	for s in stars:
		if Feature.near_segment(s.at, from, to) < 9.0 + anchor.size():
			_knock_out(s)
	return false


func slam_at(pos: Vector2, r: float) -> void:
	for s in stars:
		if s.at.distance_to(pos) < r + 8.0:
			_knock_out(s)


func _knock_out(s: Star) -> void:
	if s.out:
		return
	if not whole:  # still only light
		world.fx.burst(s.at, TONE, 2, 50.0)
		return
	s.out = true
	lines = lines.filter(func(l: Line) -> bool: return l.a != s and l.b != s)
	Sfx.play(&"dome_crack", 0.05, -2.0, 1.5)
	world.shake(2.0)
	world.fx.burst(s.at, Art.CREAM, 20, 170.0, {size = 3.0})
	world.fx.ring(s.at, 30.0, Art.GOLD, 0.35, 3.0)
	if not broken:
		world.fx.text(s.at + Vector2(0, -20), "Shield down", Art.GOLD, 10, 0.9)
	broken = true
	left = minf(left, 3.0)


## The star that is easiest to get at from `here`.
func nearest(here: Vector2) -> Vector2:
	var best := Vector2.INF
	for s in stars:
		if whole and not s.out and s.at.distance_to(here) < best.distance_to(here):
			best = s.at
	return best


func peril(at: Vector2) -> float:
	for l in lines:
		if l.wait <= 0.0 and l.tell < 0.5 and Feature.near_segment(at, l.a.at, l.b.at) < HOT + 9.0:
			return 1.7
	return 0.0


func _draw_light() -> void:
	for l in lines:
		if l.wait > 0.0:
			continue
		var way := l.b.at - l.a.at
		if l.tell > 0.0:  # draws itself across, thin
			var k := 1.0 - l.tell / TELL
			_light.draw_line(l.a.at, l.b.at, Color(Art.RED, 0.35), HOT * 2.0)
			_light.draw_dashed_line(l.a.at, l.b.at, Color(Art.CORAL, 0.9 if int(_age * 22.0) % 3 else 0.4), 1.0, 5.0)
			_light.draw_line(l.a.at, l.a.at + way * k, Color(TONE, 0.8), 1.0)
			_light.draw_circle(l.a.at + way * k, 4.0, Color(TONE, 0.8))
			continue
		var beat := 1.0 + 0.2 * sin(_age * 24.0 + l.a.at.x)
		_light.draw_line(l.a.at, l.b.at, Color(TONE, 0.3), 13.0 * beat)
		_light.draw_line(l.a.at, l.b.at, Color(TONE, 0.75), HOT * 2.0)
		_light.draw_line(l.a.at, l.b.at, Color.WHITE, 2.0)
	for i in stars.size():
		var s := stars[i]
		if s.out:
			continue
		var grown := 1.0 - maxf(s.tell, 0.0) / (TELL + 0.12 * i)
		var r := (11.0 + 2.0 * sin(_age * 6.0 + i)) * (0.4 + 0.6 * grown)
		_light.draw_circle(s.at, r * 1.3, Color(TONE, 0.3 * grown))
		var turn := _age * 0.7 + i
		for j in 4:
			var dir := Vector2.from_angle(turn + j * PI / 2.0)
			var side := dir.orthogonal() * r * 0.26
			_light.draw_colored_polygon(PackedVector2Array([s.at + dir * r, s.at + side, s.at - side]), Color(Art.CREAM if whole else TONE, 0.5 + 0.5 * grown))
		if whole:  # solid now
			_light.draw_arc(s.at, 15.0 + sin(_age * 9.0), 0.0, TAU, 28, Color(Art.GOLD, 0.95), 1.5)
		if s.tell > 0.0:
			_light.draw_arc(s.at, 20.0 - 12.0 * grown, 0.0, TAU, 24, Color(TONE, 0.8), 1.0)
