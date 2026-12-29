class_name Noose
extends Feature
## Pearls on a thread, drawn tight round the diver. The anchor cuts it; a roll slips through.

const WIDE := 116.0
const TELL := 0.9
const BEADS := 16

var master: Boss
var mid := Vector2.ZERO
var r := 0.0
var tell := 0.0
var pace := 0.0
var on := false
var _age := 0.0


static func install(w: World, owner_boss: Boss) -> Noose:
	var f := Noose.new()
	f.world = w
	f.land = w.terrain
	f.master = owner_boss
	f.material = Art.unlit()
	w.terrain.add_child(f)
	w.terrain.parts.append(f)
	return f


func tie(seconds: float) -> void:
	mid = world.player.global_position
	r = WIDE
	tell = TELL
	pace = WIDE / seconds
	on = true
	Sfx.play(&"noose", 0.0)


func undo() -> void:
	on = false
	queue_redraw()


func tick(dt: float) -> void:
	if not on:
		return
	_age += dt
	queue_redraw()
	if tell > 0.0:
		tell -= dt
		return
	r -= pace * dt
	var p := world.player
	if absf(p.global_position.distance_to(mid) - r) < 6.0 and world.hurt_player_circle(p.global_position, 4.0, master.title):
		_scatter(false)
	elif r < 9.0:
		_scatter(false)


func anchor_hit(anchor: Anchor, from: Vector2, to: Vector2) -> bool:
	if on and tell <= 0.0 and anchor.state in [Anchor.FLYING, Anchor.RETURNING] \
			and (from.distance_to(mid) - r) * (to.distance_to(mid) - r) <= 0.0:
		var at := to
		_scatter(true)
		world.fx.text(at + Vector2(0, -16), "Cut", Art.GOLD)
		world.fx.bolt(at, master.global_position, Art.CREAM)
		master.call(&"thread_cut", at)
	return false


func _scatter(cut: bool) -> void:
	on = false
	Sfx.play(&"thread_snap" if cut else &"ward_pop", 0.04)
	for i in BEADS:
		var way := Vector2.from_angle(i * TAU / BEADS + _age)
		world.fx.burst(mid + way * r, Art.CREAM, 2, 120.0 if cut else 50.0, {dir = way, spread = 0.8})
	queue_redraw()


func dangers() -> Array[Vector2]:
	return []


## How close a spot is to the thread, for the bot.
func near(at: Vector2) -> bool:
	return on and tell <= 0.0 and absf(at.distance_to(mid) - r) < 13.0


func _draw() -> void:
	if not on:
		return
	var ready_now := tell <= 0.0
	var a := 0.45 + 0.25 * sin(_age * 26.0) if not ready_now else 1.0
	draw_arc(mid, r, 0.0, TAU, 72, Color(Art.INK, 0.6 * a), 4.0)
	draw_arc(mid, r, 0.0, TAU, 72, Color(Art.CORAL if ready_now else Art.CREAM, 0.8 * a), 1.0)
	var t := Art.tex("bullets")
	for i in BEADS:
		var at := (mid + Vector2.from_angle(i * TAU / BEADS + _age * 0.7) * r).round()
		draw_circle(at, 9.0, Color(Art.MINT, 0.16 * a))
		draw_texture_rect_region(t, Rect2(at - Vector2(6, 6), Vector2(12, 12)), Art.cell(t, 2, Bullets.FRAMES), Color(1, 1, 1, a))
