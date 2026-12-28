class_name Dreams
extends Node2D
## Every so often a copy of the diver stays behind where a throw was made. Two seconds later it throws
## too, at you. The anchor bursts them, so watch where you throw from.

const WAIT := 2.0  ## from your throw to theirs
const AIM := 0.6  ## how long the aim is shown before that
const SPEED := 340.0
const REACH := 170.0


class Copy:
	var at: Vector2
	var age := 0.0
	var dir := Vector2.ZERO
	var flown := -1.0  ## how far its anchor is out, -1 before the throw
	var sprite: Sprite2D
	var mark: Fx.Mark
	var burst := false


var world: World
var most := 0  ## how many may stand around at once; 0 turns them off
var rest := 1.2  ## seconds between two copies
var copies: Array[Copy] = []

var _title := ""
var _wait := 0.0


func setup(w: World, title: String) -> void:
	world = w
	_title = title
	material = Art.unlit()
	w.player.did.connect(_on_did)


func _on_did(what: StringName) -> void:
	if what == &"throw" and _wait <= 0.0 and copies.size() < most:
		_wait = rest
		leave_one(world.player.global_position)


func leave_one(at: Vector2) -> void:
	var c := Copy.new()
	c.at = at
	c.sprite = Art.sprite("diver", Player.FRAMES, false, false)
	c.sprite.position = at
	c.sprite.offset = Vector2(0, -6)
	c.sprite.modulate = Color(0.75, 0.45, 1.0, 0.0)
	world._actors.add_child(c.sprite)
	copies.append(c)
	Sfx.play(&"gate", 0.1, -9.0, 1.7)


func clear() -> void:
	most = 0
	for c in copies:
		_vanish(c)
	copies.clear()


func tick(dt: float) -> void:
	_wait -= dt
	for i in range(copies.size() - 1, -1, -1):
		var c := copies[i]
		_tick_copy(c, dt)
		if c.burst or c.flown > REACH:
			_vanish(c)
			copies.remove_at(i)
	queue_redraw()


func _tick_copy(c: Copy, dt: float) -> void:
	var before := c.age
	c.age += dt
	var p := world.player
	if c.age < WAIT - AIM:
		c.dir = c.at.direction_to(p.global_position)
	elif before < WAIT - AIM:
		c.mark = world.fx.warn_line(c.at, c.at + c.dir * REACH, 11.0, AIM)
	if c.age >= WAIT and c.flown < 0.0:
		c.flown = 0.0
		Sfx.play(&"dream_throw")
	if c.flown >= 0.0:
		var from := c.at + c.dir * c.flown
		c.flown += SPEED * dt
		world.hurt_player_segment(from, c.at + c.dir * c.flown, 7.0, _title)
		if world.room.wall_at(c.at + c.dir * c.flown):
			c.flown = REACH + 1.0
	c.sprite.modulate.a = clampf(c.age, 0.0, 0.8) + 0.1 * sin(c.age * 12.0)
	c.sprite.flip_h = c.dir.x < 0.0
	c.sprite.frame = (12 if c.dir.y < -0.45 else 0) + (10 if c.age > WAIT - 0.1 else int(c.age * 4.0) % 4)
	var a := p.anchor
	var struck := a.state in [Anchor.FLYING, Anchor.RETURNING] and a.global_position.distance_to(c.at) < a.size() + 7.0
	if c.age > 0.5 and (struck or (p.state == Player.ZIP and p.global_position.distance_to(c.at) < 16.0)):
		c.burst = true
		world.charge(0.03)
		world.fx.text(c.at + Vector2(0, -14), "Gone", Art.LILAC)


func _vanish(c: Copy) -> void:
	world.fx.cancel(c.mark)
	world.fx.burst(c.at + Vector2(0, -6), Art.LILAC, 14, 90.0)
	c.sprite.queue_free()


## How much danger a spot is in from anchors already thrown, for the bot.
func peril(at: Vector2) -> float:
	for c in copies:
		if c.flown >= 0.0:
			var tip := c.at + c.dir * c.flown
			if Geometry2D.get_closest_point_to_segment(at, tip, c.at + c.dir * REACH).distance_to(at) < 15.0:
				return 1.6
	return 0.0


func _draw() -> void:
	var sheet := Art.tex("anchor_rot")
	var links := Art.tex("chain")
	for c in copies:
		if c.flown < 0.0:
			continue
		for i in int(c.flown / 6.0):
			draw_set_transform((c.at + c.dir * i * 6.0 + Vector2(0, -5)).round(), c.dir.angle())
			draw_texture_rect_region(links, Rect2(-3, -3, 6, 6), Art.cell(links, i % 2, 2), Color(0.8, 0.5, 1.0, 0.7))
		draw_set_transform((c.at + c.dir * c.flown + Vector2(0, -5)).round())
		var f := posmod(roundi(c.dir.angle() / TAU * Anchor.ANGLES), Anchor.ANGLES)
		draw_texture_rect_region(sheet, Rect2(-12, -12, 24, 24), Rect2(f * 24, 0, 24, 24), Color(0.85, 0.55, 1.0, 0.9))
	draw_set_transform(Vector2.ZERO)
