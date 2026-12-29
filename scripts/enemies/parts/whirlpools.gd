class_name Whirlpools
extends Feature
## Holes in the water that drag everything in. The anchor corks them, and the water has to go somewhere.

const REACH := 104.0
const MOUTH := 9.0
const GROW := 0.9  ## seconds of warning before one starts to pull


class Pool:
	var at: Vector2
	var left := 9.0
	var age := 0.0
	var corked := false
	var sprite: Sprite2D
	var hum := 0.0


var master: Boss
var pools: Array[Pool] = []


static func install(w: World, owner_boss: Boss) -> Whirlpools:
	var f := Whirlpools.new()
	f.world = w
	f.land = w.terrain
	f.master = owner_boss
	w.terrain.add_child(f)
	w.terrain.parts.append(f)
	return f


func open(at: Vector2, seconds: float) -> void:
	var p := Pool.new()
	p.at = at
	p.left = seconds + GROW
	p.sprite = Art.sprite("whirlpool", 5)
	p.sprite.position = at
	p.sprite.scale = Vector2.ZERO
	add_child(p.sprite)
	pools.append(p)
	world.fx.warn_circle(at, 26.0, GROW)
	world.fx.bubbles(at, 12)


func drain_away() -> void:
	for p in pools:
		p.left = minf(p.left, 0.4)


func open_count() -> int:
	return pools.filter(func(p: Pool) -> bool: return not p.corked).size()


func tick(dt: float) -> void:
	var iron := world.player.anchor
	for i in range(pools.size() - 1, -1, -1):
		var p := pools[i]
		p.left -= dt
		p.age += dt
		var size := clampf(p.age / GROW, 0.0, 1.0) * clampf(p.left / 0.4, 0.0, 1.0)
		p.sprite.scale = Vector2(size, size)
		p.sprite.frame = 4 if p.corked else int(p.age * 9.0) % 4
		if p.left <= 0.0:
			p.sprite.queue_free()
			pools.remove_at(i)
			continue
		if p.corked or p.age < GROW:
			continue
		p.hum -= dt
		if p.hum <= 0.0:
			p.hum = 1.6
			Sfx.play(&"whirlpool", 0.05, -5.0)
		if randf() < 0.5:
			var a := randf() * TAU
			world.fx.burst(p.at + Vector2.from_angle(a) * randf_range(40.0, REACH) * Vector2(1.0, 0.75), Art.FOAM, 1, 120.0,
				{dir = Vector2.from_angle(a + PI - 0.7), spread = 0.1, drag = 0.4, life = 0.5})
		if iron.state == Anchor.STUCK and iron.global_position.distance_to(p.at) < 17.0:
			_cork(p)
		elif world.player.state == Player.NORMAL and world.player.global_position.distance_to(p.at) < MOUTH:
			if world.player.take_hit(p.at, master.title):
				world.player.velocity = p.at.direction_to(world.room.rect.get_center() + Vector2(0, 40)) * 300.0
				p.left = minf(p.left, 0.4)


func _cork(p: Pool) -> void:
	p.corked = true
	p.left = 1.6
	Sfx.play(&"cork")
	world.shake(2.5)
	world.hitstop(0.05)
	world.charge(0.03)
	world.fx.ring(p.at, 34.0, Art.GOLD, 0.3, 3.0)
	world.fx.text(p.at + Vector2(0, -20), "Corked", Art.GOLD)
	if is_instance_valid(master) and master.dying < 0.0:
		world.later(0.45, _burst_back)


func _burst_back() -> void:
	if is_instance_valid(master) and master.dying < 0.0:
		master.call(&"spout")


## A pool swallows an anchor that flies over its middle.
func anchor_hit(anchor: Anchor, from: Vector2, to: Vector2) -> bool:
	if anchor.state != Anchor.FLYING:
		return false
	for p in pools:
		if not p.corked and p.age >= GROW and p.left > 0.4 and near_segment(p.at, from, to) < 10.0:
			anchor.pin(p.at)
			return true
	return false


func push_at(pos: Vector2, _afloat: bool) -> Vector2:
	var out := Vector2.ZERO
	for p in pools:
		var d := p.at.distance_to(pos)
		if p.corked or p.age < GROW or p.left < 0.4 or d > REACH or d < 1.0:
			continue
		var in_dir := pos.direction_to(p.at)
		out += (in_dir + in_dir.orthogonal() * 0.35) * lerpf(74.0, 14.0, d / REACH)
	return out.limit_length(84.0)


func crowded(pos: Vector2) -> bool:
	return pools.any(func(p: Pool) -> bool: return p.at.distance_to(pos) < 30.0)


func dangers() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for p in pools:
		if not p.corked:
			out.append(p.at)
	return out


## The open pool nearest to `from`, for the bot.
func nearest(from: Vector2) -> Vector2:
	var best := Vector2.INF
	for p in pools:
		if not p.corked and p.left > 0.7 and p.at.distance_to(from) < best.distance_to(from):
			best = p.at
	return best
