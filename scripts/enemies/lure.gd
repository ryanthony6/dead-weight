class_name Lure
extends Enemy
## A light in the dark. The true one hangs from the Lantern's rod and swings; a false one only bobs.

const LIFT := 10.0  ## how high it hangs over the spot it marks

var fish: Lantern
var honest := false
var lit := true
var slot := 0.0  ## where round the diver it likes to be
var still := false
var held := false  ## its place is chosen for it, during a mirage
var _lamp: PointLight2D


func ready_up() -> void:
	title = "the Lantern"
	max_hp = 1.0
	radius = 9.0
	weight = 5000.0
	touch = false
	flying = true
	pearls = 0
	collision_mask = 0
	set_sprite("lantern_lure", 3, Vector2(0, -LIFT))
	sprite.material = Art.unlit()  # bright in the dark


func begin(of: Lantern, is_true: bool, where: float) -> void:
	fish = of
	honest = is_true
	slot = where
	sprite.frame = 0 if honest else 1
	_lamp = world._add_light(self, Color("f8c450") if honest else Color("d8e08a"), 0.85, 0.62)
	Sfx.play(&"lure_on", 0.0, 0.0 if honest else -5.0)


func set_lit(on: bool) -> void:
	lit = on
	gone = not on
	visible = on
	_lamp.enabled = on


func think(dt: float) -> void:
	if not lit or held or (honest and fish.steers()):
		return
	if not still:  # keeps turning slowly round the diver
		slot += dt * (0.55 if honest else -0.4) * fish.tempo()
		var far := 1.75 if honest and fish.wary > 0.0 else 1.0
		var want := world.player.global_position + Vector2.from_angle(slot) * Vector2(98.0, 80.0) * far
		global_position = fish.inside(global_position.move_toward(want, 66.0 * fish.tempo() * dt))


## The true one swings on its string, the false ones go up and down.
func _paint() -> void:
	sprite.rotation = 0.0
	sprite.modulate.a = 0.55 if honest and fish.wary > 0.0 else 1.0  # dim while it can't be put out
	var calm := 0.15 if still else 1.0
	if honest:
		sprite.offset = Vector2(sin(age * 3.6) * 6.0 * calm, -LIFT + absf(sin(age * 3.6)) * -1.5)
		sprite.rotation = sin(age * 3.6) * 0.3 * calm
	else:
		sprite.offset = Vector2(0, -LIFT + sin(age * 3.0) * 4.0)
	queue_redraw()


func hurt(hit: Hit) -> bool:
	if dead or gone or not lit or hit.kind in [&"burn", &"chain", &"bolt"]:
		return false
	var weak: bool = hit.kind in [&"throw", &"haul"] and world.player.anchor.swing < 0.72
	if weak or not fish.off_guard():  # only nudged, or the jaws are already round it
		slot += 0.5
		world.fx.burst(global_position + Vector2(0, -LIFT), Art.GOLD, 3, 60.0)
		return true
	fish.lure_hit(self)
	return true


func snuff() -> void:
	if dead:
		return
	dead = true
	world.enemies.erase(self)
	queue_free()


func die(_hit: Hit) -> void:
	snuff()


func _move(_motion: Vector2) -> void:
	pass


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))  # the pool of light on the floor
	draw_circle(Vector2.ZERO, 20.0, Color(Art.GOLD, 0.13))
	draw_circle(Vector2.ZERO, 9.0, Color(Art.GOLD, 0.16))
	draw_set_transform(Vector2.ZERO)
	var r := 30.0 + sin(age * 5.0) * 2.0
	var at := sprite.offset
	draw_texture_rect(Art.tex("glow"), Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(Art.GOLD if honest else Color("d8e08a"), 0.5))
