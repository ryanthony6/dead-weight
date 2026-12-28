extends Feature
## Vents that bubble, then blow. A hit from the anchor or a slam sets one off early.

const RADIUS := 19.0
const BUBBLE := 1.25
const BLOW := 0.7
const STING := 0.3  ## only the first burst costs air
const DAMAGE := 16.0


class Vent:
	var pos: Vector2
	var phase := 0  ## 0 calm, 1 bubbling, 2 blowing
	var left: float
	var sprite: Sprite2D
	var hit := {}


var vents: Array[Vent] = []
var _age := 0.0


func setup(cells: Array[Vector2i]) -> void:
	if cells.is_empty():
		cells = land.open_spots(5, 85.0)
	for i in cells.size():
		var v := Vent.new()
		v.pos = world.room.centre(cells[i])
		v.left = 1.8 + fmod(i * 1.37, 4.0)
		# the vent sits at y 34 of a 40 px frame
		v.sprite = Art.sprite("geyser", 6)
		v.sprite.position = v.pos
		v.sprite.offset = Vector2(0, -14)
		add_child(v.sprite)
		vents.append(v)


func tick(dt: float) -> void:
	_age += dt
	for v in vents:
		v.left -= dt
		match v.phase:
			0:
				v.sprite.frame = int(_age * 2.0 + v.pos.x) % 2
				if v.left <= 0.0:
					_bubble(v, BUBBLE)
			1:
				v.sprite.frame = 2 + int(_age * 10.0) % 2
				if randf() < dt * 16.0:
					world.fx.bubbles(v.pos + Vector2(0, -4), 1)
				if v.left <= 0.0:
					_blow(v)
			2:
				v.sprite.frame = 4 + int(_age * 14.0) % 2
				_toss(v)
				if v.left <= 0.0:
					v.phase = 0
					v.left = randf_range(3.4, 5.2)
					v.sprite.reparent(self)


func _bubble(v: Vent, seconds: float) -> void:
	v.phase = 1
	v.left = seconds
	world.fx.warn_circle(v.pos, RADIUS, seconds)


func _blow(v: Vent) -> void:
	v.phase = 2
	v.left = BLOW
	v.hit.clear()
	v.sprite.reparent(world._actors)  # the column stands among the actors
	Sfx.play(&"geyser", 0.08, -3.0)
	var near := v.pos.distance_to(world.player.global_position) < 170.0
	world.shake(1.6 if near else 0.5)
	world.fx.ring(v.pos, RADIUS * 1.4, Art.MINT, 0.3)
	world.fx.burst(v.pos, Art.MINT, 16, 130.0, {rise = 120.0, life = 0.7, size = 3.0})


func _toss(v: Vent) -> void:
	for e in world.enemies_near(v.pos, RADIUS - 4.0):
		if not v.hit.has(e):
			v.hit[e] = true
			var away := v.pos.direction_to(e.global_position)
			if away == Vector2.ZERO:
				away = Vector2.from_angle(randf() * TAU)
			if e.hurt(Hit.new(&"blast", DAMAGE * land.power(), away, 260.0, v.pos)) and not e.dead:
				e.squash(-0.5)
				e.stun = maxf(e.stun, 0.6)
	if v.left > BLOW - STING:
		world.hurt_player_circle(v.pos, RADIUS - 8.0, "a geyser")


func _set_off(v: Vent) -> void:
	if v.phase == 0 or (v.phase == 1 and v.left > 0.5):
		_bubble(v, 0.45)
		world.charge(0.01)


func anchor_hit(anchor: Anchor, from: Vector2, to: Vector2) -> bool:
	if anchor.state == Anchor.FLYING or anchor.state == Anchor.RETURNING:
		for v in vents:
			if near_segment(v.pos, from, to) < anchor.size() + 4.0:
				_set_off(v)
	return false


func slam_at(pos: Vector2, radius: float) -> void:
	for v in vents:
		if v.pos.distance_to(pos) < radius + 4.0 and v.pos.distance_to(pos) > 1.0:
			_set_off(v)


func crowded(pos: Vector2) -> bool:
	return vents.any(func(v: Vent) -> bool: return v.pos.distance_to(pos) < 30.0)


func targets() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for v in vents:
		if v.phase == 0:
			out.append(v.pos)
	return out


func dangers() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for v in vents:
		if v.phase == 2:
			out.append(v.pos)
	return out
