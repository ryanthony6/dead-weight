class_name BellyWave
extends Feature
## What runs out over the floor when the merman lands on his belly: a ring with two gaps in it, opposite each
## other. The lanes the gaps will take are lit before he comes down.

const PACE := 185.0
const FAR := 235.0
const START := 40.0
const THICK := 6.0
const HALF := 0.46  ## half of a gap, in radians
const SAFE := Color("12805c")  ## dark enough to stand out on white stone

var source := ""
var at := Vector2.ZERO
var gap := 0.0  ## where one of the two is
var r := -1.0  ## how far the ring has come, below 0 while there is none
var shown := 0.0  ## how clearly the lanes are lit
var marked := false
var _hit := false


static func install(w: World, title: String) -> BellyWave:
	var f := BellyWave.new()
	f.world = w
	f.land = w.terrain
	f.source = title
	f.material = Art.unlit()
	w.terrain.add_child(f)
	w.terrain.parts.append(f)
	return f


## Shows where the way out will be: a few steps to one side of `toward`, on floor they can get to. With a wall
## on both sides it is right where they stand.
func mark(where: Vector2, toward: Vector2) -> void:
	at = where
	marked = true
	r = -1.0
	var side := 1.0 if randf() < 0.5 else -1.0
	var off := randf_range(0.5, 1.0)
	for turn: float in [off * side, -off * side, 0.25 * side, -0.25 * side]:
		gap = where.angle_to_point(toward) + turn
		if way_out() != Vector2.INF and world.room.line_clear(toward, way_out()):
			return


## Where to stand in the nearer gap, or INF when there is no floor in it.
func way_out() -> Vector2:
	for far: float in [92.0, 76.0, 62.0]:
		var spot := at + Vector2.from_angle(gap) * far
		if world.room.fits(spot, 6.0):
			return spot
	return Vector2.INF


func burst() -> void:
	r = START
	_hit = false


func clear() -> void:
	marked = false
	r = -1.0
	shown = 0.0
	queue_redraw()


func remove() -> void:
	world.terrain.parts.erase(self)
	queue_free()


func in_gap(pos: Vector2, spare := 0.0) -> bool:
	var a := angle_difference(gap, (pos - at).angle())
	return absf(a) < HALF - spare or absf(absf(a) - PI) < HALF - spare


func tick(dt: float) -> void:
	shown = move_toward(shown, 1.0 if marked else 0.0, dt * 5.0)
	if r >= 0.0:
		r += PACE * dt
		var p := world.player.global_position
		if not _hit and absf(p.distance_to(at) - r) < THICK and not in_gap(p):
			_hit = world.hurt_player_circle(p, 4.0, source)
		if r > FAR:
			r = -1.0
			marked = false
	queue_redraw()


func _draw() -> void:
	if shown <= 0.0:
		return
	var faint := 1.0 - smoothstep(FAR * 0.7, FAR, r)
	for g: float in [gap, gap + PI]:
		var inner := PackedVector2Array()
		var outer := PackedVector2Array()
		for i in 9:
			var way := Vector2.from_angle(g + (i / 4.0 - 1.0) * HALF)
			inner.append(at + way * START)
			outer.append(at + way * FAR * 0.8)
		outer.reverse()
		draw_colored_polygon(inner + outer, Color(SAFE, 0.4 * shown * faint))
		for side: float in [-HALF, HALF]:
			var way := Vector2.from_angle(g + side)
			draw_line(at + way * START, at + way * FAR * 0.8, Color(SAFE, 0.9 * shown * faint), 4.0)
			draw_line(at + way * START, at + way * FAR * 0.8, Color(Art.MINT, shown * faint), 2.0)
		if r >= 0.0:  # the half of the ring that follows this gap
			for w: Array in [[13.0, Color(Art.CORAL, 0.4 * faint)], [3.0, Color(Art.CREAM, 0.95 * faint)]]:
				draw_arc(at, r, g + HALF, g + PI - HALF, 40, w[1], w[0])


# ------------------------------------------------------------------- for the bot
func peril(pos: Vector2) -> float:
	if not marked or in_gap(pos, 0.08):
		return 0.0
	var d := pos.distance_to(at)
	if d > FAR or (r >= 0.0 and d < r - THICK - 4.0):
		return 0.0
	return 1.8 if r >= 0.0 and d - r < PACE * 0.3 else 0.7
