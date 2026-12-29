class_name FlungPlates
extends Feature
## Plates the Undertaker sheds: they spin out along marked lines, hang a moment and come back to him.
## The anchor smashes them out of the way.

const WAIT := 0.8
const OUT := 0.75
const HOME := 250.0  ## speed on the way back
const SIZE := 8.0


class Plate:
	var from: Vector2
	var to: Vector2
	var at: Vector2
	var age := 0.0
	var pace := 60.0
	var sprite: Sprite2D


var master: Boss
var list: Array[Plate] = []


static func install(w: World, owner_boss: Boss) -> FlungPlates:
	var f := FlungPlates.new()
	f.world = w
	f.land = w.terrain
	f.master = owner_boss
	w.terrain.add_child(f)
	w.terrain.parts.append(f)
	return f


func fling(angle: float, reach: float) -> void:
	var p := Plate.new()
	p.from = master.global_position
	var way := Vector2.from_angle(angle)
	p.to = p.from + way * master.run_length(p.from, way, reach, SIZE)
	p.at = p.from
	p.sprite = Art.sprite("isopod_plate", 4, false, false)
	p.sprite.visible = false
	world._actors.add_child(p.sprite)
	list.append(p)


func clear() -> void:
	for p: Plate in list.duplicate():
		_smash(p)


func remove() -> void:
	clear()
	world.terrain.parts.erase(self)
	queue_free()


func _smash(p: Plate) -> void:
	if p.age > WAIT:
		world.fx.burst(p.at, Art.CREAM, 8, 120.0, {size = 3.0})
	p.sprite.queue_free()
	list.erase(p)


func tick(dt: float) -> void:
	for p: Plate in list.duplicate():
		var before := p.at
		p.age += dt
		if p.age < WAIT:
			continue
		p.sprite.visible = true
		var k := (p.age - WAIT) / OUT
		if k < 1.0:
			p.at = p.from.lerp(p.to, 1.0 - (1.0 - k) * (1.0 - k))
		else:
			p.pace = move_toward(p.pace, HOME, dt * 420.0)
			p.at = p.at.move_toward(master.global_position, p.pace * dt)
			if p.at.distance_to(master.global_position) < 12.0:
				Sfx.play(&"clank", 0.1, -8.0, 1.4)
				p.sprite.queue_free()
				list.erase(p)
				continue
		p.sprite.position = p.at + Vector2(0, 2)
		p.sprite.offset.y = -8.0
		p.sprite.frame = int(p.age * 16.0) % 4
		world.hurt_player_segment(before, p.at, SIZE - 1.0, master.title)
	queue_redraw()


func anchor_hit(_anchor: Anchor, from: Vector2, to: Vector2) -> bool:
	for p: Plate in list.duplicate():
		if p.age > WAIT and near_segment(p.at, from, to) < SIZE + 7.0:
			_smash(p)
			Sfx.play(&"clank", 0.1, 0.0, 1.2)
	return false


func slam_at(pos: Vector2, radius: float) -> void:
	for p: Plate in list.duplicate():
		if p.age > WAIT and p.at.distance_to(pos) < radius + SIZE:
			_smash(p)


func peril(at: Vector2) -> float:
	var d := 0.0
	for p in list:
		var going := p.age < WAIT + OUT
		if near_segment(at, p.at, p.to if going else p.at.move_toward(master.global_position, 60.0)) < SIZE + 9.0:
			d += 1.5
	return d


func _draw() -> void:
	for p in list:
		if p.age < WAIT + OUT * 0.6:
			var k := minf(1.0, p.age / WAIT)
			draw_line(p.at, p.to, Color(Art.RED, 0.16), SIZE * 2.0)
			draw_line(p.at, p.to, Color(Art.RED, 0.28), SIZE * 2.0 * k)
