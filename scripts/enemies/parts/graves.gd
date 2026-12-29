class_name Graves
extends Feature
## Holes the Undertaker digs. The diver who steps in loses 1 air and is spat out beside it. If he rolls
## into one himself, he sticks.

const WAIT := 1.0  ## from the mark to the open hole
const LASTS := 24.0
const HALF := Vector2(20, 11)  ## what counts as stepping in
const CATCH := Vector2(29, 21)  ## what a rolling ball falls into
const KEEP := 58.0  ## never marked closer to the diver than this

enum { MARK, HALF_DUG, OPEN, FILLED }


class Grave:
	var at: Vector2
	var age := 0.0
	var shut := -1.0  ## seconds since it was filled in
	var sprite: Sprite2D


var master: Boss
var list: Array[Grave] = []
var _sore := 0.0


static func install(w: World, owner_boss: Boss) -> Graves:
	var g := Graves.new()
	g.world = w
	g.land = w.terrain
	g.master = owner_boss
	w.terrain.add_child(g)
	w.terrain.parts.append(g)
	return g


func remove() -> void:
	world.terrain.parts.erase(self)
	queue_free()


func open_ones() -> Array[Grave]:
	return list.filter(func(g: Grave) -> bool: return g.shut < 0.0)


func dig(count: int) -> void:
	var p := world.player.global_position
	var r := world.room.rect.grow_individual(-44.0, -38.0, -44.0, -30.0)
	for i in count:
		var best := Vector2.INF
		var score := INF
		for k in 40:
			var at := p + Vector2.from_angle(randf() * TAU) * randf_range(KEEP + 4.0, 120.0)
			if not r.has_point(at) or not _clear(at) or at.distance_to(master.global_position) < 52.0:
				continue
			if open_ones().any(func(g: Grave) -> bool: return g.at.distance_to(at) < 78.0):
				continue
			# best of all somewhere between him and where the diver likes to stand
			var s := Feature.near_segment(at, master.global_position, p) + randf() * 30.0
			if s < score:
				score = s
				best = at
		if best == Vector2.INF:
			continue
		var g := Grave.new()
		g.at = best.round()
		g.sprite = Art.sprite("grave", 4, false, false)
		g.sprite.position = g.at
		g.sprite.offset = Vector2(0, -5)  # the headstone stands behind the hole
		add_child(g.sprite)
		list.append(g)


func _clear(at: Vector2) -> bool:
	for i in 8:
		if world.room.solid_at(at + Vector2.from_angle(i * TAU / 8.0) * Vector2(30, 22)):
			return false
	return true


static func _inside(at: Vector2, middle: Vector2, half: Vector2) -> bool:
	return ((at - middle) / half).length() < 1.0


func tick(dt: float) -> void:
	_sore -= dt
	for g: Grave in list.duplicate():
		if g.shut >= 0.0:
			g.shut += dt
			g.sprite.frame = FILLED
			g.sprite.modulate.a = clampf(2.4 - g.shut, 0.0, 1.0)
			if g.shut > 2.4:
				g.sprite.queue_free()
				list.erase(g)
			continue
		var was := g.age
		g.age += dt
		if g.age >= WAIT and was < WAIT and _inside(world.player.global_position, g.at, HALF + Vector2(9, 9)):
			g.age = WAIT - 0.05  # not with someone standing on it
			continue
		if g.age < WAIT:
			g.sprite.frame = MARK if g.age < WAIT * 0.5 else HALF_DUG
			if randf() < dt * 26.0:
				world.fx.burst(g.at + Vector2(randf_range(-20, 20), 0), Color("9a8a74"), 2, 60.0)
			continue
		if was < WAIT:
			world.shake(1.5)
			world.fx.burst(g.at, Color("9a8a74"), 14, 110.0)
		g.sprite.frame = OPEN
		if g.age > LASTS:
			fill(g)
		else:
			_mind_the_diver(g)
	queue_redraw()


func _mind_the_diver(g: Grave) -> void:
	var p := world.player
	if p.state != Player.NORMAL or _sore > 0.0 or not _inside(p.global_position, g.at, HALF):
		return
	_sore = 0.4
	p.take_hit(g.at, "an open grave")
	var out := p.global_position - g.at
	if out.length() < 2.0:
		out = Vector2.DOWN
	out = out.normalized()
	p.global_position = world.room.nearest_fit(g.at + out * (HALF.x + 12.0), 6.0)
	p.velocity = out * 170.0
	world.fx.burst(g.at, Color("9a8a74"), 14, 120.0)
	Sfx.play(&"overboard", 0.0, -4.0)


func fill(g: Grave) -> void:
	if g.shut < 0.0:
		g.shut = 0.0


func fill_all() -> void:
	for g in list:
		fill(g)


## The open grave something round falls into on its way from `a` to `b`.
func swallows(a: Vector2, b: Vector2) -> Grave:
	for g in open_ones():
		if g.age >= WAIT and (_inside(b, g.at, CATCH) or _inside(Geometry2D.get_closest_point_to_segment(g.at, a, b), g.at, CATCH)):
			return g
	return null


func crowded(pos: Vector2) -> bool:
	return open_ones().any(func(g: Grave) -> bool: return g.at.distance_to(pos) < 34.0)


func peril(at: Vector2) -> float:
	for g in open_ones():
		if _inside(at, g.at, HALF + Vector2(9, 9)):
			return 1.6
	return 0.0


## A pale rim, so the hole can be told from the dark floor.
func _draw() -> void:
	for g in open_ones():
		var opened := g.age >= WAIT
		var tone := Color(Art.CREAM, 0.42 + 0.14 * sin(g.age * 4.0)) if opened else Color(Art.RED, 0.8)
		var pts := PackedVector2Array()
		for i in 29:
			pts.append(g.at + Vector2.from_angle(i * TAU / 28.0) * (HALF + Vector2(4, 4)))
		draw_polyline(pts, tone, 1.0)
		if not opened:
			var fill_to := PackedVector2Array()
			for q in pts:
				fill_to.append(g.at.lerp(q, g.age / WAIT))
			draw_colored_polygon(fill_to.slice(0, 28), Color(Art.RED, 0.25))
