extends Feature
## Bounce coral. The anchor springs off it, faster and harder each time, and leans toward an enemy.

const MOST := 4
const GAIN := 0.25


class Bud:
	var cell: Vector2i
	var pos: Vector2
	var sprite: Sprite2D
	var wobble := 0.0


var buds: Array[Bud] = []
var _bounces := 0
var _last: Bud


func setup(cells: Array[Vector2i]) -> void:
	if cells.is_empty():
		cells = land.open_spots(7, 70.0, true)
	for c in cells:
		var b := Bud.new()
		b.cell = c
		b.pos = world.room.centre(c)
		b.sprite = stand("bounce_coral", 3, b.pos + Vector2(0, 6), Vector2(0, -8))
		block(c, Vector2(13, 11))
		buds.append(b)


func tick(dt: float) -> void:
	if world.player.anchor.state != Anchor.FLYING:
		_bounces = 0
		_last = null
	for b in buds:
		b.wobble = maxf(0.0, b.wobble - dt * 2.6)
		b.sprite.frame = 0 if b.wobble <= 0.0 else (1 if sin(b.wobble * 22.0) > 0.0 else 2)


func anchor_hit(anchor: Anchor, from: Vector2, to: Vector2) -> bool:
	if anchor.state != Anchor.FLYING or _bounces >= MOST:
		return false
	for b in buds:
		if b != _last and near_segment(b.pos, from, to) < anchor.size() + 6.0:
			_spring(b, anchor, from)
			return true
	return false


func _spring(b: Bud, anchor: Anchor, from: Vector2) -> void:
	_last = b
	_bounces += 1
	b.wobble = 1.0
	var out := b.pos.direction_to(from)
	var turned := anchor.dir.bounce(out) if anchor.dir.dot(out) < 0.0 else anchor.dir
	anchor.launch(_aim(from, turned), GAIN)
	Sfx.play(&"boing", 0.0, 0.0, 0.9 + 0.16 * _bounces)
	world.shake(0.8 + 0.4 * _bounces)
	world.fx.ring(b.pos, 14.0 + 5.0 * _bounces, Art.CORAL, 0.25)
	world.fx.burst(b.pos, Color("f9aaa2"), 5 + 2 * _bounces, 110.0, {dir = out, spread = 1.8})
	if _bounces > 1:
		world.fx.text(b.pos + Vector2(0, -14), "x%d" % _bounces, Color("f9aaa2"))


## A bounce that nearly points at someone gets the benefit of the doubt. Failing that, the next coral.
func _aim(from: Vector2, dir: Vector2) -> Vector2:
	var best := dir
	var score := INF
	for e in world.enemies:
		var d := e.global_position - from
		var off := absf(dir.angle_to(d))
		if not e.gone and off < 0.75 and d.length() < 170.0 and off * 70.0 + d.length() < score:
			score = off * 70.0 + d.length()
			best = d.normalized()
	if score < INF:
		return best
	for b in buds:
		var d := b.pos - from
		var off := absf(dir.angle_to(d))
		if b != _last and off < 0.45 and d.length() < 130.0 and off * 90.0 + d.length() < score:
			score = off * 90.0 + d.length()
			best = d.normalized()
	return best


func crowded(pos: Vector2) -> bool:
	return buds.any(func(b: Bud) -> bool: return b.pos.distance_to(pos) < 20.0)


func targets() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for b in buds:
		out.append(b.pos)
	return out
