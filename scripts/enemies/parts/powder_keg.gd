class_name PowderKeg
extends Cargo
## One of the Bosun's lit kegs. It comes over in an arc, lands where it is marked and burns down. Hooked
## and hauled it flies past the diver, and leans toward him if he is about that way.

const BLAST := 52.0
const DAMAGE := 34.0  ## to whoever is near
const BLOW := 60.0  ## to the Bosun, on top of that, when he gets it back
const HELD := 0.3  ## how fast the fuse burns while it is on the hook
const LEAN := 0.95  ## how far off his line it may be and still find him
const BEND := 5.5  ## radians a second

var master: Boss
var to := Vector2.ZERO
var air := 0.0  ## seconds until it lands
var time := 0.9
var burn := 2.6
var fuse := 2.6
var way_out := 0.0  ## how far it has flown since the haul
var past := INF  ## how far that is when it passes the diver
var from := Vector2.ZERO
var sprite: Sprite2D
var mark := Node2D.new()
var spark := 0.0


static func lob(w: World, who: Boss, at: Vector2, flight: float, burns: float) -> PowderKeg:
	var k := PowderKeg.new()
	k.master = who
	k.from = who.global_position
	k.to = at
	k.air = flight
	k.time = flight
	k.burn = burns
	k.fuse = burns
	w.terrain.add_cargo(k, who.global_position)
	w.fx.floor_layer.add_child(k.mark)
	return k


func _init() -> void:
	radius = 12.0
	sprite = Art.sprite("keg", 2)
	sprite.offset = Vector2(0, -4)
	sprite.frame = 1
	add_child(sprite)
	mark.draw.connect(_draw_mark)


func can_hook() -> bool:
	return super() and air <= 0.0


func fling(hand: Vector2) -> void:
	past = global_position.distance_to(hand)
	way_out = 0.0
	super(hand)


func tick(dt: float) -> void:
	if gone:
		return
	mark.queue_redraw()
	queue_redraw()
	if air > 0.0:
		air -= dt
		var k := clampf(1.0 - air / time, 0.0, 1.0)
		position = from.lerp(to, k)
		sprite.position.y = -78.0 * sin(k * PI) - 20.0 * (1.0 - k)
		sprite.rotation += dt * 9.0
		if air <= 0.0:
			sprite.position.y = 0.0
			sprite.rotation = 0.0
			world.shake(1.2)
			world.fx.burst(position, Art.CREAM, 7, 80.0)
			Sfx.play(&"thunk", 0.08, -3.0, 0.8)
			Sfx.play(&"fuse", 0.0)
		return
	if flying != Vector2.ZERO:
		way_out += SPEED * dt
		_lean(dt)
		sprite.rotation += dt * 17.0
		world.fx.burst(position + Vector2(0, -4), Art.ORANGE, 2, 40.0, {life = 0.35})
	super(dt)
	if gone:
		return
	if flying == Vector2.ZERO:
		fuse -= dt * (HELD if hooked else 1.0)
		spark -= dt
		if spark <= 0.0:
			spark = 0.05
			world.fx.burst(position + Vector2(3, -17), Art.GOLD, 1, 45.0, {rise = 70.0, life = 0.3})
		sprite.rotation = sin(world.room_time * 14.0) * 0.12 if hooked else 0.0
		sprite.modulate = Color(2, 2, 2) if fuse < 1.0 and int(fuse * 16.0) % 2 else Color.WHITE
		if fuse <= 0.0:
			_blow(true, 1.0)


## Once it is past the diver it turns to him, if he is anywhere near that way.
func _lean(dt: float) -> void:
	if way_out < past or not is_instance_valid(master) or master.dying >= 0.0:
		return
	var want := position.direction_to(master.global_position)
	var off := flying.angle_to(want)
	if absf(off) > LEAN:
		return
	flying = flying.rotated(clampf(off, -BEND * dt, BEND * dt))
	_left = maxf(_left, position.distance_to(master.global_position) + 10.0)


func arrive() -> void:
	_blow(false, fling_power())


## Another blast sets it off early; its circle is on the floor already.
func jolt() -> void:
	if air <= 0.0 and flying == Vector2.ZERO:
		fuse = minf(fuse, 0.3)


func _blow(hurts: bool, k: float) -> void:
	if gone:
		return
	finish()
	Sfx.play(&"keg")
	var at := position
	var hits_him: bool = is_instance_valid(master) and master.dying < 0.0 \
			and at.distance_to(master.global_position) < BLAST * 0.7 + master.radius
	world.explode(at, BLAST, DAMAGE * k * (1.0 if not hurts else world.terrain.power()), hurts, "a powder keg")
	if hits_him and master.dying < 0.0:
		master.call(&"blown_up", at, BLOW * (k if not hurts else world.terrain.power()))


## Gone without a bang.
func finish() -> void:
	gone = true
	if is_instance_valid(mark):
		mark.queue_free()


## Fizzles when he falls or the phase turns.
func snuff() -> void:
	if not gone:
		world.fx.burst(position, Art.SILVER, 8, 50.0, {rise = 40.0})
		finish()


func _exit_tree() -> void:
	if is_instance_valid(mark):
		mark.queue_free()


func _draw_mark() -> void:
	if flying != Vector2.ZERO:
		return
	if air > 0.0:
		mark.draw_arc(to, 13.0, 0, TAU, 24, Color(Art.RED, 0.9), 1.0)
		mark.draw_circle(to, 13.0 * (1.0 - air / time), Color(Art.RED, 0.35))
		mark.draw_arc(to, BLAST, 0, TAU, 40, Color(Art.RED, 0.35), 1.0)
		return
	var k := 1.0 - fuse / burn
	mark.draw_circle(position, BLAST, Color(Art.RED, 0.12))
	mark.draw_circle(position, BLAST * k, Color(Art.RED, 0.24))
	mark.draw_arc(position, BLAST, 0, TAU, 40, Color(Art.RED, 0.85), 1.0)
	if not hooked:  # brackets round it: something to hook
		var r := 13.0 + 2.0 * sin(world.room_time * 7.0)
		for i in 4:
			var a := i * TAU / 4.0 + PI / 4.0
			mark.draw_arc(position + Vector2(0, -4), r, a - 0.35, a + 0.35, 6, Art.GOLD, 2.0)


func _draw() -> void:
	draw_set_transform(Vector2(0, 6), 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, 8.0, Color(Art.INK, 0.45))
