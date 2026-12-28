class_name LooseKeg
extends Cargo
## A powder keg off the floor and on the hook.

const BLAST := 54.0
const DAMAGE := 40.0

var _fuse := -1.0
var sprite: Sprite2D


## Turns the standing keg `p` into one that can be thrown.
static func lift(w: World, p: Prop) -> LooseKeg:
	var k := LooseKeg.new()
	p.lift()
	w.terrain.add_cargo(k, p.position)
	return k


func _init() -> void:
	sprite = Art.sprite("keg", 2)
	sprite.offset = Vector2(0, -4)
	add_child(sprite)


func fling(hand: Vector2) -> void:
	super(hand)
	sprite.frame = 1


func tick(dt: float) -> void:
	super(dt)
	if gone:
		return
	if flying != Vector2.ZERO:
		sprite.rotation += dt * 16.0
	elif hooked:
		sprite.rotation = sin(world.room_time * 14.0) * 0.12
	if _fuse >= 0.0:
		_fuse -= dt
		sprite.modulate = Color(2, 2, 2) if int(_fuse * 24.0) % 2 else Color.WHITE
		if _fuse < 0.0:
			_blow(true, 1.0 * world.terrain.power())


func arrive() -> void:
	_blow(false, fling_power())


func jolt() -> void:
	if _fuse < 0.0 and flying == Vector2.ZERO:
		_fuse = 0.45
		sprite.frame = 1
		world.fx.warn_circle(position, BLAST, 0.45)


func _blow(hurts: bool, k: float) -> void:
	if gone:
		return
	gone = true
	Sfx.play(&"keg")
	world.explode(position, BLAST, DAMAGE * k, hurts, "a powder keg")
