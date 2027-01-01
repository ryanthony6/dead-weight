class_name AtlasDome
extends Feature
## The glass over the arena. While it sags, panes come down in marked spots and the sea pours in after some of them for a moment.
## Twice a whole part of it falls for good, and that ground is gone.

const PANE := 15.0  ## radius of a falling one
const GUIDE := 0.9  ## warning before it lands
const GUSH := 10.0  ## radius of the water that hurts
const CHIPS := 5  ## splinters from a pane
const POURS := 3.0
const SPREAD := 36.0  ## the water pushes this far
const PUSH := 55.0
const APART := 46.0  ## between two of either, so there is always a way through
const PARTS := [[Rect2i(1, 2, 3, 14), Rect2i(26, 2, 3, 14)], [Rect2i(4, 14, 22, 2)]]  ## in tiles, what goes with each phase


class Pane:
	var at: Vector2
	var wait := 0.0
	var guide := GUIDE
	var span := GUIDE
	var mark: Fx.Mark
	var wet := false
	var pose := 0


class Gush:
	var at: Vector2
	var age := 0.0


var title := ""
var sag := 0.0  ## 0 held up well, 1 as bad as it gets; Atlas sets it
var most := 2  ## shafts of water at once
var panes: Array[Pane] = []
var gushes: Array[Gush] = []
var shy: Callable  ## says where Atlas is about to strike: no glass there as well
var _next := 0.8
var _falling: Array = []  ## [part, seconds left]
var _over := Node2D.new()
var _age := 0.0


static func install(w: World, killer: String) -> AtlasDome:
	var f := AtlasDome.new()
	f.world = w
	f.land = w.terrain
	f.title = killer
	w.terrain.add_child(f)
	w.terrain.parts.append(f)
	f._over.material = Art.unlit()
	f._over.z_index = 2
	f._over.draw.connect(f._draw_over)
	f.add_child(f._over)
	return f


# ------------------------------------------------------------------- glass and water
func tick(dt: float) -> void:
	_age += dt
	if sag > 0.05:
		_next -= dt * sag
		if _next <= 0.0:
			_next = randf_range(0.7, 1.0)
			_drop_one()
	for i in range(panes.size() - 1, -1, -1):
		var p := panes[i]
		if p.wait > 0.0:
			p.wait -= dt
			continue
		if p.mark == null:
			p.mark = world.fx.warn_circle(p.at, PANE, p.guide)
		p.guide -= dt
		if p.guide <= 0.0:
			panes.remove_at(i)
			_land(p)
	for i in range(gushes.size() - 1, -1, -1):
		var g := gushes[i]
		g.age += dt
		if g.age > 0.15:
			world.hurt_player_circle(g.at, GUSH - 4.0, title)
		if randf() < dt * 26.0:
			world.fx.burst(g.at + Vector2(randf_range(-7, 7), 2), Art.FOAM, 1, 60.0, {rise = 30.0})
		if g.age > POURS:
			gushes.remove_at(i)
	_tick_collapse(dt)
	_free_the_diver()
	_over.queue_redraw()


## More than half of them go for the diver, the rest fall wherever there is room.
func _drop_one() -> void:
	var r := world.room.rect
	var near := randf() < 0.6
	for i in 12:
		var at := Vector2(randf_range(r.position.x, r.end.x), randf_range(r.position.y + 50.0, r.end.y))
		if near and i < 6:
			at = world.player.global_position + world.player.velocity * 0.4 + Vector2.from_angle(randf() * TAU) * randf_range(0.0, 26.0)
		if drop(at):
			return


## False when there is no room for one there.
func drop(at: Vector2, wait := 0.0, guide := GUIDE) -> bool:
	if not world.room.fits(at, 12.0) or land.crowded(at) or (shy.is_valid() and shy.call(at)):
		return false
	for p in panes:
		if p.at.distance_to(at) < APART:
			return false
	for g in gushes:
		if g.at.distance_to(at) < APART:
			return false
	var p := Pane.new()
	p.at = at
	p.wait = wait
	p.guide = guide
	p.span = guide
	p.pose = randi() % 3
	p.wet = gushes.size() + panes.filter(func(q: Pane) -> bool: return q.wet).size() < most and randf() < 0.6
	panes.append(p)
	return true


func _land(p: Pane) -> void:
	world.fx.ring(p.at, PANE + 4.0, Color("6fcfc8"), 0.22, 3.0)
	world.fx.burst(p.at, Color("b8efe2"), 14, 130.0, {size = 3.0})
	world.fx.decal(p.at, Color("2a97a0", 0.45))
	world.shake(1.4)
	Sfx.play(&"dome_crack", 0.12, -5.0)
	world.hurt_player_circle(p.at, PANE - 3.0, title)
	world.bullets.ring(&"shot", p.at, CHIPS, 88.0, randf() * TAU, {source = title, life = 1.8, radius = 3.0})
	if p.wet:
		var g := Gush.new()
		g.at = p.at
		gushes.append(g)
		Sfx.play(&"spout", 0.1, -8.0, 1.3)


## Nothing in the air and nothing pouring in.
func clear() -> void:
	for p in panes:
		if p.mark:
			world.fx.cancel(p.mark)
	panes.clear()
	gushes.clear()
	sag = 0.0


func push_at(pos: Vector2, afloat: bool) -> Vector2:
	var out := Vector2.ZERO
	if not afloat:
		for g in gushes:
			var d := pos.distance_to(g.at)
			if d < SPREAD and d > 0.5:
				out += g.at.direction_to(pos) * PUSH * (1.0 - d / SPREAD)
	return out


## The marks the bot sees by itself. This is for the water.
func peril(at: Vector2) -> float:
	for g in gushes:
		if g.at.distance_to(at) < GUSH + 8.0:
			return 1.6
	return 0.0


