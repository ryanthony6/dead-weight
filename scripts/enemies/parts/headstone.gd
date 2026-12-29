class_name Headstone
extends Feature
## A gravestone the Undertaker throws at the diver. Landing close, it chains them to it: they can drag it
## along, slowly, and no farther than the chain allows. Three blows of the anchor break it, and so does
## the Undertaker, if he can be made to roll into it. That costs him his plates.

const FLIGHT := 0.55
const CRUSH := 24.0  ## what it falls on
const LEASH := 80.0
const HOLDS := 8.0  ## seconds the chain stays on
const STANDS := 13.0  ## and the stone, from landing
const SIZE := 11.0
const DRAG := 26.0  ## how fast it gives way to someone pulling
const TUG := 90.0  ## the most the chain pulls back; never faster than a walk
const FACE := Color("6f83a6")
const DARK := Color("35425f")

enum { GONE, HELD, FLYING, STANDING }

var master: Boss
var state: int = GONE
var at := Vector2.ZERO  ## where it stands, or comes down
var ring := 60.0  ## how near it has to land to get hold of the diver
var chained := false
var left := 0.0
var cracks := 0
var _from := Vector2.ZERO
var _age := 0.0
var _sore := 0.0  ## one swing counts once
var _jammed := 0.0  ## seconds it has been stuck behind something with the chain stretched
var _marks: Array[Fx.Mark] = []
var _stone := Node2D.new()
var _links := Node2D.new()


static func install(w: World, owner_boss: Boss) -> Headstone:
	var f := Headstone.new()
	f.world = w
	f.land = w.terrain
	f.master = owner_boss
	w.terrain.add_child(f)
	w.terrain.parts.append(f)
	f._stone.draw.connect(f._draw_stone)
	w._actors.add_child(f._stone)
	f._links.draw.connect(f._draw_links)
	w.fx.floor_layer.add_child(f._links)
	return f


## Up over his head. It comes down `seconds` from now, near where the diver is going.
func heave(to: Vector2, reach: float, seconds: float) -> void:
	state = HELD
	at = world.room.nearest_fit(to, SIZE)
	ring = reach
	left = seconds
	cracks = 0
	_marks.append(world.fx.warn_circle(at, CRUSH, seconds + FLIGHT))


func throw() -> void:
	_from = master.global_position + Vector2(0, -44)
	state = FLYING
	left = FLIGHT


func standing() -> bool:
	return state == STANDING


func clear() -> void:
	for m in _marks:
		world.fx.cancel(m)
	_marks.clear()
	if state == STANDING:
		world.fx.burst(at, FACE, 12, 90.0)
	state = GONE
	chained = false
	_repaint()


func remove() -> void:
	clear()
	world.terrain.parts.erase(self)
	_stone.queue_free()
	_links.queue_free()
	queue_free()


func tick(dt: float) -> void:
	if state == GONE:
		return
	_age += dt
	_sore -= dt
	left -= dt
	if state == HELD and master.state != &"stone":  # knocked out of his hands
		clear()
	elif state == FLYING and left <= 0.0:
		_land()
	elif state == STANDING:
		if chained:
			_hold(dt)
		if left <= 0.0:  # sinks into the silt
			clear()
	_repaint()


func _land() -> void:
	state = STANDING
	left = STANDS
	_marks.clear()
	_jammed = 0.0
	var p := world.player
	world.shake(5.0)
	Sfx.play(&"boss_slam", 0.05, -2.0, 0.8)
	world.fx.burst(at, Color("9a8a74"), 22, 160.0, {size = 3.0})
	world.fx.ring(at, ring, Art.SILVER, 0.3, 3.0)
	world.smash_props(at, CRUSH)
	world.hurt_player_circle(at, CRUSH - 2.0, master.title)
	if p.global_position.distance_to(at) < ring and p.state in [Player.NORMAL, Player.ROLL]:
		chained = true
		Sfx.play(&"hook")
		world.fx.bolt(at, p.global_position, Art.SILVER)
		world.fx.text(p.global_position + Vector2(0, -26), "Chained", Art.CORAL, 10, 1.2)


## The chain only ever stops the diver from walking off. If a zip or a roll takes them farther, the stone
## is what gives, so it can't drag anyone into anything.
func _hold(dt: float) -> void:
	var p := world.player
	if left < STANDS - HOLDS or p.state == Player.DEAD:
		_let_go()
		return
	var d := p.global_position - at
	var over := d.length() - LEASH
	if over <= 0.0:
		_jammed = 0.0
		return
	var go := d.normalized() * minf(DRAG + maxf(0.0, over - 8.0) * 9.0, 520.0) * dt
	var was := at
	for way: Vector2 in [go, Vector2(go.x, 0), Vector2(0, go.y)]:
		if world.room.fits(at + way, SIZE - 3.0):
			at += way
			break
	if randf() < dt * 20.0:
		world.fx.burst(at + Vector2(0, 4), Color("9a8a74"), 1, 40.0)
	_jammed = _jammed + dt if over > 40.0 and at.distance_to(was) < go.length() * 0.5 else 0.0
	if _jammed > 0.3:  # round a corner: the chain breaks
		_let_go()
	elif p.state == Player.NORMAL and over < 40.0 and world.room.fits(p.global_position - d.normalized() * 8.0, 5.0):
		p.shove -= d.normalized() * minf(over * 14.0, TUG)


