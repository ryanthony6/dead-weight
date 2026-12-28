extends Enemy
## Stays back and sings a ward around whoever is nearest to her. Nothing hurts them until she
## is dead or gets thrown into a wall. With nobody left to protect she blows curving bubbles.

enum { FLOAT, SING, BLOW }

const RANGE := 170.0

var state := FLOAT
var timer := 1.0
var side := 1.0
var turn := 1.0
var choir: Array[Enemy] = []
var song := Node2D.new()  ## her glow and the threads to whoever she wards, bright even in the dark


func ready_up() -> void:
	title = "a siren"
	max_hp = 24.0
	speed = 44.0
	radius = 8.0
	weight = 0.8
	pearls = 3
	touch = false
	side = [-1.0, 1.0].pick_random()
	song.material = Art.unlit()
	song.draw.connect(_draw_song)
	add_child(song)
	set_sprite("siren", 6, Vector2(0, -12))


func think(dt: float) -> void:
	timer -= dt
	_tidy()
	var d := to_player()
	match state:
		FLOAT:
			attacking = false
			_keep_away(d)
			animate(0, 4, 5.0)
			if timer <= 0.0:
				if not _candidates().is_empty():
					state = SING
					timer = 0.65
					squash(-0.15)
					Sfx.play(&"sing")
				elif choir.is_empty() and d.length() < 220.0 and world.may_attack(self):
					state = BLOW
					attacking = true
					timer = 0.5
					squash(0.2)
					world.fx.bubbles(global_position + Vector2(0, -10), 5)
		SING:
			velocity = Vector2.ZERO
			sprite.frame = 4 + int(age * 8.0) % 2
			if timer <= 0.0:
				_ward_some()
				state = FLOAT
				timer = 2.2
		BLOW:
			velocity = Vector2.ZERO
			sprite.frame = 4
			if timer <= 0.0:
				_blow(d)
				state = FLOAT
				timer = 2.3


func _keep_away(d: Vector2) -> void:
	var dir := d.normalized().orthogonal() * side * 0.6
	if d.length() < 105.0:
		dir -= d.normalized()
	elif d.length() > 165.0:
		dir = path_dir()
	if world.room.solid_at(global_position + dir.normalized() * 16.0):
		side = -side
		dir = (world.room.rect.get_center() - global_position).normalized()
	velocity = velocity.lerp(dir.limit_length(1.0) * speed, 0.08)
	face(d)


func _blow(d: Vector2) -> void:
	sprite.frame = 5
	turn = -turn
	Sfx.play(&"ward_pop", 0.1, -4.0, 0.8)
	for i in 4:
		var dir := d.normalized().rotated((i - 1.5) * 0.42 - turn * 0.5)
		world.bullets.fire(&"pearl", global_position + dir * 8.0 + Vector2(0, -6), dir * 74.0,
			{turn = turn * 0.45, source = title, life = 4.0})


func _candidates() -> Array[Enemy]:
	var out: Array[Enemy] = []
	if choir.size() >= (3 if elite else 2):
		return out
	for e in world.enemies:
		if e != self and not e.warded and not e.boss and e.kind != &"siren" and e.rising <= 0.0 \
				and e.global_position.distance_to(global_position) < RANGE - 20.0:
			out.append(e)
	out.sort_custom(func(a: Enemy, b: Enemy) -> bool:
		return a.global_position.distance_squared_to(global_position) < b.global_position.distance_squared_to(global_position))
	return out


func _ward_some() -> void:
	for e in _candidates():
		if choir.size() >= (3 if elite else 2):
			break
		e.warded = true
		choir.append(e)
		world.fx.ring(e.global_position, 20.0, Art.MINT, 0.3)


## Lets go of the dead, the ones that wandered off, and everyone when she gets smacked.
func _tidy() -> void:
	for i in range(choir.size() - 1, -1, -1):
		var e: Variant = choir[i]
		if not is_instance_valid(e) or e.dead:
			choir.remove_at(i)
		elif e.global_position.distance_to(global_position) > RANGE:
			_release(i)


func _release(i: int) -> void:
	var e: Variant = choir[i]
	choir.remove_at(i)
	if is_instance_valid(e) and not e.dead:
		e.warded = false
		world.fx.burst(e.global_position + Vector2(0, -5), Art.MINT, 10, 80.0)


func _release_all() -> void:
	if not choir.is_empty():
		Sfx.play(&"ward_pop")
	while not choir.is_empty():
		_release(choir.size() - 1)


func _smack(at: Vector2) -> void:
	_release_all()
	timer = 2.5
	super(at)


func on_death() -> void:
	_release_all()


func tick(dt: float) -> void:
	super(dt)
	song.queue_redraw()


func _draw_song() -> void:
	song.draw_texture_rect(Art.tex("glow"), Rect2(-28, -40, 56, 56), false, Color(Art.CORAL, 0.3 if state == FLOAT else 0.55))
	for e: Variant in choir:
		if not is_instance_valid(e) or e.dead:
			continue
		var from := Vector2(0, -8)
		var to: Vector2 = e.global_position - global_position + Vector2(0, -5)
		var across := (to - from).orthogonal().normalized()
		var pts := PackedVector2Array()
		for i in 17:
			var k := i / 16.0
			pts.append(from.lerp(to, k) + across * sin(k * 14.0 - age * 9.0) * 3.0 * sin(k * PI))
		song.draw_polyline(pts, Color(Art.MINT, 0.55 + 0.2 * sin(age * 6.0)), 1.0)
