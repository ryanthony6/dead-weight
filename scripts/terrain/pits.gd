extends Feature
## Pits to fall into, and rotten planks that become pits when something heavy lands on them.

const SHAKE := 0.9  ## planks groan this long before they go

var planks := {}  ## Vector2i -> seconds left once cracked, -1 while they hold
var _tex: Texture2D


func setup(cells: Array[Vector2i]) -> void:
	_tex = Art.tex("pit_" + world.room.theme)
	for c in cells:
		planks[c] = -1.0
	queue_redraw()


## A few patches for rooms whose layout has none.
func scatter() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c in land.open_spots(3, 90.0, true):
		for d: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i(1, 1)]:
			if world.room.value(c + d) == 0 and not world.room.marks.has(c + d):
				out.append(c + d)
	return out


func crowded(pos: Vector2) -> bool:
	return planks.has(world.room.cell(pos))


func tick(dt: float) -> void:
	var going := false
	for c: Vector2i in planks:
		if planks[c] < 0.0:
			continue
		going = true
		planks[c] -= dt
		if randf() < dt * 14.0:
			world.fx.burst(world.room.centre(c), Art.WOOD, 1, 40.0)
		if planks[c] <= 0.0:
			_give_way(c)
			break  # planks changed under us; the rest follow next tick
	if going:
		queue_redraw()


func slam_at(pos: Vector2, radius: float) -> void:
	for c: Vector2i in planks:
		if planks[c] < 0.0 and world.room.centre(c).distance_to(pos) < radius + 9.0:
			_crack(c)


## The whole patch goes together.
func _crack(c: Vector2i) -> void:
	planks[c] = SHAKE + randf() * 0.12
	Sfx.play(&"creak", 0.1, -6.0, 1.5)
	for i in 4:
		var n: Vector2i = c + Room.DIRS[i]
		if planks.get(n, 0.0) < 0.0:
			_crack(n)


func _give_way(c: Vector2i) -> void:
	planks.erase(c)
	world.room.open_pit(c)
	Sfx.play(&"plank_break")
	world.shake(1.8)
	var at := world.room.centre(c)
	world.fx.wipe_decals(at, 17.0)
	world.fx.burst(at, Art.WOOD if world.room.theme == "wreck" else Art.SILVER, 9, 120.0, {size = 3.0})
	world.fx.bubbles(at, 3)
	queue_redraw()


func targets() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for c: Vector2i in planks:
		out.append(world.room.centre(c))
	return out


func _is_pit(c: Vector2i) -> bool:
	return world.room.value(c) == Room.PIT


func _draw() -> void:
	for c: Vector2i in planks:
		var wobble := Vector2(randf_range(-1, 1), randf_range(-1, 1)).round() if planks[c] >= 0.0 else Vector2.ZERO
		_tile(c, 5, wobble)
	for y in world.room.size.y:
		for x in world.room.size.x:
			var c := Vector2i(x, y)
			if _is_pit(c):
				_draw_pit(c)


func _draw_pit(c: Vector2i) -> void:
	var up := not _is_pit(c + Vector2i.UP)
	var left := not _is_pit(c + Vector2i.LEFT)
	var right := not _is_pit(c + Vector2i.RIGHT)
	if not up:
		_tile(c, 4 if left and right else (2 if left else (3 if right else 0)))
		return
	_tile(c, 1)
	var at := Vector2(c * Room.T)
	if left:
		draw_texture_rect_region(_tex, Rect2(at, Vector2(4, 16)), Rect2(32, 0, 4, 16))
	if right:
		draw_texture_rect_region(_tex, Rect2(at + Vector2(12, 0), Vector2(4, 16)), Rect2(60, 0, 4, 16))


func _tile(c: Vector2i, frame: int, nudge := Vector2.ZERO) -> void:
	draw_texture_rect_region(_tex, Rect2(Vector2(c * Room.T) + nudge, Vector2(16, 16)), Rect2(frame * 16, 0, 16, 16))
