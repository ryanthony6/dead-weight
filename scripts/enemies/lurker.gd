extends Enemy
## All you see is the light it carries. It creeps up, flares the lure, bites once and is
## winded afterwards. Hitting the thing behind the light works just as well as waiting.

enum { CREEP, WIND, BITE, TIRED }

var state := CREEP
var timer := 0.0
var shown := 0.0  ## seconds the body stays visible
var flare := 0.0
var aim := Vector2.RIGHT
var lure: Node2D


func ready_up() -> void:
	title = "a lurker"
	max_hp = 42.0
	speed = 36.0
	radius = 10.0
	weight = 1.6
	pearls = 3
	timer = 0.8
	set_sprite("lurker", 6, Vector2(0, -7))
	lure = Node2D.new()
	lure.material = Art.unlit()
	lure.draw.connect(_draw_lure)
	add_child(lure)


func think(dt: float) -> void:
	timer -= dt
	var d := to_player()
	match state:
		CREEP:
			attacking = false
			velocity = path_dir() * speed + d.normalized().orthogonal() * sin(age * 1.7) * 18.0
			face(d)
			animate(0, 4, 4.0)
			if timer <= 0.0 and d.length() < 72.0 and world.may_attack(self) \
					and world.room.line_clear(global_position, world.player.global_position):
				state = WIND
				attacking = true
				timer = 0.5
				aim = d.normalized()
				squash(0.25)
				Sfx.play(&"sing", 0.05, -8.0, 0.55)
				warning = world.fx.warn_line(global_position, global_position + aim * 88.0, 18.0, 0.5)
		WIND:
			velocity = -aim * 16.0
			shown = 0.4
			flare = 1.0
			sprite.frame = 4
			if timer <= 0.0:
				state = BITE
				timer = 0.24
				sprite.frame = 5
				Sfx.play(&"bite", 0.05, 0.0, 0.8)
		BITE:
			velocity = aim * 350.0
			shown = 0.4
			world.hurt_player_segment(global_position, global_position + aim * 10.0, 9.0, title)
			if timer <= 0.0:
				state = TIRED
				timer = 1.3
				world.shake(1.0)
		TIRED:
			velocity = Vector2.ZERO
			shown = 0.4
			attacking = false
			animate(0, 2, 2.5)
			if timer <= 0.0:
				state = CREEP
				timer = randf_range(0.8, 1.6)


func hurt(hit: Hit) -> bool:
	shown = maxf(shown, 0.9)
	return super(hit)


func tick(dt: float) -> void:
	super(dt)
	if dead:
		return
	shown = maxf(0.0, shown - dt)
	flare = move_toward(flare, 0.0, dt * 2.0)
	touch = state != TIRED
	sprite.modulate.a = move_toward(sprite.modulate.a, 1.0 if shown > 0.0 or elite else 0.1, dt * (8.0 if shown > 0.0 else 1.4))
	var bob := sin(int(age * 4.0) % 4 / 4.0 * TAU)
	lure.position = Vector2(-13.0 if sprite.flip_h else 13.0, -17.0 + bob)
	lure.queue_redraw()
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2(0, 5), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, radius * 1.1, Color(Art.INK, 0.4 * sprite.modulate.a))


func _draw_lure() -> void:
	var r := 15.0 + sin(age * 5.0) * 2.0 + flare * 16.0
	lure.draw_texture_rect(Art.tex("glow"), Rect2(-r, -r, r * 2.0, r * 2.0), false, Color(Art.GOLD, 0.55 + 0.4 * flare))
	lure.draw_circle(Vector2.ZERO, 2.5 + flare, Color("fdeea0"))
