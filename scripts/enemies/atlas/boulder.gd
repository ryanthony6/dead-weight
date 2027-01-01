class_name AtlasBoulder
extends Node2D
## A drum of a broken column that he flicks across the floor along a marked way. It breaks on a wall, or on one of the raised columns.

const SIZE := 13.0
const PACE := 270.0

var world: World
var title := ""
var path: RollPath
var columns: AtlasColumns
var chips := 6
var rolling := false
var gone := false
var _turn := 0.0
var _rumble := 0.0


static func ready_at(w: World, from: Vector2, to: Vector2, bounces: int, posts: AtlasColumns, killer: String) -> AtlasBoulder:
	var b := AtlasBoulder.new()
	b.world = w
	b.title = killer
	b.columns = posts
	b.position = from
	b.path = RollPath.lay(w, from, from.direction_to(to), bounces, SIZE)
	b.path.wide = SIZE * 2.0 + 2.0
	w._actors.add_child(b)
	return b


func let_go() -> void:
	rolling = true
	path.fill = 1.0


func tick(dt: float) -> void:
	queue_redraw()
	if not rolling:
		return
	var before := position
	if path.advance(PACE * dt):
		world.shake(2.0)
		Sfx.play(&"thunk", 0.05, -2.0, 0.6)
		world.fx.burst(path.here, Art.CREAM, 8, 110.0)
	position = path.here
	_turn += PACE * dt / SIZE * (1.0 if position.x >= before.x else -1.0)
	_rumble -= dt
	if _rumble <= 0.0:
		_rumble = 0.8
		Sfx.play(&"ball_roll", 0.0, -8.0, 1.3)
	world.hurt_player_segment(before, position, SIZE - 3.0, title)
	if path.done() or columns.met(before, position, SIZE):
		shatter(chips)


func shatter(count: int) -> void:
	if gone:
		return
	gone = true
	world.shake(2.5)
	world.fx.ring(position, 24.0, Art.CREAM, 0.25, 3.0)
	world.fx.burst(position, Art.SILVER, 18, 150.0, {size = 3.0})
	Sfx.play(&"plank_break", 0.05, -2.0, 0.8)
	if count > 0:
		world.bullets.ring(&"shot", position, count, 78.0, randf() * TAU, {source = title, life = 3.0, radius = 3.0})
	path.finish()
	queue_free()


func _draw() -> void:
	draw_set_transform(Vector2(0, 5), 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 14.0, Color(Art.INK, 0.4))
	draw_set_transform(Vector2.ZERO)
	var t := Art.tex("atlas_boulder")
	draw_texture_rect_region(t, Rect2(-18, -26, 36, 36), Art.cell(t, posmod(int(_turn / TAU * 8.0), 8), 8))