func _let_go() -> void:
	if not chained:
		return
	chained = false
	Sfx.play(&"thread_snap", 0.0, 0.0, 0.7)
	for i in 6:
		world.fx.burst(at.lerp(world.player.global_position, i / 5.0), Art.SILVER, 3, 70.0)


## Never changes the anchor's flight.
func anchor_hit(anchor: Anchor, from: Vector2, to: Vector2) -> bool:
	if state == STANDING and _sore <= 0.0 and Feature.near_segment(at, from, to) < SIZE + anchor.size():
		_sore = 0.3
		_chip()
	return false


func slam_at(pos: Vector2, r: float) -> void:
	if state == STANDING and _sore <= 0.0 and at.distance_to(pos) < r + SIZE:
		_sore = 0.3
		_chip()


func _chip() -> void:
	cracks += 1
	world.fx.burst(at + Vector2(0, -12), FACE, 10, 130.0, {size = 3.0})
	world.shake(1.5)
	Sfx.play(&"clank", 0.08, 2.0, 0.7)
	if cracks >= 3:
		_break(Art.CREAM)


## True when he has just rolled into it.
func met(from: Vector2, to: Vector2, size: float) -> bool:
	if state != STANDING or Feature.near_segment(at, from, to) > size + SIZE - 4.0:
		return false
	_break(Art.GOLD)
	return true


func _break(tone: Color) -> void:
	_let_go()
	world.fx.burst(at + Vector2(0, -10), FACE, 30, 200.0, {size = 4.0})
	world.fx.burst(at + Vector2(0, -10), DARK, 14, 140.0, {size = 3.0})
	world.fx.ring(at, 40.0, tone, 0.35, 4.0)
	Sfx.play(&"seal_crack", 0.05, -4.0, 1.2)
	state = GONE
	_repaint()


# --------------------------------------------------------------------- drawing
func _repaint() -> void:
	_stone.position = master.global_position if state == HELD else at
	_stone.queue_redraw()
	_links.queue_redraw()


func _draw_stone() -> void:
	if state == GONE:
		return
	var up := Vector2.ZERO
	var tilt := 0.0
	if state == HELD:
		up = Vector2(sin(_age * 50.0), -46.0)
	elif state == FLYING:
		var k := 1.0 - left / FLIGHT
		up = (_from - at) * (1.0 - k) + Vector2(0, -46.0 * sin(k * PI))
		tilt = k * TAU
	else:
		tilt = 0.06 * sin(_age * 30.0) if _sore > 0.0 else 0.05
		_stone.draw_set_transform(Vector2(0, 3), 0.0, Vector2(1.0, 0.4))
		_stone.draw_circle(Vector2.ZERO, 16.0, Color(Art.INK, 0.5))
	_stone.draw_set_transform(up.round() + (Vector2(0, -12) if state != STANDING else Vector2.ZERO), tilt)
	var y := 12.0 if state != STANDING else 2.0
	for s: Array in [[2.0, Art.INK], [0.0, DARK]]:  # a slab with a round top
		_stone.draw_rect(Rect2(-9 - s[0], y - 20 - s[0], 21 + s[0] * 2.0, 20 + s[0] * 2.0), s[1])
		_stone.draw_circle(Vector2(1.5, y - 20), 10.5 + s[0], s[1])
	_stone.draw_rect(Rect2(-9, y - 20, 18, 19), FACE)
	_stone.draw_circle(Vector2(0, y - 20), 9.0, FACE)
	_stone.draw_rect(Rect2(-1, y - 26, 3, 13), DARK)  # the cross
	_stone.draw_rect(Rect2(-5, y - 22, 11, 3), DARK)
	_stone.draw_rect(Rect2(-6, y - 9, 12, 1), DARK)
	_stone.draw_rect(Rect2(-6, y - 6, 9, 1), DARK)
	for i in cracks:
		var from := Vector2(-8 + i * 9, y - 24 + i * 4)
		_stone.draw_polyline(PackedVector2Array([from, from + Vector2(5, 6), from + Vector2(2, 11), from + Vector2(7, 18)]), Art.INK, 2.0)
	_stone.draw_set_transform(Vector2.ZERO)


func _draw_links() -> void:
	if state in [HELD, FLYING]:  # how far the chain will reach when it lands
		_links.draw_arc(at, ring, 0.0, TAU, 48, Color(Art.SILVER, 0.5 + 0.3 * sin(_age * 16.0)), 1.5)
	if not chained:
		return
	var p := world.player.global_position
	var d := p - at
	var tight := clampf(d.length() / LEASH, 0.0, 1.0)
	_links.draw_arc(at, LEASH, 0.0, TAU, 64, Color(Art.SILVER, 0.1 + 0.35 * tight * tight), 1.0)
	var links := Art.tex("chain")
	var n := int(d.length() / 5.0)
	for i in n:
		var k := i / float(maxi(n, 1))
		_links.draw_set_transform(at + d * k + Vector2(0, 12.0 * (1.0 - tight) * sin(k * PI)), d.angle())
		_links.draw_texture_rect_region(links, Rect2(-3, -3, 6, 6), Art.cell(links, i % 2, 2), Color(1.0, 0.8, 0.75))
	_links.draw_set_transform(p, 0.0, Vector2(1.0, 0.5))
	_links.draw_arc(Vector2.ZERO, 9.0, 0.0, TAU, 20, Art.SILVER, 2.0)
	_links.draw_set_transform(Vector2.ZERO)
