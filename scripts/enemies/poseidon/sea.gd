class_name KingsSea
extends Node2D
## What Poseidon calls in: sharks down marked lanes and swordfish one after another. Everything that comes shows its
## line first and then follows it.

const SHARK_TELL := 1.15
const SHARK_SPEED := 470.0
const LANE := 34.0
const FISH_TELL := 0.75
const FISH_SPEED := 430.0


class Runner:
	var from: Vector2
	var to: Vector2
	var wait: float  ## until its line shows
	var tell: float
	var speed: float
	var wide: float
	var gone := 0.0  ## distance covered
	var shark := false
	var aimed := false  ## picks its line when it shows, at the diver
	var mark: Fx.Mark
	var sprite: Sprite2D


var world: World
var title := ""
var list: Array[Runner] = []
var _age := 0.0


func setup(w: World, who: String) -> void:
	world = w
	title = who


func busy() -> bool:
	return not list.is_empty()


func clear() -> void:
	for r in list:
		_drop(r)
	list.clear()


func _drop(r: Runner) -> void:
	world.fx.cancel(r.mark)
	if r.sprite:
		world.fx.burst(r.sprite.position, Art.FOAM, 8, 90.0)
		r.sprite.queue_free()


## Lanes right across the hall, all but `free` of them. One free lane is always next to the diver's own.
func sharks(free: int, down := false, quick := 1.0) -> void:
	var r := world.room.rect
	var p := world.player.global_position
	var long := r.size.y if not down else r.size.x
	var count := int(long / LANE)
	var here := clampi(int(((p.y - r.position.y) if not down else (p.x - r.position.x)) / long * count), 0, count - 1)
	var near := here + (1 if randf() < 0.5 else -1)
	if near < 0 or near >= count:
		near = here * 2 - near
	var open := [near]
	var rest := range(count).filter(func(i: int) -> bool: return i != near and i != here)
	rest.shuffle()
	open.append_array(rest.slice(0, free - 1))
	var way := 1.0 if randf() < 0.5 else -1.0
	for i in count:
		if i in open:
			continue
		var at := (i + 0.5) * long / count
		var s := Runner.new()
		if down:
			s.from = Vector2(r.position.x + at, r.position.y - 20.0)
			s.to = Vector2(r.position.x + at, r.end.y + 20.0)
		else:
			s.from = Vector2(r.position.x - 24.0, r.position.y + at)
			s.to = Vector2(r.end.x + 24.0, r.position.y + at)
		if way < 0.0:
			var swap := s.from
			s.from = s.to
			s.to = swap
		s.tell = SHARK_TELL / quick
		s.speed = SHARK_SPEED * randf_range(0.94, 1.06)
		s.wide = 11.0
		s.shark = true
		list.append(s)


## `count` of them round the king, each with its own line, one after the other.
func swordfish(at: Vector2, count: int, gap := 0.3, quick := 1.0) -> void:
	var r := world.room.rect.grow(-14.0)
	var out := at.direction_to(world.player.global_position).angle()
	for i in count:
		var s := Runner.new()
		var side := (i - (count - 1) / 2.0) / maxf(1.0, count - 1.0)
		s.from = (at + Vector2.from_angle(out + PI + side * 3.6) * Vector2(58.0, 44.0)).clamp(r.position, r.end)
		s.wait = i * gap / quick
		s.tell = FISH_TELL / quick
		s.speed = FISH_SPEED
		s.wide = 5.0
		s.aimed = true
		list.append(s)


func tick(dt: float) -> void:
	_age += dt
	for i in range(list.size() - 1, -1, -1):
		var r := list[i]
		if r.wait > 0.0:
			r.wait -= dt
			continue
		if r.sprite == null:
			_show(r)
		var way := r.from.direction_to(r.to)
		if r.tell > 0.0:
			r.tell -= dt
			r.sprite.modulate.a = minf(1.0, r.sprite.modulate.a + dt * 4.0)
			r.sprite.position = r.from - way * (8.0 * (1.0 - r.tell))
			if r.tell <= 0.0:
				Sfx.play(&"shark_pass" if r.shark else &"spine", 0.08, 0.0 if r.shark else -2.0, 1.0 if r.shark else 0.7)
			r.sprite.frame = int(_age * 8.0) % r.sprite.hframes
			continue
		var before := r.from + way * r.gone
		r.gone += r.speed * dt
		var now := r.from + way * r.gone
		r.sprite.position = now
		r.sprite.frame = int(_age * 16.0) % r.sprite.hframes
		world.hurt_player_segment(before, now, r.wide, title)
		if r.shark and randf() < 0.5:
			world.fx.burst(now - way * 20.0, Art.FOAM, 1, 40.0, {life = 0.5})
		if r.gone >= r.from.distance_to(r.to):
			_drop(r)
			list.remove_at(i)


func _show(r: Runner) -> void:
	if r.aimed:  # straight at the diver, and on until something stops it
		var way := r.from.direction_to(world.player.global_position)
		var long := 0.0
		while long < 520.0 and world.room.rect.has_point(r.from + way * (long + 8.0)):
			long += 8.0
		r.to = r.from + way * long
	r.mark = world.fx.warn_line(r.from, r.to, 28.0 if r.shark else 9.0, r.tell)
	r.sprite = Art.sprite("shark" if r.shark else "swordfish", 4 if r.shark else 2, false, false)
	r.sprite.position = r.from
	r.sprite.rotation = r.from.angle_to_point(r.to)
	r.sprite.flip_v = r.from.x > r.to.x
	r.sprite.modulate.a = 0.2
	add_child(r.sprite)


## For the bot: what is about to come through here.
func peril(at: Vector2) -> float:
	var d := 0.0
	for r in list:
		if r.sprite == null or r.tell > 0.0:
			continue  # its mark says enough
		var now := r.from + r.from.direction_to(r.to) * r.gone
		if Geometry2D.get_closest_point_to_segment(at, now, r.to).distance_to(at) < r.wide + 10.0:
			d += 1.6
	return d
