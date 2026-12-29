class_name Strongbox
extends Cargo
## Too heavy to throw. Each haul drags it a few steps toward the diver.

const STEP := 36.0
const GIRTH := 9.0  ## how close to a block it can get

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


## Slides along whatever it runs into and round its corners, and never over a pit.
func _move(v: Vector2) -> void:
	var to := position + v
	var c := world.room.cell(position)
	for turn in 2:  # the second one is for a push that ends in the next block
		for d: Vector2i in Room.DIRS:
			if world.room.value(c + d) == 0:
				continue
			var corner := Vector2((c + d) * Room.T)
			var off := to - to.clamp(corner, corner + Vector2(Room.T, Room.T))
			if off.length() < GIRTH:
				to += off.normalized() * (GIRTH - off.length())
	if world.room.solid_at(to):
		_go = 0.0
	else:
		position = to


func settle(at: Vector2) -> void:
	_settled = true
	position = at
	sprite.frame = 1


func _draw() -> void:
	draw_set_transform(Vector2(0, 5), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 14.0, Color(Art.INK, 0.45))
