class_name GoldAnchor
extends Feature
## The merman's own anchor, on a chain like the diver's. A line shows where it is about to go. While it is
## stuck in the floor its chain lies there, and an anchor hauled across that chain takes him off his feet.

signal crossed  ## the diver's anchor has caught the chain

const PACE := 470.0
const WIDE := 11.0  ## half the width of what it hits
const HOOK := 0.65  ## swing behind a haul that can take the chain along
const TELL_BACK := 0.45  ## seconds the chain is taut before it comes home
const LINK := 5.0
const TONE := Color(1.5, 1.2, 0.55)  ## the diver's links, gilded

enum { HOME, OUT, STUCK, TAUT, BACK }

var source := ""
var state := HOME
var at := Vector2.ZERO
var grip := Vector2.ZERO  ## the hand at the other end; the boss keeps it up to date
var goal := Vector2.ZERO
var rest := 0.0  ## seconds it stays in the floor
var landed := 0  ## how many times it has hit the diver on this throw
var sprite: Sprite2D
var warning: Fx.Mark
var _iron_was := Vector2.ZERO


static func install(w: World, title: String) -> GoldAnchor:
	var f := GoldAnchor.new()
	f.world = w
	f.land = w.terrain
	f.source = title
	w.terrain.add_child(f)
	w.terrain.parts.append(f)
	f.sprite = Art.sprite("merman_anchor", 16)
	f.sprite.offset = Vector2(0, -5)
	f.sprite.visible = false
	w._actors.add_child(f.sprite)
	return f


func throw(from: Vector2, to: Vector2, seconds: float) -> void:
	state = OUT
	at = from
	grip = from
	goal = to
	rest = seconds
	landed = 0
	_turn(from.direction_to(to).angle())
	Sfx.play(&"throw", 0.0, 0.0, 0.7)


## Wherever it is, it is gone.
func drop() -> void:
	world.fx.cancel(warning)
	if state != HOME:
		world.fx.burst(at, Art.GOLD, 12, 110.0)
	state = HOME
	sprite.visible = false
	queue_redraw()


func remove() -> void:
	drop()
	sprite.queue_free()
	world.terrain.parts.erase(self)
	queue_free()


func hookable() -> bool:
	return state in [STUCK, TAUT]


func tick(dt: float) -> void:
	var iron := world.player.anchor
	var was := at
	match state:
		OUT:
			at = at.move_toward(goal, PACE * dt)
			_strike(was)
			if at.distance_to(goal) < 1.0:
				state = STUCK
				world.shake(3.0)
				Sfx.play(&"thunk", 0.0, 2.0, 0.7)
				world.fx.burst(at, Art.CREAM, 10, 110.0)
				world.fx.ring(at, 22.0, Art.GOLD, 0.25, 3.0)
		STUCK:
			rest -= dt
			if rest <= 0.0:
				state = TAUT
				rest = TELL_BACK
				warning = world.fx.warn_line(at, grip, WIDE * 2.0, TELL_BACK)
				Sfx.play(&"creak", 0.0, -3.0, 1.7)
		TAUT:
			rest -= dt
			if rest <= 0.0:
				state = BACK
				Sfx.play(&"haul", 0.0, 0.0, 0.7)
		BACK:
			at = at.move_toward(grip, PACE * 1.1 * dt)
			_turn(at.direction_to(grip).angle() + PI)
			_strike(was)
			if at.distance_to(grip) < 6.0:
				state = HOME
				Sfx.play(&"catch", 0.0, 0.0, 0.7)
	if hookable() and iron.state == Anchor.RETURNING and iron.swing >= HOOK \
			and Geometry2D.segment_intersects_segment(_iron_was, iron.global_position, grip, at) != null:
		crossed.emit()
	_iron_was = iron.global_position
	sprite.visible = state != HOME
	sprite.position = at
	queue_redraw()


func _turn(angle: float) -> void:
	sprite.frame = posmod(roundi(angle / TAU * 16.0), 16)


func _strike(was: Vector2) -> void:
	world.smash_props(at, WIDE)
	landed += int(world.hurt_player_segment(was, at, WIDE, source))


func _draw() -> void:
	if state == HOME:
		return
	var tex := Art.tex("chain")
	var way := grip.direction_to(at)
	var glow := 0.75 + 0.25 * sin(world.room_time * 12.0) if hookable() else 0.0
	if glow > 0.0:
		draw_line(grip, at, Color(Art.GOLD, 0.35 * glow), 9.0)
	for i in int(grip.distance_to(at) / LINK):
		draw_set_transform((grip + way * (i + 0.5) * LINK).round(), way.angle())
		draw_texture_rect_region(tex, Rect2(-3, -3, 6, 6), Art.cell(tex, i % 2, 2), TONE)
	draw_set_transform(Vector2.ZERO)


# ------------------------------------------------------------------- for the bot
func peril(pos: Vector2) -> float:
	match state:
		OUT:
			return 1.8 if near_segment(pos, at, goal) < WIDE + 9.0 else 0.0
		TAUT, BACK:
			return 1.8 if near_segment(pos, at, grip) < WIDE + 9.0 else 0.0
	return 0.0
