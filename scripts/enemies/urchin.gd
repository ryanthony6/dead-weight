extends Enemy
## Rooted to the spot. Shuts its eye, then fires rings of spines with two gaps in them.
## The second ring follows with the gaps turned a little, so walk with them.

enum { WATCH, SHUT, FIRE }

const COUNT := 18
const GAP := 3  ## spines missing from each gap

var state := WATCH
var timer := 0.0
var volleys := 0
var angle := 0.0
var spin := 1.0


func ready_up() -> void:
	title = "an urchin"
	max_hp = 38.0
	speed = 0.0
	radius = 10.0
	weight = 500.0
	pearls = 2
	timer = randf_range(0.8, 1.8)
	set_sprite("urchin", 6, Vector2(0, -3))


func think(dt: float) -> void:
	timer -= dt
	velocity = Vector2.ZERO
	match state:
		WATCH:
			animate(0, 4, 5.0)
			if timer <= 0.0 and world.may_attack(self):
				state = SHUT
				attacking = true
				timer = 0.7
				volleys = 3 if elite else 2
				spin = [-1.0, 1.0].pick_random()
				angle = to_player().angle() + randf_range(0.25, 0.6) * spin
				squash(0.2)
				Sfx.play(&"inflate", 0.05, -3.0, 0.7)
				warning = world.fx.warn_circle(global_position, 24.0, 0.7)
		SHUT:
			sprite.frame = 4
			if timer <= 0.0:
				_volley()
		FIRE:
			sprite.frame = 5 if timer > 0.2 else 4
			if timer <= 0.0:
				if volleys > 0:
					_volley()
				else:
					state = WATCH
					attacking = false
					timer = randf_range(2.3, 3.1)


func _volley() -> void:
	state = FIRE
	timer = 0.45
	volleys -= 1
	squash(-0.3)
	Sfx.play(&"spine")
	world.hurt_player_circle(global_position, 22.0, title)
	@warning_ignore("integer_division")
	var half := COUNT / 2
	for i in COUNT:
		if i % half < GAP:
			continue
		var dir := Vector2.from_angle(angle + (i - 1) * TAU / COUNT)
		world.bullets.fire(&"spine", global_position + dir * 12.0, dir * 80.0, {source = title, life = 3.0, radius = 3.0})
	angle += 0.28 * spin


func _move(_motion: Vector2) -> void:
	pass  # rooted
