extends Enemy
## Swims under the floor where nothing can touch it, comes up in line with you and lunges.
## Step off the line, then hit it while it lies there getting its breath.

enum { UNDER, PEEK, LUNGE, TIRED, DIVE }

const REACH := 175.0
const SEGMENTS := 10
const SPACING := 7.0

var state := UNDER
var timer := 0.0
var aim := Vector2.RIGHT
var goal := Vector2.ZERO
var hole := Vector2.ZERO
var left := 0.0  ## distance still to lunge
var bubble := 0.0
var sunk := 0.0  ## how far the body has slid back underground
var trail: Array[Vector2] = []  ## head positions, newest first, one per pixel or so


func ready_up() -> void:
	title = "an eel"
	max_hp = 32.0
	speed = 105.0
	radius = 9.0
	weight = 1.6
	touch = false
	pearls = 2
	set_sprite("eel_head", 2, Vector2(3, 0))
	_go_under()


func think(dt: float) -> void:
	timer -= dt
	match state:
		UNDER:
			velocity = (goal - global_position).limit_length(1.0) * speed
			bubble -= dt
			if bubble <= 0.0:
				bubble = 0.09
				world.fx.bubbles(global_position, 1)
			if global_position.distance_to(goal) < 5.0 or timer <= 0.0:
				_try_surface()
		PEEK:
			velocity = Vector2.ZERO
			sprite.frame = 1 if timer < 0.25 else 0
			sprite.offset.x = 3.0 - (0.7 - timer) * 7.0
			if timer <= 0.0:
				state = LUNGE
				sprite.offset.x = 3.0
				Sfx.play(&"bite")
				world.fx.burst(hole, Art.FOAM, 10, 120.0, {dir = aim, spread = 1.4})
		LUNGE:
			velocity = aim * minf(340.0, left / dt)
			left -= velocity.length() * dt
			sprite.frame = 1
			world.hurt_player_segment(global_position, global_position + velocity * dt, 7.0, title)
			if left <= 1.0:
				state = TIRED
				attacking = false
				timer = 1.25
				squash(0.25)
				Sfx.play(&"land", 0.1, -6.0)
		TIRED:
			velocity = Vector2.ZERO
			sprite.frame = int(age * 5.0) % 2
			if timer <= 0.0:
				state = DIVE
				gone = true
				timer = 0.4
				Sfx.play(&"dive")
				world.fx.bubbles(global_position, 8)
		DIVE:
			velocity = Vector2.ZERO
			sunk += dt / 0.4 * SEGMENTS * SPACING
			sprite.visible = false
			if timer <= 0.0:
				_go_under()


func _go_under() -> void:
	state = UNDER
	gone = true
	attacking = false
	collision_mask = 0
	trail.clear()
	sunk = 0.0
	sprite.visible = false
	timer = randf_range(1.6, 2.6)
	_pick_goal()


## A spot with a clear lane to the diver, not too near and not too far.
func _pick_goal() -> void:
	var p := world.player.global_position
	goal = world.room.nearest_fit(global_position, 10.0)
	var from := randf() * TAU
	for i in 12:
		var at := p + Vector2.from_angle(from + i * TAU / 12.0) * randf_range(88.0, 125.0)
		if world.room.rect.grow(-10.0).has_point(at) and world.room.fits(at, 10.0) and world.room.line_clear(at, p):
			goal = at
			return


func _try_surface() -> void:
	var p := world.player.global_position
	var good: bool = world.room.fits(global_position, 9.0) and world.room.line_clear(global_position, p)
	if not good or global_position.distance_to(p) < 45.0 or not world.may_attack(self):
		timer = 1.0
		_pick_goal()
		return
	state = PEEK
	gone = false
	attacking = true
	timer = 0.7
	hole = global_position
	collision_mask = 1
	aim = to_player().normalized()
	left = 0.0
	while left < REACH and world.room.fits(hole + aim * (left + 6.0), 6.0):
		left += 6.0
	sprite.visible = true
	sprite.rotation = aim.angle()
	sprite.flip_v = aim.x < 0.0
	squash(-0.3)
	Sfx.play(&"dive", 0.08, 0.0, 1.25)
	world.fx.decal(hole, Color(Art.INK, 0.5))
	world.fx.bubbles(hole, 10)
	warning = world.fx.warn_line(hole, hole + aim * left, 13.0, 0.7)


## Underground it can't be hit at all. A solid blow knocks it out of its lunge.
func hurt(hit: Hit) -> bool:
	if state == UNDER or state == DIVE or not super(hit):
		return false
	if hit.push > 0.0 and not dead and state in [PEEK, LUNGE]:
		state = TIRED
		attacking = false
		sprite.offset.x = 3.0
		timer = 1.1
	return true


func tick(dt: float) -> void:
	super(dt)
	if dead:
		return
	if state != UNDER:
		if trail.is_empty() or trail[0].distance_to(global_position) > 1.0:
			trail.push_front(global_position)
		if trail.size() > 260:
			trail.resize(260)
	queue_redraw()


func _draw() -> void:
	if state == UNDER:
		var wob := sin(age * 9.0) * 1.5
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.55))
		draw_circle(Vector2.ZERO, 9.0 + wob, Color(Art.INK, 0.35))
		draw_arc(Vector2.ZERO, 11.0 + wob, 0, TAU, 20, Color(Art.FOAM, 0.55), 1.0)
		draw_arc(Vector2.ZERO, 6.0 - wob, PI, TAU, 12, Color(Art.MINT, 0.6), 1.0)
		return
	var sheet := Art.tex("eel_seg")
	var spots := _body()
	draw_set_transform(Vector2(0, 5), 0.0, Vector2.ONE)
	for p in spots:
		draw_circle(p, 5.0, Color(Art.INK, 0.35))
	draw_set_transform(Vector2.ZERO)
	var glow := Color.WHITE.lerp(Color(2.5, 2.5, 2.5), _flash)
	for i in range(spots.size() - 1, -1, -1):
		var frame := mini(int(i * 4.0 / SEGMENTS), 3)
		draw_texture_rect_region(sheet, Rect2((spots[i] - Vector2(7, 7)).round(), Vector2(14, 14)), Art.cell(sheet, frame, 4), glow)


## Where each body segment is, relative to the head. Segments not out of the hole yet are left off.
func _body() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var want := SPACING - sunk
	while want < 0.0:
		want += SPACING
	var travelled := 0.0
	var last := SEGMENTS - int(sunk / SPACING)
	for i in range(1, trail.size()):
		var step := trail[i - 1].distance_to(trail[i])
		while travelled + step >= want and out.size() < last:
			var at := trail[i - 1].lerp(trail[i], (want - travelled) / maxf(step, 0.001))
			var wave := (trail[i - 1] - trail[i]).orthogonal().normalized() * sin(want * 0.12 + age * 7.0) * 1.6
			out.append(at + wave - global_position)
			want += SPACING
		travelled += step
	return out
