class_name InkPools
extends Feature
## Ink that spreads over the floor, clings to whoever wades in and reaches up for them.
## Dragging the anchor through a pool wipes it away.

const WIDE := Vector2(35, 19)
const GROW := 1.6
const REACH_TELL := 0.75


class Pool:
	var at: Vector2
	var age := 0.0
	var left := 13.0
	var reach := -1.0  ## seconds until the fingers close, -1 while they are down
	var wait := 1.2
	var wiped := -1.0


var master: Boss
var pools: Array[Pool] = []


static func install(w: World, owner_boss: Boss) -> InkPools:
	var f := InkPools.new()
	f.world = w
	f.land = w.terrain
	f.master = owner_boss
	w.terrain.add_child(f)
	w.terrain.parts.append(f)
	return f


func spill(count: int) -> void:
	var p := world.player.global_position
	var area := world.room.rect.grow(-34.0)
	for i in count:
		for tries in 20:
			var at := p + Vector2.from_angle(randf() * TAU) * randf_range(56.0, 90.0 if i < 2 else 190.0)
			if area.has_point(at) and world.room.fits(at, 12.0) and at.distance_to(master.global_position) > 80.0 \
					and pools.all(func(o: Pool) -> bool: return o.at.distance_to(at) > 74.0):
				var pool := Pool.new()
				pool.at = at
				pools.append(pool)
				break
	Sfx.play(&"ink_spread", 0.0)


func drain_away() -> void:
	for p in pools:
		p.left = minf(p.left, 0.3)


func _inside(p: Pool, at: Vector2, grow := 0.0) -> bool:
	var size := (WIDE + Vector2(grow, grow)) * clampf(p.age / GROW, 0.0, 1.0)
	return size.x > 1.0 and ((at - p.at) / size).length() < 1.0


func tick(dt: float) -> void:
	if pools.is_empty():
		return
	var diver := world.player
	for i in range(pools.size() - 1, -1, -1):
		var p := pools[i]
		p.age += dt
		p.left -= dt
		if p.wiped >= 0.0:
			p.wiped += dt
			if p.wiped > 0.35:
				pools.remove_at(i)
			continue
		if p.left <= 0.0:
			pools.remove_at(i)
			continue
		var wading := diver.state == Player.NORMAL and _inside(p, diver.global_position)
		if wading:
			diver.burden += 3
		p.wait -= dt
		if p.reach < 0.0:
			if wading and p.wait <= 0.0 and p.age > GROW:
				p.reach = REACH_TELL
				Sfx.play(&"tentacle", 0.05, -5.0, 1.3)
		else:
			p.reach -= dt
			if p.reach <= 0.0:
				p.reach = -1.0
				p.wait = 1.6
				world.fx.burst(p.at, Art.LILAC, 14, 110.0, {rise = 60.0})
				if wading:
					world.hurt_player_circle(diver.global_position, 4.0, master.title)
	queue_redraw()


func anchor_hit(anchor: Anchor, from: Vector2, to: Vector2) -> bool:
	if anchor.state in [Anchor.FLYING, Anchor.RETURNING]:
		for p in pools:
			if p.wiped < 0.0 and p.age > 0.5 and near_segment(p.at, from, to) < 20.0:
				p.wiped = 0.0
				Sfx.play(&"string_cut", 0.08, -2.0)
				world.fx.burst(p.at, Color("80459a"), 18, 150.0)
				master.call(&"ink_wiped", p.at)
	return false


func crowded(pos: Vector2) -> bool:
	return pools.any(func(p: Pool) -> bool: return p.at.distance_to(pos) < 34.0)


func dangers() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for p in pools:
		if p.wiped < 0.0:
			out.append(p.at)
	return out


func nearest(from: Vector2) -> Vector2:
	var best := Vector2.INF
	for p in pools:
		if p.wiped < 0.0 and p.at.distance_to(from) < best.distance_to(from):
			best = p.at
	return best


func _draw() -> void:
	var t := Art.tex("ink_pool")
	for p in pools:
		var frame := 4 if p.wiped >= 0.0 else (3 if p.reach >= 0.0 else mini(2, int(p.age / GROW * 3.0)))
		var a := (1.0 - p.wiped / 0.35) if p.wiped >= 0.0 else clampf(p.left * 3.0, 0.0, 1.0)
		draw_texture_rect_region(t, Rect2((p.at - Vector2(40, 33)).round(), Vector2(80, 56)), Art.cell(t, frame, 5), Color(1, 1, 1, a))
		if p.reach >= 0.0:
			draw_set_transform(p.at, 0.0, Vector2(1.0, WIDE.y / WIDE.x))
			draw_arc(Vector2.ZERO, WIDE.x, 0.0, TAU, 40, Color(Art.CORAL, 0.5 + 0.5 * sin(p.age * 30.0)), 2.0)
			draw_set_transform(Vector2.ZERO)
