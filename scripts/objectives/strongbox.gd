class_name Strongbox
extends Cargo
## Too heavy to throw. Each haul drags it a few steps toward the diver.

const STEP := 36.0

var _slide := Vector2.ZERO
var _go := 0.0
var _settled := false
var _dust := 0.0
var sprite: Sprite2D


func _init() -> void:
	heavy = true
	radius = 11.0
	sprite = Art.sprite("strongbox", 2, false, false)
	sprite.offset = Vector2(0, -6)
	add_child(sprite)


func sliding() -> bool:
	return _go > 0.0


func can_hook() -> bool:
	return not hooked and not _settled and _go <= 0.0


func fling(hand: Vector2) -> void:
	hooked = false
	if _settled:
		return
	_slide = position.direction_to(hand)
	_go = minf(STEP, position.distance_to(hand) + 6.0)
	Sfx.play(&"box_drag")
	world.shake(1.2)


func tick(dt: float) -> void:
	sprite.rotation = 0.0
	if _go > 0.0:
		var step := minf(_go, maxf(36.0, _go * 4.0) * dt)
		_go -= step
		_move(_slide * step)
		sprite.rotation = sin(world.room_time * 40.0) * 0.06
		_dust -= dt
		if _dust <= 0.0:
			_dust = 0.05
			world.fx.burst(position + Vector2(0, 5), Color(Art.CREAM, 0.6), 2, 40.0, {dir = -_slide, spread = 1.4})
		for e in world.enemies_near(position, 11.0):  # it does not stop for anyone
			if e.knock.length() < 40.0:
				e.hurt(Hit.new(&"blast", 8.0 * world.terrain.power(), _slide.rotated(0.8), 170.0, position))


## Slides along whatever it runs into, and never over a pit.
func _move(v: Vector2) -> void:
	for way: Vector2 in [v, Vector2(v.x, 0), Vector2(0, v.y)]:
		if way.length() > 0.05 and world.room.fits(position + way, 9.0):
			position += way if way == v else way.normalized() * v.length()
			return
	_go = 0.0


func settle(at: Vector2) -> void:
	_settled = true
	position = at
	sprite.frame = 1


func _draw() -> void:
	draw_set_transform(Vector2(0, 5), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 14.0, Color(Art.INK, 0.45))
