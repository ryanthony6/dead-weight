extends Enemy
## Drifts closer and bursts. Any hit lights the fuse and sends it flying, so bat it into a crowd.

const BLAST := 42.0

var fuse := -1.0
var warned := false


func ready_up() -> void:
	title = "a puffer"
	max_hp = 14.0
	speed = 34.0
	radius = 7.0
	weight = 0.55
	flying = true
	touch = false
	set_sprite("puffer", 6, Vector2(0, -4))


func think(dt: float) -> void:
	if fuse < 0.0:
		var d := path_dir()
		face(d)
		velocity = d * speed + d.orthogonal() * sin(age * 2.5) * 16.0
		sprite.offset.y = -5.0 + sin(age * 4.0) * 1.5
		animate(0, 4, 6.0)
		if to_player().length() < 34.0:
			light(0.75)
		return
	velocity = Vector2.ZERO
	_burn_down(dt)


func light(seconds: float) -> void:
	if fuse < 0.0:
		fuse = seconds
		Sfx.play(&"inflate")


func _burn_down(dt: float) -> void:
	fuse -= dt
	sprite.frame = 5 if fuse < 0.35 else 4
	sprite.offset.y = -4.0
	if fuse < 0.3 and not warned:
		warned = true
		warning = world.fx.warn_circle(global_position, BLAST, 0.3)
	if fuse <= 0.0:
		die(Hit.new(&"blast", 0.0))


func tick(dt: float) -> void:
	if stun > 0.0 and fuse >= 0.0:  # the fuse keeps burning while it tumbles
		_burn_down(dt)
	if not dead:
		super(dt)


func hurt(hit: Hit) -> bool:
	if fuse < 0.0 and not dead and rising <= 0.0 and not warded:
		light(0.6)
	hp = maxf(hp, hit.damage + 1.0)  # it never just dies, it goes off
	return super(hit)


func on_death() -> void:
	Sfx.play(&"burst")
	world.explode(global_position, BLAST, 26.0, true, title)
	world.bullets.ring(&"spine", global_position, 6, 80.0, randf() * TAU, {life = 1.6, source = title})
