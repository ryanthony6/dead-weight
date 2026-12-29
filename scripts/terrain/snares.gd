extends Feature
## Mouths buried in the silt, each with a little light over it. Step close and it shuts; so does whatever
## else steps close, and the anchor can set one off from a distance.

const REACH := 15.0  ## stepping this close wakes it
const JAWS := 21.0
const TELL := 0.55
const DAMAGE := 26.0
const SHUT := 3.6  ## seconds until its light is up again


class Snare:
	var pos: Vector2
	var phase := 0  ## 0 waiting, 1 opening, 2 shut
	var left := 0.0
	var sprite: Sprite2D
	var light: PointLight2D
	var beat := 0.0


var snares: Array[Snare] = []
var _age := 0.0


func setup(cells: Array[Vector2i]) -> void:
	if cells.is_empty():
		cells = land.open_spots(5, 80.0)
	for c in cells:
		var s := Snare.new()
		s.pos = world.room.centre(c)
		s.beat = randf() * TAU
		s.sprite = Art.sprite("snare", 6, false, false)
		s.sprite.position = s.pos
		add_child(s.sprite)
		s.light = world._add_light(s.sprite, Color("f8c450"), 0.55, 0.4)
		snares.append(s)


func tick(dt: float) -> void:
	_age += dt
	for s in snares:
		s.left -= dt
		match s.phase:
			0:
				var up := sin(_age * 2.4 + s.beat)
				s.sprite.frame = int(up > 0.0)
				s.light.energy = 0.5 + 0.12 * up
				if _someone(s):
					_open(s, TELL)
			1:
				s.sprite.frame = 2 if s.left > 0.22 else 3
				if s.left <= 0.0:
					_snap(s)
			2:
				s.sprite.frame = 4 if s.left > SHUT - 0.5 else 5
				if s.left <= 0.0:
					s.phase = 0
					s.light.enabled = true


func _someone(s: Snare) -> bool:
	var p := world.player
	if p.state in [Player.NORMAL, Player.ROLL] and p.global_position.distance_to(s.pos) < REACH:
		return true
	return world.enemies_near(s.pos, REACH - 6.0).any(func(e: Enemy) -> bool: return not e.flying and not e.gone)


func _open(s: Snare, seconds: float) -> void:
	s.phase = 1
	s.left = seconds
	world.fx.warn_circle(s.pos, JAWS, seconds)
	Sfx.play(&"clam_open", 0.08, -8.0, 1.5)


func _snap(s: Snare) -> void:
	s.phase = 2
	s.left = SHUT
	s.light.enabled = false
	Sfx.play(&"jaws", 0.08, -4.0, 1.4)
	world.shake(1.8 if s.pos.distance_to(world.player.global_position) < 170.0 else 0.5)
	world.fx.ring(s.pos, JAWS + 4.0, Art.CREAM, 0.2, 3.0)
	world.fx.burst(s.pos, Color("8fa3b0"), 12, 110.0)
	for e in world.enemies_near(s.pos, JAWS - 3.0):
		if e.hurt(Hit.new(&"blast", DAMAGE * land.power(), Vector2.ZERO, 0.0, s.pos)) and not e.dead:
			e.stun = maxf(e.stun, 1.2)
			world.charge(0.01)
	world.hurt_player_circle(s.pos, JAWS - 4.0, "a snare")


func _poke(s: Snare) -> void:
	if s.phase == 0:
		_open(s, 0.32)


func anchor_hit(anchor: Anchor, from: Vector2, to: Vector2) -> bool:
	for s in snares:
		if near_segment(s.pos, from, to) < anchor.size() + 4.0:
			_poke(s)
	return false


func slam_at(pos: Vector2, radius: float) -> void:
	for s in snares:
		if s.pos.distance_to(pos) < radius + 4.0:
			_poke(s)


func crowded(pos: Vector2) -> bool:
	return snares.any(func(s: Snare) -> bool: return s.pos.distance_to(pos) < 28.0)


func targets() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for s in snares:
		if s.phase == 0:
			out.append(s.pos)
	return out


func dangers() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for s in snares:
		if s.phase < 2:
			out.append(s.pos)
	return out
