class_name Fx
extends Node2D
## Short-lived effects, all drawn by hand. `floor_layer` sits under the actors, this node above them.

const MAX_DECALS := 90


class Bit:
	var pos: Vector2
	var vel: Vector2
	var color: Color
	var size: float
	var life: float
	var age := 0.0
	var drag := 4.0
	var rise := 0.0


class Word:
	var pos: Vector2
	var text: String
	var color: Color
	var size: int
	var life := 0.7
	var age := 0.0


class Mark:
	var kind: StringName  ## ring, circle (telegraph), line (telegraph), bolt, disc
	var a: Vector2
	var b: Vector2
	var radius: float
	var width: float
	var color: Color
	var life: float
	var age := 0.0
	var points: PackedVector2Array


var world: World
var floor_layer := Node2D.new()
var decal_layer := Node2D.new()

var _bits: Array[Bit] = []
var _labels: Array[Word] = []
var _shapes: Array[Mark] = []
var _decals: Array = []
var _ghosts: Array[Sprite2D] = []
var font: Font
var hurry := 1.0  ## warnings run this much faster while hurried enemies take their turn
var _ghost_material := ShaderMaterial.new()


func _ready() -> void:
	_ghost_material.shader = load("res://scripts/ghost.gdshader")
	material = Art.unlit()
	floor_layer.material = Art.unlit()
	floor_layer.draw.connect(_draw_floor)
	decal_layer.draw.connect(_draw_decals)
	font = load("res://assets/fonts/dw.fnt")


# --------------------------------------------------------------------- making
## opts: size, life, drag, rise, dir (Vector2) and spread (radians) for a cone
func burst(pos: Vector2, color: Color, count := 8, speed := 90.0, opts := {}) -> void:
	var spread: float = opts.get("spread", TAU)
	var base: float = opts.dir.angle() if opts.has("dir") else 0.0
	for i in count:
		var b := Bit.new()
		b.pos = pos
		b.vel = Vector2.from_angle(base + randf_range(-0.5, 0.5) * spread) * speed * randf_range(0.35, 1.0)
		b.color = color.lightened(randf_range(0.0, 0.25)) if randf() < 0.5 else color
		b.size = opts.get("size", 2.0) * randf_range(0.6, 1.3)
		b.life = opts.get("life", 0.4) * randf_range(0.6, 1.2)
		b.drag = opts.get("drag", 4.0)
		b.rise = opts.get("rise", 0.0)
		_bits.append(b)


func bubbles(pos: Vector2, count := 6) -> void:
	for i in count:
		var b := Bit.new()
		b.pos = pos + Vector2(randf_range(-7, 7), randf_range(-5, 5))
		b.vel = Vector2(randf_range(-12, 12), randf_range(-10, -30))
		b.color = Color("c8f2d4", 0.8)
		b.size = randf_range(1.0, 2.6)
		b.life = randf_range(0.4, 0.9)
		b.drag = 0.6
		b.rise = 30.0
		_bits.append(b)


func number(pos: Vector2, amount: float, color := Color.WHITE, big := false) -> void:
	text(pos + Vector2(randf_range(-5, 5), -8), str(roundi(amount)), color, 20 if big else 10)


## Returns a handle for unsay().
func text(pos: Vector2, string: String, color := Color.WHITE, font_size := 10, life := 0.7) -> Word:
	var l := Word.new()
	l.pos = pos
	l.text = string
	l.color = color
	l.size = font_size
	l.life = life
	_labels.append(l)
	return l


## Takes a text away early, usually because the next one belongs in the same place.
func unsay(word: Word) -> void:
	_labels.erase(word)


func ring(pos: Vector2, radius: float, color: Color, time := 0.3, width := 2.0) -> void:
	_shape(&"ring", pos, pos, radius, width, color, time)


## A filled flash that opens up from the middle; good under explosions.
func disc(pos: Vector2, radius: float, color: Color, time := 0.12) -> void:
	_shape(&"disc", pos, pos, radius, 0.0, color, time)


## Both warnings return a handle for cancel().
func warn_circle(pos: Vector2, radius: float, time: float) -> Mark:
	return _shape(&"circle", pos, pos, radius, 1.0, Art.RED, time / hurry)


func warn_line(from: Vector2, to: Vector2, width: float, time: float) -> Mark:
	return _shape(&"line", from, to, 0.0, width, Art.RED, time / hurry)


## Takes a warning off the floor early, for an attack that isn't coming any more.
func cancel(mark: Mark) -> void:
	_shapes.erase(mark)


func bolt(from: Vector2, to: Vector2, color: Color) -> void:
	var s := _shape(&"bolt", from, to, 0.0, 1.0, color, 0.18)
	var n := maxi(2, int(from.distance_to(to) / 9.0))
	var side := (to - from).orthogonal().normalized()
	for i in n + 1:
		var wobble := 0.0 if i == 0 or i == n else randf_range(-6, 6)
		s.points.append(from.lerp(to, i / float(n)) + side * wobble)


## A straight flash along a line, for shots too quick to see.
func streak(from: Vector2, to: Vector2, color: Color, time := 0.15, width := 6.0) -> void:
	_shape(&"streak", from, to, 0.0, width, color, time)


