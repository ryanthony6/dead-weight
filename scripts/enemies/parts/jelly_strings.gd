class_name JellyStrings
extends Feature
## Strings of stinging jelly that drift across the room like curtains. Each has a gap to walk through, and
## the anchor cuts another wherever it passes.

const STEP := 8.0  ## between two bells
const GAP := 34.0  ## half the height of the gap
const CUT := 36.0  ## half of what one pass of the anchor takes out
const FADE := 1.3  ## seconds until a new one stings
const TONES: Array[Color] = [Color("79d3b2"), Color("5b93c4"), Color("bd86d6")]


class Strand:
	var x := 0.0
	var way := 1.0
	var pace := 40.0
	var age := 0.0
	var bells: Array[bool] = []  ## whole or gone, from the top down


var source := ""
var list: Array[Strand] = []
var _light := Node2D.new()


static func install(w: World, title: String) -> JellyStrings:
	var s := JellyStrings.new()
	s.world = w
	s.land = w.terrain
	s.source = title
	w.terrain.add_child(s)
	w.terrain.parts.append(s)
	s._light.material = Art.unlit()
	s._light.z_index = 1
	s._light.draw.connect(s._draw_light)
	w._actors.add_child(s._light)
	return s


## A new one from the wall farther from the diver.
func drift(pace: float) -> void:
	var r := world.room.rect
	var p := world.player.global_position
	var s := Strand.new()
	s.way = 1.0 if p.x > r.get_center().x else -1.0
	s.x = r.position.x + 6.0 if s.way > 0.0 else r.end.x - 6.0
	s.pace = pace
	var middle := clampf(p.y + randf_range(-70.0, 70.0), r.position.y + GAP + 8.0, r.end.y - GAP - 8.0)
	for i in int(r.size.y / STEP):
		s.bells.append(absf(r.position.y + (i + 0.5) * STEP - middle) > GAP)
	list.append(s)


func bell(s: Strand, i: int) -> Vector2:
	var y := world.room.rect.position.y + (i + 0.5) * STEP
	return Vector2(s.x + 7.0 * sin(y * 0.035 + s.age * 1.7), y)


func clear() -> void:
	for s in list:
		for i in s.bells.size():
			if s.bells[i] and i % 2:
				world.fx.burst(bell(s, i), TONES[i / 2 % 3], 2, 50.0)
	list.clear()
	_light.queue_redraw()


func remove() -> void:
	clear()
	world.terrain.parts.erase(self)
	_light.queue_free()
	queue_free()


func tick(dt: float) -> void:
	var r := world.room.rect
	for s: Strand in list.duplicate():
		s.age += dt
		s.x += s.way * s.pace * minf(1.0, s.age / FADE) * dt
		if s.x < r.position.x or s.x > r.end.x:
			list.erase(s)
			continue
		if s.age < FADE:
			continue
		for i in s.bells.size():
			if s.bells[i] and not world.room.wall_at(bell(s, i)) and world.hurt_player_circle(bell(s, i), 3.0, source):
				break
	_light.queue_redraw()


## Never changes the anchor's flight.
func anchor_hit(_anchor: Anchor, from: Vector2, to: Vector2) -> bool:
	for s in list:
		var touched := Vector2.INF
		for i in s.bells.size():
			if s.bells[i] and Feature.near_segment(bell(s, i), from, to) < 9.0:
				touched = bell(s, i)
				break
		if touched == Vector2.INF:
			continue
		Sfx.play(&"string_cut", 0.08)
		for i in s.bells.size():
			var at := bell(s, i)
			if s.bells[i] and absf(at.y - touched.y) < CUT:
				s.bells[i] = false
				world.fx.burst(at, TONES[i / 2 % 3], 4, 90.0)
	return false


## How close `at` is to a sting, for the bot.
func gap_to(at: Vector2) -> float:
	var least := INF
	for s in list:
		for i in s.bells.size():
			if s.bells[i]:
				least = minf(least, bell(s, i).distance_to(at))
	return least


func _draw_light() -> void:
	for s in list:
		var show := clampf(s.age / FADE, 0.0, 1.0)
		var last := Vector2.INF
		for i in s.bells.size():
			var at := bell(s, i)
			if not s.bells[i] or world.room.wall_at(at):
				last = Vector2.INF
				continue
			var tone := TONES[i / 2 % 3]
			if last != Vector2.INF:
				_light.draw_line(last, at, Color(tone, 0.6 * show), 1.0)
			last = at
			var beat := 0.5 + 0.5 * sin(s.age * 5.0 - i * 0.6)
			if i % 2:
				_light.draw_circle(at, 6.0, Color(tone, 0.16 * show))
				_light.draw_circle(at, 3.0, Color(tone, (0.7 + 0.3 * beat) * show))
				_light.draw_circle(at, 1.0, Color(1, 1, 1, show))
			else:  # threads hanging off to the side
				_light.draw_line(at, at + Vector2(-s.way * (5.0 + 3.0 * beat), 3.0), Color(tone, 0.5 * show), 1.0)
