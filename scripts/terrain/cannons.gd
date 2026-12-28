extends Feature
## Ship's guns in the side walls. The anchor sets them off; the ball goes through everyone in its line.

const DAMAGE := 40.0
const RELOAD := 6.0
const BALL_SPEED := 620.0


class Gun:
	var cell: Vector2i
	var dir: float  ## 1 fires right, -1 left
	var wait := 0.0
	var sprite: Sprite2D
	var ball := Vector2.INF  ## in flight when finite
	var hit := {}


var guns: Array[Gun] = []
var _age := 0.0


func setup(cells: Array[Vector2i]) -> void:
	if cells.is_empty():
		cells = _find_lines()
	for c in cells:
		var g := Gun.new()
		g.cell = c
		g.dir = 1.0 if c.x < world.room.size.x / 2.0 else -1.0
		var at := world.room.centre(c) + Vector2(1.0 * g.dir, 5)
		g.sprite = stand("cannon", 3, at, Vector2(0, -8))
		g.sprite.flip_h = g.dir < 0.0
		block(c, Vector2(16, 12))
		guns.append(g)


## The side-wall rows with the longest clear shot, spread out and on alternating sides.
func _find_lines() -> Array[Vector2i]:
	var room := world.room
	var options := []
	for y in range(5, room.size.y - 4):
		for side in 2:
			var c := Vector2i(1 if side == 0 else room.size.x - 2, y)
			var n := 0
			while n < room.size.x and room.value(c + Vector2i(n if side == 0 else -n, 0)) in [0, Room.PIT]:
				n += 1
			if n >= 12 and room.value(c + Vector2i.UP) == 0 and room.value(c + Vector2i.DOWN) == 0:
				options.append([n + randf() * 8.0, c])
	options.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var out: Array[Vector2i] = []
	for o: Array in options:
		var c: Vector2i = o[1]
		if out.size() < 3 and out.all(func(q: Vector2i) -> bool: return absi(q.y - c.y) >= 3):
			out.append(c)
	return out


func tick(dt: float) -> void:
	_age += dt
	for g in guns:
		if g.ball.is_finite():
			_fly(g, dt)
		if g.wait > 0.0:
			g.wait -= dt
			g.sprite.frame = 1 if g.wait > RELOAD - 0.12 else 2
			g.sprite.position.x = move_toward(g.sprite.position.x, world.room.centre(g.cell).x + g.dir, dt * 12.0)
			if g.wait <= 0.0:
				g.sprite.frame = 0
				Sfx.play(&"cannon_ready", 0.05, -6.0)
				world.fx.ring(_muzzle(g), 9.0, Art.GOLD, 0.3)
	queue_redraw()


func _muzzle(g: Gun) -> Vector2:
	return world.room.centre(g.cell) + Vector2(14.0 * g.dir, -2.0)


func _fire(g: Gun) -> void:
	g.wait = RELOAD
	g.hit.clear()
	g.ball = _muzzle(g)
	g.sprite.frame = 1
	g.sprite.position.x -= 4.0 * g.dir
	Sfx.play(&"cannon")
	world.shake(3.2)
	world.hitstop(0.04)
	world.charge(0.02)
	var out := Vector2(g.dir, 0)
	world.fx.disc(_muzzle(g), 16.0, Art.GOLD, 0.12)
	world.fx.burst(_muzzle(g), Art.ORANGE, 14, 210.0, {dir = out, spread = 1.0, size = 3.0})
	world.fx.burst(_muzzle(g), Art.SILVER, 12, 90.0, {dir = out, spread = 1.6, life = 0.8, size = 3.0})


func _fly(g: Gun, dt: float) -> void:
	var from := g.ball
	g.ball.x += g.dir * BALL_SPEED * dt
	world.fx.burst(from, Color(Art.SILVER, 0.7), 1, 16.0, {life = 0.5, size = 3.0})
	world.smash_props(g.ball, 8.0)
	for e in world.touching(from, g.ball, 9.0):
		if not g.hit.has(e):
			g.hit[e] = true
			e.hurt(Hit.new(&"blast", DAMAGE * land.power(), Vector2(g.dir, 0), 300.0, from))
			world.hitstop(0.03)
	world.bullets.cut(from, g.ball, 9.0)
	if world.room.wall_at(g.ball + Vector2(g.dir * 5.0, 0)):
		Sfx.play(&"smack", 0.05, 0.0, 0.8)
		world.shake(2.0)
		world.fx.burst(g.ball, Art.CREAM, 14, 150.0, {dir = Vector2(-g.dir, 0), spread = 2.4})
		g.ball = Vector2.INF


func anchor_hit(_anchor: Anchor, from: Vector2, to: Vector2) -> bool:
	for g in guns:
		if g.wait <= 0.0 and near_segment(world.room.centre(g.cell), from, to) < 14.0:
			_fire(g)
			break
	return false


func slam_at(pos: Vector2, radius: float) -> void:
	for g in guns:
		if g.wait <= 0.0 and world.room.centre(g.cell).distance_to(pos) < radius + 9.0:
			_fire(g)


func crowded(pos: Vector2) -> bool:
	return guns.any(func(g: Gun) -> bool: return world.room.centre(g.cell).distance_to(pos) < 24.0)


func targets() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for g in guns:
		if g.wait <= 0.0:
			out.append(world.room.centre(g.cell))
	return out


func _draw() -> void:
	var t := Art.tex("cannonball")
	for g in guns:
		if g.ball.is_finite():
			draw_texture(t, (g.ball - Vector2(5, 7)).round())
		elif g.wait <= 0.0:  # a loaded gun shows its line, faintly
			var from := _muzzle(g)
			var k := fmod(_age * 0.6 + g.cell.y * 0.17, 1.0)
			for i in 4:
				var x := from.x + g.dir * (8.0 + (float(i) + k) * 11.0)
				draw_rect(Rect2(Vector2(x, from.y + 6.0).round(), Vector2(4, 1)), Color(Art.GOLD, 0.5 * (1.0 - (float(i) + k) / 4.0)))