func decal(pos: Vector2, color: Color) -> void:
	if world.room.pit_at(pos):
		return
	_decals.append([pos.round() - Vector2(12, 12), color, randi() % 4])
	if _decals.size() > MAX_DECALS:
		_decals.pop_front()
	decal_layer.queue_redraw()


## Clears the floor marks around `pos`; the floor there is gone.
func wipe_decals(pos: Vector2, r: float) -> void:
	_decals = _decals.filter(func(d: Array) -> bool: return (d[0] + Vector2(12, 12)).distance_to(pos) > r)
	decal_layer.queue_redraw()


func ghost(sprite: Sprite2D, color: Color, time := 0.2) -> void:
	var g := Sprite2D.new()
	g.texture = sprite.texture
	g.hframes = sprite.hframes
	g.vframes = sprite.vframes
	g.frame = sprite.frame
	g.flip_h = sprite.flip_h
	g.offset = sprite.offset
	g.transform = sprite.global_transform
	g.modulate = color
	g.material = _ghost_material
	g.set_meta("left", time)
	g.set_meta("time", time)
	floor_layer.add_child(g)
	_ghosts.append(g)


func _shape(kind: StringName, a: Vector2, b: Vector2, radius: float, width: float, color: Color, time: float) -> Mark:
	var s := Mark.new()
	s.kind = kind
	s.a = a
	s.b = b
	s.radius = radius
	s.width = width
	s.color = color
	s.life = time
	_shapes.append(s)
	return s


# -------------------------------------------------------------------- running
func tick(dt: float) -> void:
	for i in range(_bits.size() - 1, -1, -1):
		var b := _bits[i]
		b.age += dt
		if b.age >= b.life:
			_bits.remove_at(i)
			continue
		b.vel = b.vel * maxf(0.0, 1.0 - b.drag * dt) + Vector2(0, -b.rise * dt)
		b.pos += b.vel * dt
	for i in range(_labels.size() - 1, -1, -1):
		var l := _labels[i]
		l.age += dt
		l.pos.y -= 34.0 * dt * (1.0 - l.age / l.life)
		if l.age >= l.life:
			_labels.remove_at(i)
	for i in range(_shapes.size() - 1, -1, -1):
		_shapes[i].age += dt
		if _shapes[i].age >= _shapes[i].life:
			_shapes.remove_at(i)
	for i in range(_ghosts.size() - 1, -1, -1):
		var g := _ghosts[i]
		var left: float = g.get_meta("left") - dt
		g.set_meta("left", left)
		g.modulate.a = 0.5 * left / g.get_meta("time")
		if left <= 0.0:
			g.queue_free()
			_ghosts.remove_at(i)
	queue_redraw()
	floor_layer.queue_redraw()


func _draw() -> void:
	for s in _shapes:
		var k := s.age / s.life
		var c := s.color
		match s.kind:
			&"ring":
				c.a *= 1.0 - k * k
				draw_arc(s.a, maxf(1.0, s.radius * (1.0 - pow(1.0 - k, 3))), 0, TAU, 40, c, maxf(1.0, s.width * (1.0 - k)))
			&"disc":
				# a solid flash that hollows out from the middle
				var hole := s.radius * clampf(k * 1.5 - 0.35, 0.0, 1.0)
				var thick := s.radius - hole
				if thick > 0.5:
					draw_arc(s.a, hole + thick / 2.0, 0, TAU, 40, c, thick)
			&"streak":
				c.a *= 1.0 - k
				draw_line(s.a, s.b, c, maxf(1.0, s.width * (1.0 - k)))
			&"bolt":
				c.a *= 1.0 - k
				draw_polyline(s.points, c, 3.0)
				draw_polyline(s.points, Color(1, 1, 1, c.a), 1.0)
	for b in _bits:
		var r := maxf(1.0, roundf(b.size * (1.0 - b.age / b.life * 0.6)))
		draw_rect(Rect2((b.pos - Vector2(r, r) * 0.5).round(), Vector2(r, r)), b.color)
	for l in _labels:
		var c := l.color
		c.a = clampf((l.life - l.age) / 0.2, 0.0, 1.0)
		var w := font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.size).x
		var at := (l.pos - Vector2(w / 2.0, 0)).round()
		for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			draw_string(font, at + d, l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.size, Color(Art.INK, c.a))
		draw_string(font, at, l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.size, c)


func _draw_floor() -> void:
	for s in _shapes:
		var k := s.age / s.life
		if s.kind == &"circle":
			floor_layer.draw_circle(s.a, s.radius, Color(s.color, 0.16))
			floor_layer.draw_circle(s.a, s.radius * k, Color(s.color, 0.28))
			floor_layer.draw_arc(s.a, s.radius, 0, TAU, 40, Color(s.color, 0.8), 1.0)
		elif s.kind == &"line":
			floor_layer.draw_line(s.a, s.b, Color(s.color, 0.16), s.width)
			floor_layer.draw_line(s.a, s.b, Color(s.color, 0.32), s.width * k)


func _draw_decals() -> void:
	var t := Art.tex("splat")
	for d: Array in _decals:
		decal_layer.draw_texture_rect_region(t, Rect2(d[0], Vector2(24, 24)), Art.cell(t, d[2], 4), d[1])
