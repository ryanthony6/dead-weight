extends Feature
## Tethered sea mines. Another one floats up after a while.

const AGAIN := 9.0

var moorings := []  ## {pos, mine, wait}


func setup(cells: Array[Vector2i]) -> void:
	if cells.is_empty():
		cells = land.open_spots(5, 80.0)
	for c in cells:
		var m := {pos = world.room.centre(c), mine = null, wait = 0.0}
		moorings.append(m)
		_float_up(m)


func _float_up(m: Dictionary) -> void:
	var mine := Mine.new()
	mine.home = m.pos
	land.add_cargo(mine, m.pos)
	m.mine = mine


func tick(dt: float) -> void:
	for m: Dictionary in moorings:
		if is_instance_valid(m.mine) and not (m.mine as Mine).gone:
			m.wait = AGAIN
			continue
		m.wait -= dt
		if m.wait < 0.7 and randf() < dt * 14.0:
			world.fx.bubbles(m.pos, 1)
		if m.wait <= 0.0 and world.player.global_position.distance_to(m.pos) > 50.0:
			_float_up(m)
	queue_redraw()


func crowded(pos: Vector2) -> bool:
	return moorings.any(func(m: Dictionary) -> bool: return pos.distance_to(m.pos) < 46.0)


func targets() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for m: Dictionary in moorings:
		if is_instance_valid(m.mine) and (m.mine as Mine).can_hook():
			out.append((m.mine as Mine).position)
	return out


func _draw() -> void:
	for m: Dictionary in moorings:
		var at: Vector2 = m.pos
		draw_rect(Rect2(at + Vector2(-3, 6), Vector2(6, 3)), Art.INK)
		draw_rect(Rect2(at + Vector2(-2, 6), Vector2(4, 1)), Color("62738f"))
