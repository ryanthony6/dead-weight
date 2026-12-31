class_name WormHoles
extends Feature
## What the Shipworm eats out of the deck, two tiles by two, and the boards nailed over it afterwards.
## A hole always has sound floor all the way round it, so no number of them can cut the room in two.

const MOST := 6  ## open at once; the oldest is boarded over for the next
const CLEAR := 46.0  ## from the doors and from where the diver came in
const PATCH := 0.35  ## seconds the boards take


class Hole:
	var cell := Vector2i.ZERO  ## its upper left tile
	var at := Vector2.ZERO
	var shut := -1.0  ## seconds since it was boarded over
	var rough := []  ## splinters round the rim


var list: Array[Hole] = []
var _tex: Texture2D


static func install(w: World) -> WormHoles:
	var f := WormHoles.new()
	f.world = w
	f.land = w.terrain
	f._tex = Art.tex("pit_" + w.room.theme)
	w.terrain.add_child(f)
	w.terrain.parts.append(f)
	return f


func open_ones() -> Array[Hole]:
	return list.filter(func(h: Hole) -> bool: return h.shut < 0.0)


## The middle of the hole nearest to `to`, one that is there already or one that can be dug.
func nearest(to: Vector2) -> Vector2:
	var best := Vector2.INF
	for h in open_ones():
		if h.at.distance_to(to) < best.distance_to(to):
			best = h.at
	var c := world.room.cell(to - Vector2(8, 8))
	for y in range(-6, 7):
		for x in range(-6, 7):
			var at := _middle(c + Vector2i(x, y))
			if at.distance_to(to) < best.distance_to(to) and _can_dig(c + Vector2i(x, y)):
				best = at
	return best


func _middle(c: Vector2i) -> Vector2:
	return Vector2(c * Room.T) + Vector2(16, 16)


func _can_dig(c: Vector2i) -> bool:
	for y in range(-1, 3):
		for x in range(-1, 3):
			if world.room.value(c + Vector2i(x, y)) != 0:
				return false
	var at := _middle(c)
	return at.distance_to(world.room.start) > CLEAR and world.room.door_spots.all(func(d: Vector2) -> bool: return d.distance_to(at) > CLEAR)


func dig(at: Vector2) -> void:
	if open_ones().any(func(h: Hole) -> bool: return h.at == at):
		return
	if open_ones().size() >= MOST:
		board_up(open_ones()[0])
	var h := Hole.new()
	h.at = at
	h.cell = world.room.cell(at - Vector2(16, 16))
	list = list.filter(func(o: Hole) -> bool: return o.at.distance_to(at) > 40.0)  # new holes go through old boards
	list.append(h)
	for i in 22:
		h.rough.append([randf() * TAU, randf_range(3.0, 8.0)])
	for c in _cells(h):
		world.room.open_pit(c)
	world.fx.wipe_decals(at, 26.0)
	world.fx.burst(at, Art.WOOD, 26, 190.0, {size = 3.0})
	world.fx.burst(at, Art.CREAM, 8, 120.0)
	Sfx.play(&"plank_break")
	queue_redraw()


func _cells(h: Hole) -> Array[Vector2i]:
	return [h.cell, h.cell + Vector2i.RIGHT, h.cell + Vector2i.DOWN, h.cell + Vector2i.ONE]


func board_up(h: Hole) -> void:
	if h.shut >= 0.0:
		return
	h.shut = 0.0
	for c in _cells(h):
		world.room.close_pit(c)
	Sfx.play(&"thunk", 0.1, -6.0, 0.8)
	world.fx.burst(h.at, Art.WOOD, 8, 60.0)


func board_all() -> void:
	for h in open_ones():
		board_up(h)


func crowded(pos: Vector2) -> bool:
	return open_ones().any(func(h: Hole) -> bool: return h.at.distance_to(pos) < 30.0)


func tick(dt: float) -> void:
	for h in list:
		if h.shut >= 0.0 and h.shut < PATCH:
			h.shut += dt
			queue_redraw()


func _draw() -> void:
	for h in list:
		if h.shut < PATCH:
			_draw_hole(h)
		if h.shut >= 0.0:
			_draw_boards(h)


func _draw_hole(h: Hole) -> void:
	var at := Vector2(h.cell * Room.T)
	for x in 2:
		draw_texture_rect_region(_tex, Rect2(at + Vector2(x * 16, 0), Vector2(16, 16)), Rect2(16, 0, 16, 16))
		draw_texture_rect_region(_tex, Rect2(at + Vector2(x * 16, 16), Vector2(16, 16)), Rect2(32 + x * 16, 0, 16, 16))
	draw_texture_rect_region(_tex, Rect2(at, Vector2(4, 16)), Rect2(32, 0, 4, 16))
	draw_texture_rect_region(_tex, Rect2(at + Vector2(28, 0), Vector2(4, 16)), Rect2(60, 0, 4, 16))
	for r: Array in h.rough:  # broken ends of planks, pointing in
		var dir := Vector2.from_angle(r[0])
		var edge := h.at + dir * 16.0 / maxf(absf(dir.x), absf(dir.y))
		var side := dir.orthogonal() * 2.5
		draw_colored_polygon(PackedVector2Array([edge + side, edge - side, edge - dir * r[1]]), Color("5c4a4c"))
		draw_line(edge + side, edge - dir * r[1], Color("8a6a5c"), 1.0)


func _draw_boards(h: Hole) -> void:
	var at := Vector2(h.cell * Room.T)
	for i in 4:
		var there := clampf(h.shut / PATCH * 4.0 - i, 0.0, 1.0)
		if there <= 0.0:
			return
		var lean := -1.0 if i % 2 else 1.0
		var r := Rect2(at + Vector2(-2.0 + lean, i * 8.0 - (1.0 - there) * 10.0), Vector2(36, 7))
		draw_rect(r.grow(1.0), Color("241b26"))
		draw_rect(r, Color("463538") if i % 2 else Color("4e3c3c"))
		draw_rect(Rect2(r.position, Vector2(36, 1)), Color("66504c"))
		for x: float in [2.0, 33.0]:
			draw_rect(Rect2(r.position + Vector2(x, 3), Vector2.ONE), Color(Art.SILVER, 0.7))
