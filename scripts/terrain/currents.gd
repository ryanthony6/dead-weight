extends Feature
## Bands of moving water. They carry everything: you, them, pearls and bullets.

const PULL := 48.0
const WAYS := {"<": Vector2.LEFT, ">": Vector2.RIGHT, "^": Vector2.UP, "w": Vector2.DOWN}

var flow := {}  ## Vector2i -> direction
var _age := 0.0
var _specks: Array[Vector2] = []


func setup(cells: Array[Vector2i]) -> void:
	if cells.is_empty():
		_lay_band()
	for c in cells:
		flow[c] = WAYS[world.room.marks[c]]


## One stream straight across, where the fewest walls are in the way.
func _lay_band() -> void:
	var room := world.room
	var best := 6
	var most := -1
	for y in range(6, room.size.y - 7):
		var n := randi() % 6
		for x in range(1, room.size.x - 1):
			for j in 3:
				n += 1 if room.value(Vector2i(x, y + j)) == 0 else 0
		if n > most:
			most = n
			best = y
	var way: Vector2 = [Vector2.LEFT, Vector2.RIGHT].pick_random()
	for x in range(1, room.size.x - 1):
		for j in 3:
			var c := Vector2i(x, best + j)
			if room.value(c) == 0 and not room.marks.has(c):
				flow[c] = way


func tick(dt: float) -> void:
	_age += dt
	var cells := flow.keys()
	while _specks.size() < mini(60, cells.size() / 3):
		_specks.append(world.room.centre(cells.pick_random()) + Vector2(randf_range(-8, 8), randf_range(-8, 8)))
	for i in _specks.size():
		var way: Vector2 = flow.get(world.room.cell(_specks[i]), Vector2.ZERO)
		if way == Vector2.ZERO or randf() < dt * 0.3:
			_specks[i] = world.room.centre(cells.pick_random()) + Vector2(randf_range(-8, 8), randf_range(-8, 8))
		else:
			_specks[i] += way * (95.0 + float(i % 5) * 18.0) * dt
	queue_redraw()


func push_at(pos: Vector2, _afloat: bool) -> Vector2:
	return flow.get(world.room.cell(pos), Vector2.ZERO) * PULL


func _draw() -> void:
	var t := Art.tex("current")
	var slip := fmod(_age * 74.0, 16.0)
	for c: Vector2i in flow:
		var way: Vector2 = flow[c]
		var at := world.room.centre(c)
		draw_rect(Rect2(at - Vector2(8, 8), Vector2(16, 16)), Color(Art.FOAM, 0.1))
		draw_set_transform(at, way.angle())
		var frame := posmod(c.x + c.y * 3, 4) * 16
		var cut := roundf(slip)
		draw_texture_rect_region(t, Rect2(-8 + cut, -8, 16 - cut, 16), Rect2(frame, 0, 16 - cut, 16), Color(1, 1, 1, 0.85))
		draw_texture_rect_region(t, Rect2(-8, -8, cut, 16), Rect2(frame + 16 - cut, 0, cut, 16), Color(1, 1, 1, 0.85))
		draw_set_transform(Vector2.ZERO)
		for side: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:  # a bright lip where still water starts
			if absf(side.dot(way)) < 0.5 and not flow.has(c + Vector2i(side)):
				var a := at + side * 7.5 - side.orthogonal() * 8.0
				var wave := roundf(sin(_age * 5.0 + (c.x + c.y) * 1.3))
				draw_line(a + side * wave, a + side.orthogonal() * 16.0 + side * wave, Color(Art.MINT, 0.32), 1.0)
	for i in _specks.size():
		var way: Vector2 = flow.get(world.room.cell(_specks[i]), Vector2.ZERO)
		if way != Vector2.ZERO:
			draw_line(_specks[i].round(), (_specks[i] - way * (5.0 + float(i % 4) * 3.0)).round(), Color(Art.MINT, 0.6), 1.0)
