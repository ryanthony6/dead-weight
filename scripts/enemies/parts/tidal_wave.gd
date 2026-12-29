class_name TidalWave
extends Feature
## The sea draws back, then comes across the whole room. Only an anchor in the floor holds against it.

const TELL := 1.7
const PACE := 215.0

var master: Boss
var tell := 0.0
var y := 0.0
var rolling := false
var held := false
var _met := false
var _age := 0.0


static func install(w: World, owner_boss: Boss) -> TidalWave:
	var f := TidalWave.new()
	f.world = w
	f.land = w.terrain
	f.master = owner_boss
	f.material = Art.unlit()
	f.z_index = 1
	w.terrain.add_child(f)
	w.terrain.parts.append(f)
	return f


func rise() -> void:
	tell = TELL
	rolling = false
	held = false
	_met = false
	y = world.room.rect.position.y
	Sfx.play(&"wave_rise", 0.0)
	world.shake(2.0)


func calm() -> void:
	tell = 0.0
	rolling = false
	queue_redraw()


func busy() -> bool:
	return tell > 0.0 or rolling


func tick(dt: float) -> void:
	if not busy():
		return
	_age += dt
	queue_redraw()
	var r := world.room.rect
	if tell > 0.0:
		tell -= dt
		for i in 2:  # the water runs back to where it will come from
			world.fx.burst(Vector2(randf_range(r.position.x, r.end.x), randf_range(r.position.y + 30.0, r.end.y)), Color(Art.FOAM, 0.8), 1, 190.0,
				{dir = Vector2.UP, spread = 0.05, drag = 0.2, life = 0.5, size = 2.0})
		if tell <= 0.0:
			rolling = true
			Sfx.play(&"wave_crash", 0.0)
			world.shake(5.0)
		return
	y += PACE * dt
	world.shake(1.6)
	var p := world.player
	if not _met and y > p.global_position.y - 4.0:
		_met = true
		if p.anchor.holding():
			held = true
			Sfx.play(&"catch", 0.0, 0.0, 0.7)
			world.charge(0.04)
			world.fx.text(p.global_position + Vector2(0, -26), "Held fast", Art.GOLD, 10, 1.0)
			world.fx.burst(p.global_position, Art.FOAM, 26, 210.0, {dir = Vector2.DOWN, spread = 2.4})
		elif world.hurt_player_circle(p.global_position, 4.0, master.title):
			p.velocity = Vector2.DOWN * 360.0
	if y > r.end.y:
		rolling = false
		world.shake(4.0)
		if held and is_instance_valid(master) and master.dying < 0.0:
			master.call(&"backwash")


## The moving water carries whoever nothing holds.
func push_at(pos: Vector2, _afloat: bool) -> Vector2:
	if tell > 0.0:
		return Vector2(0, -26.0)
	return Vector2(0, 90.0) if rolling and absf(pos.y - y) < 26.0 else Vector2.ZERO


func _draw() -> void:
	if not busy():
		return
	var r := world.room.rect
	var t := Art.tex("wave_front")
	var frame := int(_age * 9.0) % 4
	var rise_by := 1.0 - clampf(tell / TELL, 0.0, 1.0)
	var top := y if rolling else r.position.y - 10.0 + 16.0 * rise_by
	var a := 1.0 if rolling else rise_by
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, maxf(0.0, top - r.position.y - 20.0)), Color(Art.SKY, 0.16 * a))
	var x := r.position.x
	while x < r.end.x:
		var w := minf(32.0, r.end.x - x)
		draw_texture_rect_region(t, Rect2(x, roundf(top - 43.0), w, 48.0), Rect2(frame * 32.0, 0, w, 48.0), Color(1, 1, 1, a))
		x += 32.0
	if tell > 0.0 and int(_age * 6.0) % 2:  # arrows on the floor: this way, all of it
		for i in 6:
			var at := Vector2(r.position.x + r.size.x * (i + 0.5) / 6.0, r.position.y + 70.0)
			draw_colored_polygon(PackedVector2Array([at + Vector2(-9, 0), at + Vector2(9, 0), at + Vector2(0, 11)]), Color(Art.CORAL, 0.6))
