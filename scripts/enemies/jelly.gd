extends Enemy
## Swims in slow pushes, straight over walls. Pulls itself tight, then lets go: a shock if you're
## close, a ring of sparks if you're not. Hitting it while it's tight knocks the charge out of it.

enum { DRIFT, TIGHT, SPENT }

const SHOCK := 44.0

var state := DRIFT
var timer := 0.0
var push := 0.0
var close := false


func ready_up() -> void:
	title = "a jellyfish"
	max_hp = 26.0
	speed = 62.0
	radius = 9.0
	weight = 0.8
	flying = true
	touch = false
	pearls = 2
	timer = randf_range(1.0, 2.2)
	collision_mask = 0
	set_sprite("jelly", 6, Vector2(0, -12))


func think(dt: float) -> void:
	timer -= dt
	var d := to_player()
	match state:
		DRIFT:
			attacking = false
			push -= dt
			if push <= 0.0:
				push = 0.95
				squash(-0.18)
				var want := d.normalized() if d.length() > 56.0 else d.normalized().orthogonal()
				velocity = want * speed
			velocity = velocity.move_toward(Vector2.ZERO, speed * 0.85 * dt)
			animate(0, 4, 5.0)
			if timer <= 0.0 and not world.room.solid_at(global_position) and world.may_attack(self):
				state = TIGHT
				attacking = true
				close = d.length() < 74.0
				timer = 0.7 if close else 0.55
				Sfx.play(&"inflate", 0.1, -4.0, 1.4)
				if close:
					warning = world.fx.warn_circle(global_position, SHOCK, timer)
		TIGHT:
			velocity = Vector2.ZERO
			sprite.frame = 4
			sprite.offset.x = sin(age * 60.0) * 0.8
			if timer <= 0.0:
				_let_go()
		SPENT:
			velocity = velocity.move_toward(Vector2.ZERO, 60.0 * dt)
			if timer < 0.45:
				animate(0, 4, 3.0)
			if timer <= 0.0:
				state = DRIFT
				timer = randf_range(1.6, 2.6)


func _let_go() -> void:
	state = SPENT
	timer = 0.8
	attacking = false
	sprite.frame = 5
	sprite.offset.x = 0.0
	squash(0.4)
	Sfx.play(&"zap")
	if close:
		world.fx.ring(global_position, SHOCK, Color("fdeea0"), 0.25, 3.0)
		for i in 5:
			world.fx.bolt(global_position + Vector2(0, -6),
				global_position + Vector2.from_angle(randf() * TAU) * SHOCK * 0.9, Color("fdeea0"))
		world.hurt_player_circle(global_position, SHOCK, title)
	else:
		world.fx.ring(global_position, 18.0, Color("fdeea0"), 0.2)
		world.bullets.ring(&"spark", global_position, 8, 72.0, to_player().angle() + TAU / 16.0, {source = title, life = 3.0})


func hurt(hit: Hit) -> bool:
	var was_tight := state == TIGHT
	if not super(hit):
		return false
	if was_tight and not dead and hit.push > 0.0:
		state = DRIFT
		attacking = false
		sprite.offset.x = 0.0
		timer = 1.6
		world.fx.burst(global_position, Color("fdeea0"), 8, 60.0)
	return true


## Floats over anything inside the room, but the outer walls still hurt.
func _move(motion: Vector2) -> void:
	var inside := world.room.rect.grow(-radius)
	var to := global_position + motion
	global_position = to.clamp(inside.position, inside.end)
	if to != global_position and knock.length() > SMACK_SPEED and not _smacked:
		_smack(global_position + (to - global_position).normalized() * radius)
