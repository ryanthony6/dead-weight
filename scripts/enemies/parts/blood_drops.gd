class_name BloodDrops
extends Feature
## What the Countess drinks when she is thirsty: drops of blood that rise at the edges of the room and
## float to her. The anchor bursts them, and so does a slam or a zip. They never harm the diver.

const COUNT := 4
const TELL := 0.9  ## seconds a drop swells before it sets off
const SIZE := 9.0
const LIFT := Vector2(0, -9)


class Bead:
	var at := Vector2.ZERO
	var tell := TELL
	var pace := 40.0


var master: Boss
var list: Array[Bead] = []
var broken := 0  ## of this round
var _age := 0.0
var _front := Node2D.new()


static func install(w: World, owner_boss: Boss) -> BloodDrops:
	var f := BloodDrops.new()
	f.world = w
	f.land = w.terrain
	f.master = owner_boss
	w.terrain.add_child(f)
	w.terrain.parts.append(f)
	f._front.material = Art.unlit()
	f._front.z_index = 1
	f._front.draw.connect(f._draw_front)
	w._actors.add_child(f._front)
	return f


## One in each quarter of the room. The last of them gets to her as `seconds` run out.
func pour(seconds: float) -> void:
	list.clear()
	broken = 0
	var half := world.room.rect.size / 2.0 - Vector2(30, 30)
	var turn := randf_range(-0.3, 0.3)
	for i in COUNT:
		var way := Vector2.from_angle(turn + (i + 0.5) * TAU / COUNT + randf_range(-0.2, 0.2))
		var d := Bead.new()
		d.at = world.room.rect.get_center() + (way * 1.35).clamp(-Vector2.ONE, Vector2.ONE) * half
		var off := d.at - world.player.global_position
		if off.length() < 60.0:
			d.at = world.player.global_position + (off.normalized() if off else way) * 60.0
		d.at = world.room.nearest_fit(d.at.clamp(world.room.rect.position + Vector2(14, 14), world.room.rect.end - Vector2(14, 14)), 8.0)
		d.pace = d.at.distance_to(master.global_position) / ((seconds - TELL) * (0.76 + 0.07 * i))
		list.append(d)
		world.fx.ring(d.at + LIFT, 26.0, Art.RED, 0.6, 3.0)
	Sfx.play(&"ink_spread", 0.0, -4.0, 1.3)


## What is still on its way falls to the floor.
func spill() -> void:
	for d in list:
		world.fx.burst(d.at + LIFT, Art.RED, 8, 60.0)
	list.clear()
	_front.queue_redraw()


func remove() -> void:
	spill()
	world.terrain.parts.erase(self)
	_front.queue_free()
	queue_free()


func tick(dt: float) -> void:
	_age += dt
	if list.is_empty():
		return
	var p := world.player
	for d: Bead in list.duplicate():
		if d not in list:  # the one before it ended the round
			break
		if p.state == Player.ZIP and d.at.distance_to(p.global_position) < SIZE + 9.0:
			_burst(d)
		elif d.tell > 0.0:
			d.tell -= dt
		else:
			d.at = d.at.move_toward(master.global_position, d.pace * dt)
			if d.at.distance_to(master.global_position) < 6.0:
				list.erase(d)
				master.call(&"sip", d.at + LIFT)
	_front.queue_redraw()


## Never changes the anchor's flight.
func anchor_hit(anchor: Anchor, from: Vector2, to: Vector2) -> bool:
	for d: Bead in list.duplicate():
		if d in list and Feature.near_segment(d.at, from, to) < SIZE + anchor.size():
			_burst(d)
	return false


func slam_at(pos: Vector2, r: float) -> void:
	for d: Bead in list.duplicate():
		if d in list and d.at.distance_to(pos) < r + SIZE:
			_burst(d)


func _burst(d: Bead) -> void:
	list.erase(d)
	broken += 1
	Sfx.play(&"ward_pop", 0.08, 0.0, 0.8)
	world.fx.burst(d.at + LIFT, Art.RED, 16, 140.0, {size = 3.0})
	world.fx.ring(d.at + LIFT, 18.0, Art.CORAL, 0.25)
	if broken == COUNT:
		master.call(&"choke")
	else:
		world.fx.text(d.at + Vector2(0, -24), "%d of %d" % [broken, COUNT], Art.CREAM)


func _draw_front() -> void:
	var hers := master.global_position + Vector2(0, -20)
	for i in list.size():
		var d := list[i]
		var grown := 1.0 - maxf(d.tell, 0.0) / TELL
		var beat := 0.5 + 0.5 * sin(_age * 8.0 + i * 1.7)
		var at := d.at + LIFT * grown + Vector2(0, 2.0 * sin(_age * 3.0 + i))
		_front.draw_set_transform(d.at, 0.0, Vector2(1.0, 0.45))
		_front.draw_circle(Vector2.ZERO, 5.0 + 7.0 * (1.0 - grown), Color(Art.RED, 0.45))
		_front.draw_set_transform(Vector2.ZERO)
		if d.tell <= 0.0:  # a thread to her, so it is plain where they are going
			_front.draw_dashed_line(at, hers, Color(Art.RED, 0.35), 1.0, 5.0)
		_front.draw_texture_rect(Art.tex("glow"), Rect2(at - Vector2(20, 20), Vector2(40, 40)), false, Color(Art.RED, 0.5 + 0.3 * beat))
		var r := (4.5 + beat) * grown + 1.0
		for ring: Array in [[r + 1.5, Art.CREAM], [r, Art.RED]]:
			_front.draw_circle(at, ring[0], ring[1])
			_front.draw_colored_polygon(PackedVector2Array([at + Vector2(-ring[0] * 0.8, -ring[0] * 0.5), at + Vector2(0, -ring[0] * 2.1), at + Vector2(ring[0] * 0.8, -ring[0] * 0.5)]), ring[1])
		_front.draw_circle(at + Vector2(-1.5, -1.0), 1.3, Art.CORAL)
