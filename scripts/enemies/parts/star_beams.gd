class_name StarBeams
extends Feature
## The Morning Star's light. A beam shows as a thin line first, then burns along exactly that line until
## something solid. An anchor resting in the floor stops it, and turns it back if it was meant for the
## diver standing behind.

const HOT := 4.0  ## half the width that burns
const CATCH := 11.0  ## how close to the anchor a beam has to pass to be caught
const GUIDE := Color("ff6f5c")
const HALO := Color("ea7f38")


class Beam:
	var from := Vector2.ZERO
	var dir := Vector2.RIGHT
	var guide := 0.6  ## seconds left as a thin line
	var burn := 0.3  ## then seconds left as light
	var far := 900.0
	var turn := 0.0  ## which way it is about to swing, or swinging
	var reach := 0.0
	var who: Enemy  ## told when its own light comes back at it
	var arm := -1
	var held := false  ## the anchor is in its way
	var lit := false
	var sparked := false


var master: Boss
var list: Array[Beam] = []
var _light := Node2D.new()


static func install(w: World, owner_boss: Boss) -> StarBeams:
	var s := StarBeams.new()
	s.world = w
	s.land = w.terrain
	s.master = owner_boss
	w.terrain.add_child(s)
	w.terrain.parts.append(s)
	s._light.material = Art.unlit(true)
	s._light.z_index = 1
	s._light.draw.connect(s._draw_light)
	w._actors.add_child(s._light)
	return s


func fire(who: Enemy, from: Vector2, dir: Vector2, guide: float, burn: float, far := 900.0) -> Beam:
	var b := Beam.new()
	b.who = who
	b.from = from
	b.dir = dir
	b.guide = guide
	b.burn = burn
	b.far = far
	_measure(b)
	list.append(b)
	Sfx.play(&"laser_charge", 0.06, -5.0)
	return b


## Puts out every beam `who` has. Without one, all of them.
func douse(who: Enemy = null) -> void:
	list = list.filter(func(b: Beam) -> bool: return who != null and b.who != who)
	_light.queue_redraw()


## Back to a thin line, to start again after a pause.
func dim(b: Beam, guide: float, turn: float) -> void:
	b.guide = guide
	b.turn = turn
	b.lit = false
	Sfx.play(&"laser_charge", 0.0, -3.0)


func tick(dt: float) -> void:
	for b: Beam in list.duplicate():
		if b not in list:  # put out by the one before it
			continue
		_measure(b)
		if b.guide > 0.0:
			b.guide -= dt
			continue
		if not b.lit:
			b.lit = true
			Sfx.play(&"laser", 0.08, -4.0)
			world.shake(1.2)
		b.burn -= dt
		if b.burn <= 0.0:
			list.erase(b)
			continue
		var end := b.from + b.dir * b.reach
		if randf() < dt * 40.0:
			world.fx.burst(end, Art.GOLD, 1, 110.0, {dir = -b.dir, spread = 2.4, life = 0.25})
		if b.held:
			_caught(b, end)
		if b in list:
			world.hurt_player_segment(b.from, end, HOT, b.who.title)
	_light.queue_redraw()


func _measure(b: Beam) -> void:
	b.reach = 0.0
	while b.reach < b.far and not world.room.wall_at(b.from + b.dir * b.reach):
		b.reach += 4.0
	var iron := world.player.anchor
	b.held = false
	if iron.state == Anchor.STUCK:
		var way := iron.global_position - b.from
		var along := way.dot(b.dir)
		if along > 0.0 and along < b.reach and absf(way.cross(b.dir)) < CATCH:
			b.reach = along
			b.held = true


## The anchor has it. If the diver stands behind, it goes back where it came from.
func _caught(b: Beam, at: Vector2) -> void:
	if not b.sparked:
		b.sparked = true
		Sfx.play(&"block", 0.08, 0.0, 1.3)
		world.fx.burst(at, Art.CREAM, 10, 150.0, {dir = -b.dir, spread = 2.0})
	var here := world.player.global_position
	var iron := world.player.anchor.global_position
	var between := Feature.near_segment(iron, b.from, here) < CATCH + 3.0 and b.from.distance_to(iron) < b.from.distance_to(here)
	if between and world.player.state != Player.DEAD:
		world.fx.streak(at, b.who.global_position, Art.CREAM, 0.3, 9.0)
		world.fx.streak(at, b.who.global_position, Art.GOLD, 0.45, 5.0)
		b.who.call(&"struck_back", at)
		list.erase(b)


# --------------------------------------------------------------------- drawing
func _draw_light() -> void:
	var t := master.age if is_instance_valid(master) else 0.0
	for b in list:
		var end := b.from + b.dir * b.reach
		if b.guide > 0.0:
			var near := clampf(1.0 - b.guide / 0.6, 0.0, 1.0)
			_light.draw_line(b.from, end, Color(GUIDE, 0.22 + 0.14 * near), HOT * 2.0)
			_light.draw_line(b.from, end, Color(GUIDE, 1.0 if int(t * 26.0) % 3 else 0.5), 2.0)
			for i in 3 if b.turn != 0.0 else 0:  # faint lines on the side it will swing to
				var ahead := b.dir.rotated(b.turn * 0.1 * (i + 1 + fmod(t * 3.0, 1.0)))
				_light.draw_line(b.from + ahead * 26.0, b.from + ahead * minf(b.reach, 150.0), Color(GUIDE, 0.5 - 0.13 * i), 1.0)
			_light.draw_circle(b.from, 3.0 + 4.0 * near, Color(HALO, 0.5))
			continue
		var wide := minf(1.0, b.burn * 9.0) * (1.0 + 0.18 * sin(t * 70.0))
		_light.draw_line(b.from, end, Color(HALO, 0.35), 16.0 * wide)
		_light.draw_line(b.from, end, Color(Art.GOLD, 0.8), 9.0 * wide)
		_light.draw_line(b.from, end, Color.WHITE, 4.5 * wide)
		for at: Vector2 in [b.from, end]:
			_light.draw_circle(at, 9.0 * wide, Color(HALO, 0.5))
			_light.draw_circle(at, 5.0 * wide, Color(1, 1, 1, 0.9))


# ------------------------------------------------------------------- for the bot
func peril(at: Vector2) -> float:
	var worst := 0.0
	for b in list:
		if Feature.near_segment(at, b.from, b.from + b.dir * b.reach) < HOT + 11.0:
			worst = maxf(worst, 1.8)
		elif b.turn != 0.0:
			var ahead := b.dir.rotated(b.turn * 0.22)
			if Feature.near_segment(at, b.from, b.from + ahead * b.reach) < HOT + 16.0:
				worst = maxf(worst, 1.3)
	return worst
