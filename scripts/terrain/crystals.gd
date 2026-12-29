extends Feature
## Dead crystals in a dark room. Hit one and it burns for a while; lurkers in the light are helpless.

const LIT := 8.0
const REACH := 104.0


class Shard:
	var pos: Vector2
	var left := 0.0
	var sprite: Sprite2D
	var light: PointLight2D
	var glow: Sprite2D
	var caught := {}


var shards: Array[Shard] = []
var _age := 0.0


func setup(cells: Array[Vector2i]) -> void:
	if cells.is_empty():
		cells = land.open_spots(3 if Game.run.kind() == &"boss" else 5, 95.0, true)
	for c in cells:
		var s := Shard.new()
		s.pos = world.room.centre(c)
		s.sprite = stand("crystal", 2, s.pos + Vector2(0, 6), Vector2(0, -11))
		s.light = world._add_light(s.sprite, Color("9df0dc"), 0.0, 0.95)
		s.light.position.y = -8
		s.light.enabled = false
		s.glow = Sprite2D.new()
		s.glow.texture = Art.tex("glow")
		s.glow.material = Art.unlit(true)
		s.glow.position = Vector2(0, -10)
		s.glow.modulate = Color(Art.FOAM, 0.12)
		s.sprite.add_child(s.glow)
		block(c, Vector2(12, 10))
		shards.append(s)


func tick(dt: float) -> void:
	_age += dt
	for s in shards:
		# even a dead one glimmers, so it can be found
		s.glow.modulate.a = 0.1 + 0.05 * sin(_age * 2.0 + s.pos.x)
		if s.left <= 0.0:
			continue
		s.left -= dt
		var k := minf(1.0, s.left / 1.2) * minf(1.0, (LIT - s.left) * 6.0)
		if s.left < 1.2 and int(s.left * 12.0) % 3 == 0:
			k *= 0.5
		s.light.energy = 0.72 * k
		s.glow.modulate.a = 0.55 * k
		if randf() < dt * 5.0:
			world.fx.burst(s.pos + Vector2(randf_range(-6, 6), -8), Art.MINT, 1, 20.0, {rise = 30.0, life = 0.8})
		_dazzle(s)
		if s.left <= 0.0:
			s.sprite.frame = 0
			s.sprite.material = null
			s.light.enabled = false


func _dazzle(s: Shard) -> void:
	for e in world.enemies_near(s.pos, REACH * 0.86):
		if e.kind != &"lurker" or e.boss:
			continue
		e.set(&"shown", 0.5)
		if not s.caught.has(e):
			s.caught[e] = true
			e.stun = maxf(e.stun, 1.3)
			e.attacking = false
			world.fx.text(e.global_position + Vector2(0, -20), "Dazzled", Art.MINT)


func _light(s: Shard) -> void:
	if s.left > LIT - 0.6:
		return
	if s.left <= 0.0:
		Sfx.play(&"crystal", 0.08)
		world.fx.ring(s.pos, REACH, Color(Art.MINT, 0.8), 0.45, 2.0)
		world.fx.burst(s.pos + Vector2(0, -8), Art.MINT, 16, 120.0)
		world.shake(1.0)
		world.charge(0.01)
	s.left = LIT
	s.caught.clear()
	s.sprite.frame = 1
	s.sprite.material = Art.unlit()
	s.light.enabled = true


func anchor_hit(anchor: Anchor, from: Vector2, to: Vector2) -> bool:
	for s in shards:
		if near_segment(s.pos, from, to) < anchor.size() + 7.0:
			_light(s)
	return false


func slam_at(pos: Vector2, radius: float) -> void:
	for s in shards:
		if s.pos.distance_to(pos) < radius + 10.0:
			_light(s)


func crowded(pos: Vector2) -> bool:
	return shards.any(func(s: Shard) -> bool: return s.pos.distance_to(pos) < 20.0)


func targets() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for s in shards:
		if s.left <= 0.0:
			out.append(s.pos)
	return out
