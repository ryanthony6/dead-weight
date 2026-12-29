extends Enemy
## One of the Lantern's little admirers. It clings on and weighs the diver down until a roll or a zip
## shakes it off. It does no harm by itself.

var held := false
var spot := Vector2.ZERO  ## where on the diver it hangs
var held_for := 0.0


func ready_up() -> void:
	title = "a suitor"
	max_hp = 3.0
	radius = 6.0
	speed = 78.0
	weight = 0.5
	touch = false
	flying = true
	pearls = 0
	set_sprite("suitor", 4, Vector2(0, -5))


func think(dt: float) -> void:
	var p := world.player
	var d := to_player()
	if not held:
		velocity = (d.normalized() + d.normalized().orthogonal() * sin(age * 5.0) * 0.6) * speed
		face(d)
		animate(0, 2, 8.0)
		if d.length() < 9.0 and p.state == Player.NORMAL:
			held = true
			spot = Vector2(randf_range(-7, 7), randf_range(-10, 1))
			Sfx.play(&"latch", 0.1)
			if randf() < 0.3:
				world.fx.text(p.global_position + Vector2(0, -24), "Get off!", Art.CREAM)
		return
	velocity = Vector2.ZERO
	held_for += dt
	global_position = p.global_position + spot
	sprite.frame = 2 + int(age * 6.0) % 2
	p.burden += 1
	if p.state in [Player.ROLL, Player.ZIP] or held_for > 9.0:
		world.fx.burst(global_position, Art.CREAM, 6, 120.0)
		die(Hit.new(&"slam", 0.0, Vector2.from_angle(randf() * TAU)))