# -------------------------------------------------------------------- parts that fall for good
func groan(part: int, seconds: float) -> void:
	_falling = [part, seconds]
	for q: Rect2i in PARTS[part]:
		var r := Rect2(q.position * Room.T, q.size * Room.T)
		if r.size.x > r.size.y:
			world.fx.warn_line(Vector2(r.position.x, r.get_center().y), Vector2(r.end.x, r.get_center().y), r.size.y, seconds)
		else:
			world.fx.warn_line(Vector2(r.get_center().x, r.position.y), Vector2(r.get_center().x, r.end.y), r.size.x, seconds)


func _tick_collapse(dt: float) -> void:
	if _falling.is_empty():
		return
	var was: float = _falling[1]
	_falling[1] -= dt
	for q: Rect2i in PARTS[_falling[0]]:
		if randf() < dt * 30.0:  # splinters first
			world.fx.burst(Vector2(q.position * Room.T) + Vector2(randf() * q.size.x, randf() * q.size.y) * Room.T, Color("b8efe2"), 2, 50.0)
	if was > 0.3 and _falling[1] <= 0.3:
		Sfx.play(&"dome_fall", 0.0, 2.0)
	if _falling[1] <= 0.0:
		var part: int = _falling[0]
		_falling = []
		for q: Rect2i in PARTS[part]:
			_close(q)
		world.shake(8.0)
		world.hitstop(0.12)


func _close(q: Rect2i) -> void:
	var r := Rect2(q.position * Room.T, q.size * Room.T)
	var p := world.player
	if r.has_point(p.global_position):
		p.take_hit(r.get_center(), title)
	pile(q)
	if p.anchor.state in [Anchor.FLYING, Anchor.STUCK] and r.grow(4.0).has_point(p.anchor.global_position):
		p.anchor.haul()
	for c in world._pickups:
		if world.room.solid_at(c.position):
			c.position = world.room.nearest_fit(c.position, 6.0)
	for i in int(r.get_area() / 500.0):
		world.fx.burst(r.position + Vector2(randf() * r.size.x, randf() * r.size.y), [Color("b8efe2"), Color("6fcfc8"), Art.GOLD].pick_random(), 4, 170.0, {size = 3.0, life = 0.6})


## The rubble over that ground, and nobody gets through it.
func pile(q: Rect2i) -> void:
	var r := Rect2(q.position * Room.T, q.size * Room.T)
	for y in q.size.y:
		for x in q.size.x:
			world.room._put(q.position + Vector2i(x, y), Room.WALL)
	var body := StaticBody2D.new()
	body.collision_mask = 0
	body.position = r.get_center()
	var shape := RectangleShape2D.new()
	shape.size = r.size
	var cs := CollisionShape2D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	var wide := r.size.x > r.size.y
	var heap := Art.sprite("atlas_heap_low" if wide else "atlas_heap_side")
	heap.centered = false
	heap.show_behind_parent = true
	if wide:
		heap.position = r.position - Vector2(2, 5)
	else:
		heap.flip_h = r.position.x > world.room.rect.get_center().x
		heap.position = r.position - Vector2(4 if heap.flip_h else 0, 4)
	add_child(heap)


## Whatever has just closed, nobody stays inside it.
func _free_the_diver() -> void:
	var p := world.player
	if p.state == Player.NORMAL and world.room.solid_at(p.global_position):
		p.global_position = world.room.nearest_fit(p.global_position, 6.0)


# ------------------------------------------------------------------------ looks
func _draw_over() -> void:
	var t := Art.tex("atlas_glass")
	for p in panes:
		if p.wait > 0.0:
			continue
		var k := clampf(1.0 - p.guide / 0.5, 0.0, 1.0)
		if p.guide < 0.5:
			var at := p.at + Vector2(0, -170.0 * (1.0 - k * k))
			_over.draw_texture_rect_region(t, Rect2((at - Vector2(16, 24)).round(), Vector2(32, 36)), Art.cell(t, (p.pose + int(_age * 12.0)) % 3, 4), Color(1, 1, 1, minf(1.0, k * 4.0)))
	for g in gushes:
		var open := minf(1.0, minf(g.age / 0.2, (POURS - g.age) / 0.4))
		var wide := GUSH * 1.5 * open
		var top := g.at - Vector2(0, 230)
		_over.draw_polygon(PackedVector2Array([top + Vector2(-wide / 2, 0), top + Vector2(wide / 2, 0), g.at + Vector2(wide / 2, 0), g.at + Vector2(-wide / 2, 0)]),
			PackedColorArray([Color("6fcfc8", 0.0), Color("6fcfc8", 0.0), Color("6fcfc8", 0.55), Color("6fcfc8", 0.55)]))
		for i in 3:  # streaks running down it
			var x := (i - 1) * wide * 0.3
			var y := fposmod(_age * 420.0 + i * 70.0, 190.0)
			_over.draw_line(g.at + Vector2(x, y - 190.0), g.at + Vector2(x, minf(0.0, y - 160.0)), Color(1, 1, 1, 0.45 * open), 1.0)
		_over.draw_set_transform(g.at, 0.0, Vector2(1.0, 0.5))
		_over.draw_circle(Vector2.ZERO, GUSH * open, Color("b8efe2", 0.8))
		for i in 2:
			var ripple := fposmod(g.age * 1.6 + i * 0.5, 1.0)
			_over.draw_arc(Vector2.ZERO, GUSH + ripple * 18.0, 0.0, TAU, 24, Color(Art.CREAM, 0.6 * (1.0 - ripple) * open), 1.0)
		_over.draw_set_transform(Vector2.ZERO)
