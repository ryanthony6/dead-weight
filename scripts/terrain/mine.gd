class_name Mine
extends Cargo
## Beeps when anything comes close, then goes off. Hooking it stops the clock.

const NEAR := 25.0
const FUSE := 0.8
const BLAST := 48.0
const DAMAGE := 44.0

var home: Vector2
var _fuse := -1.0
var _beep := 0.0
var _age := randf() * 5.0
var _born := 0.0
var _mark: Fx.Mark
var sprite: Sprite2D
var glow: Sprite2D


func _init() -> void:
	radius = 9.0
	sprite = Art.sprite("mine", 3, false, false)
	add_child(sprite)
	glow = Sprite2D.new()
	glow.texture = Art.tex("glow")
	glow.material = Art.unlit(true)
	glow.scale = Vector2(0.9, 0.9)
	add_child(glow)


func can_hook() -> bool:
	return super() and _born > 0.5


func tick(dt: float) -> void:
	_age += dt
	_born += dt
	super(dt)
	if gone:
		return
	sprite.position.y = -9.0 + roundf(sin(_age * 2.2) * 1.6)
	sprite.scale = Vector2.ONE * minf(1.0, _born * 2.0)
	glow.position = sprite.position
	glow.modulate = Color(Art.RED, 0.16 + 0.1 * sin(_age * 3.0))
	queue_redraw()
	if hooked or flying != Vector2.ZERO:
		sprite.frame = 2
		sprite.rotation += dt * (14.0 if flying != Vector2.ZERO else 0.0)
		_calm()
		return
	if _fuse >= 0.0:
		_count(dt)
	elif _born > 0.6:
		sprite.frame = 0
		if position.distance_to(world.player.global_position) < NEAR or _brushed():
			_fuse = FUSE
			_beep = 0.0
			_mark = world.fx.warn_circle(position, BLAST, FUSE)


## Enemies only set it off by walking right into it.
func _brushed() -> bool:
	for e in world.enemies_near(position, 5.0):
		if e.stun > 0.0 or e.knock.length() > 40.0 or not e.flying:
			return true
	return false


func _calm() -> void:
	if _fuse >= 0.0:
		_fuse = -1.0
		world.fx.cancel(_mark)


func _count(dt: float) -> void:
	_fuse -= dt
	_beep -= dt
	if _beep <= 0.0:
		_beep = 0.16
		Sfx.play(&"mine_beep", 0.0, -2.0, 1.0 + (FUSE - _fuse) * 0.6)
	var on := int(_fuse * 14.0) % 2 == 0
	sprite.frame = 1 if on else 0
	glow.modulate = Color(Art.RED, 0.9 if on else 0.3)
	if _fuse < 0.0:
		blow(true, world.terrain.power())


func arrive() -> void:
	blow(false, fling_power())


func jolt() -> void:
	if not gone and _born > 0.3:
		gone = true  # so a chain of mines can't ring forever
		world.fx.cancel(_mark)
		world.later(0.07, Mine.bang.bind(world, position, false, world.terrain.power()))


func blow(hurts: bool, strength: float) -> void:
	if not gone:
		gone = true
		world.fx.cancel(_mark)
		Mine.bang(world, position, hurts, strength)


## Static, because the mine itself may be freed by the time a chain reaches it.
static func bang(w: World, at: Vector2, hurts: bool, strength: float) -> void:
	Sfx.play(&"keg", 0.06, 0.0, 0.9)
	w.explode(at, BLAST, DAMAGE * strength, hurts, "a sea mine")
	w.fx.bubbles(at, 14)


func _draw() -> void:
	draw_set_transform(Vector2(0, 6), 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, 9.0, Color(Art.INK, 0.4))
	draw_set_transform(Vector2.ZERO)
	if not hooked and flying == Vector2.ZERO:  # its tether
		for i in 3:
			draw_rect(Rect2(0, float(i) * 3.0 - 1.0, 1, 2), Color("62738f"))
