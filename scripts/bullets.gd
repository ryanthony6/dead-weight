class_name Bullets
extends Node2D
## Every enemy projectile, kept in one list and drawn in one go.

const KINDS := {&"shot": 0, &"spine": 1, &"pearl": 2, &"ink": 3, &"spark": 4, &"wave": 5, &"star": 6, &"glyph": 7,
	&"candle": 0}
const GLOW := {&"shot": Color("ea7f38"), &"spine": Color("f9aaa2"), &"pearl": Color("c8f2d4"),
	&"ink": Color("80459a"), &"spark": Color("fdeea0"), &"wave": Color("79d3b2"),
	&"star": Color("acd152"), &"glyph": Color("bd86d6"),
	&"candle": Color("5b93c4")}
const POINTED := [&"spine", &"wave"]
const FRAMES := 8
const BEND := 0.55  ## rad/s that shots turn toward a diver who is being watched


class Shot:
	var kind: StringName
	var pos: Vector2
	var vel: Vector2
	var radius: float
	var life: float
	var accel: float
	var turn: float
	var source: String
	var age := 0.0


var world: World
var list: Array[Shot] = []


func _ready() -> void:
	material = Art.unlit()


## opts: radius (4), life (6 s), accel (px/s² along its path), turn (rad/s), source ("a stray shot")
func fire(kind: StringName, pos: Vector2, vel: Vector2, opts := {}) -> void:
	var s := Shot.new()
	s.kind = kind
	s.pos = pos
	s.vel = vel
	s.radius = opts.get("radius", 4.0)
	s.life = opts.get("life", 6.0)
	s.accel = opts.get("accel", 0.0)
	s.turn = opts.get("turn", 0.0)
	s.source = opts.get("source", "a stray shot")
	list.append(s)


func ring(kind: StringName, pos: Vector2, count: int, speed: float, offset := 0.0, opts := {}) -> void:
	for i in count:
		fire(kind, pos, Vector2.from_angle(offset + i * TAU / count) * speed, opts)


func clear() -> void:
	for s in list:
		world.fx.burst(s.pos, GLOW[s.kind], 3, 40.0)
	list.clear()


## Removes every shot the segment touches, for charms that stop them. The anchor goes straight through.
func cut(a: Vector2, b: Vector2, r: float) -> int:
	var n := 0
	for i in range(list.size() - 1, -1, -1):
		var s := list[i]
		if Geometry2D.get_closest_point_to_segment(s.pos, a, b).distance_to(s.pos) < r + s.radius:
			_pop(i)
			n += 1
	return n


func tick(dt: float) -> void:
	var diver := world.player
	var mirror := diver.state == Player.ROLL and Game.run.stacks(&"mirror") > 0
	var pace := Hex.HURRY if Game.run.curse == &"frenzy" else 1.0
	for i in range(list.size() - 1, -1, -1):
		var s := list[i]
		s.age += dt
		if s.accel != 0.0:
			s.vel += s.vel.normalized() * s.accel * dt
		if s.turn != 0.0:
			s.vel = s.vel.rotated(s.turn * dt)
		if Game.run.weakness == &"watched":
			s.vel = s.vel.rotated(clampf(s.vel.angle_to(world.player.global_position - s.pos), -BEND * dt, BEND * dt))
		var before := s.pos
		s.pos += (s.vel * pace + world.terrain.push_at(s.pos, true)) * dt
		if s.age > s.life or world.room.wall_at(s.pos):
			_pop(i)
		elif mirror and Feature.near_segment(diver.global_position, before, s.pos) < s.radius + 9.0:
			world.gear.send_back(s)
			_pop(i)
		elif world.hurt_player_segment(before, s.pos, s.radius, s.source):
			_pop(i)
	queue_redraw()


func _pop(i: int) -> void:
	world.fx.burst(list[i].pos, GLOW[list[i].kind], 4, 55.0)
	list.remove_at(i)


func _draw() -> void:
	var t := Art.tex("bullets")
	var glow := Art.tex("glow")
	for s in list:
		var g: Color = GLOW[s.kind]
		g.a = 0.35
		draw_texture_rect(glow, Rect2(s.pos - Vector2(14, 14), Vector2(28, 28)), false, g)
	for s in list:
		var angle := s.vel.angle() if s.kind in POINTED else 0.0
		draw_set_transform(s.pos.round(), angle)
		if s.kind == &"candle":  # one of the Countess's own lights
			var light := Art.tex("countess_light")
			draw_texture_rect_region(light, Rect2(-5, -5, 10, 10), Art.cell(light, int(s.age * 10.0) % 2, 2))
			continue
		draw_texture_rect_region(t, Rect2(-6, -6, 12, 12), Art.cell(t, KINDS[s.kind], FRAMES))
	draw_set_transform(Vector2.ZERO)
