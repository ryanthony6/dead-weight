class_name Tentacle
extends Enemy
## One arm of the Undertow. Comes up, shows where it will land, strikes, then lies there long
## enough to be hit at the root. Cutting one hurts the head.

enum { RISE, WIND, STRIKE, HOLD, RAISE, SINK }

const TALL := 64.0
const ARC := 1.25  ## half the angle a sweep covers

var head: Boss
var mode := &"slam"  ## slam, sweep or grab
var state: int = RISE
var timer := 0.45
var span := 0.45  ## length of the current state
var aim := Vector2.DOWN
var reach := 124.0
var pace := 1.0  ## above 1 is faster
var again := 0  ## slams left after this one
var spin := 1.0
var swing := 0.0  ## current sweep angle
var caught := 0.0
var mark: Node2D


func ready_up() -> void:
	title = "the Undertow"
	max_hp = 17.0
	radius = 12.0
	weight = 500.0
	speed = 0.0
	pearls = 0
	collision_mask = 0
	set_sprite("tentacle", 7, Vector2(0, -2))
	sprite.visible = false  # the whole arm is drawn in _draw, root included
	material = Art.unlit()  # and in its own light, because the last phase is dark


## Called by the head right after spawning.
func begin(owner_head: Boss, how: StringName, tempo := 1.0, repeats := 0) -> void:
	head = owner_head
	mode = how
	pace = tempo
	again = repeats
	spin = [-1.0, 1.0].pick_random()
	aim = to_player().normalized()
	if mode == &"grab":
		reach = 250.0
	mark = Node2D.new()
	mark.material = Art.unlit()
	mark.draw.connect(_draw_mark)
	mark.position = global_position
	world.fx.floor_layer.add_child(mark)
	_enter(RISE, 0.45)
	world.fx.bubbles(global_position, 14)
	world.fx.burst(global_position, Art.LILAC, 10, 90.0)
	world.fx.decal(global_position, Color(Art.INK, 0.5))
	Sfx.play(&"dive", 0.1, -4.0, 0.8)


func _enter(next: int, seconds: float) -> void:
	state = next
	span = seconds / pace
	timer = span


func progress() -> float:
	return clampf(1.0 - timer / span, 0.0, 1.0)


func think(dt: float) -> void:
	timer -= dt
	velocity = Vector2.ZERO
	match state:
		RISE:
			if timer <= 0.0:
				_wind_up()
		WIND:
			if timer <= 0.0:
				_strike()
		STRIKE:
			_strike_tick()
		HOLD:
			if caught > 0.0:
				caught -= dt
				world.player.drift -= aim * 150.0
			if timer <= 0.0:
				_enter(RAISE, 0.35)
		RAISE:
			if timer <= 0.0:
				if again > 0:
					again -= 1
					_wind_up()
				else:
					_enter(SINK, 0.35)
					touch = false
		SINK:
			if timer <= 0.0:
				leave()


func _wind_up() -> void:
	aim = to_player().normalized()
	Sfx.play(&"tentacle", 0.08, -5.0, 0.8)
	match mode:
		&"slam":
			_enter(WIND, 0.61)
			warning = world.fx.warn_line(global_position, global_position + aim * reach, 18.0, span)
		&"sweep":
			_enter(WIND, 0.82)
			swing = aim.angle() - ARC * spin
		&"grab":
			_enter(WIND, 0.68)
			warning = world.fx.warn_line(global_position, global_position + aim * reach, 12.0, span)


func _strike() -> void:
	match mode:
		&"slam":
			_enter(STRIKE, 0.13)
		&"sweep":
			_enter(STRIKE, 0.95)
			Sfx.play(&"heave", 0.05, -2.0, 0.6)
		&"grab":
			_enter(STRIKE, 0.34)
			Sfx.play(&"zip", 0.05, 0.0, 0.7)


func _strike_tick() -> void:
	var at := global_position
	match mode:
		&"slam":
			if timer <= 0.0:
				world.hurt_player_segment(at, at + aim * reach, 9.0, title)
				world.smash_props(at + aim * reach * 0.5, 40.0)
				world.shake(3.0)
				Sfx.play(&"boss_slam", 0.1, -4.0, 1.2)
				for i in 5:
					world.fx.burst(at + aim * reach * (i + 1) / 5.0, Art.CREAM, 4, 90.0)
				_enter(HOLD, 1.0)
		&"sweep":
			swing = aim.angle() + lerpf(-ARC, ARC, progress()) * spin
			var dir := Vector2.from_angle(swing)
			world.hurt_player_segment(at + dir * 22.0, at + dir * reach, 7.0, title)
			if randf() < 0.4:
				world.fx.burst(at + dir * reach, Art.CREAM, 2, 60.0)
			if timer <= 0.0:
				_enter(HOLD, 0.9)
		&"grab":
			var out := reach * progress()
			if caught <= 0.0 and world.hurt_player_segment(at, at + aim * out, 7.0, title):
				caught = 0.4
			if timer <= 0.0:
				_enter(HOLD, 0.6)


## Goes back under on its own; no kill, no drops.
func leave() -> void:
	dead = true
	world.fx.cancel(warning)
	world.enemies.erase(self)
	queue_free()


func on_death() -> void:
	world.fx.burst(global_position, Art.LILAC, 24, 150.0)
	world.fx.decal(global_position, Color("80459a"))
	Sfx.play(&"burst", 0.1, -2.0, 0.8)
	if is_instance_valid(head):
		head.arm_lost(self)


func _exit_tree() -> void:
	if is_instance_valid(mark):
		mark.queue_free()


func tick(dt: float) -> void:
	super(dt)
	if not dead:
		queue_redraw()
		if mark:
			mark.queue_redraw()


func _move(_motion: Vector2) -> void:
	pass  # rooted


# -------------------------------------------------------------------- drawing
func _upright(t: float) -> Vector2:
	return Vector2(sin(t * 3.4 + age * 3.0) * 9.0 * t, -t * TALL)


func _leaning(t: float) -> Vector2:
	return -aim * 34.0 * t * t + Vector2(sin(age * 30.0) * t, -t * TALL * 1.05)


func _lying(t: float, dir: Vector2, length: float, lag := 0.0) -> Vector2:
	var d := dir.rotated(-lag * t)
	return d * length * t + d.orthogonal() * sin(t * 7.0 + age * 4.0) * 3.0 * t + Vector2(0, -3)


## Point t (0 root, 1 tip) along the arm, relative to the root.
func _pose(t: float) -> Vector2:
	var k := progress()
	var out := aim if mode != &"sweep" else Vector2.from_angle(swing)
	match state:
		RISE:
			return _upright(t) * Vector2(1.0, k)
		SINK:
			return _upright(t) * Vector2(1.0, 1.0 - k)
		WIND:
			match mode:
				&"slam": return _upright(t).lerp(_leaning(t), smoothstep(0.0, 0.7, k))
				&"sweep": return _upright(t).lerp(_lying(t, out, reach * 0.8), smoothstep(0.35, 1.0, k))
				&"grab": return _upright(t).lerp(_lying(t, out, 26.0), smoothstep(0.3, 1.0, k))
		STRIKE:
			match mode:
				&"slam": return _leaning(t).lerp(_lying(t, out, reach), k * k)
				&"sweep": return _lying(t, out, reach, 0.5 * spin * sin(k * PI))
				&"grab": return _lying(t, out, maxf(26.0, reach * k))
		HOLD:
			return _lying(t, out, lerpf(reach, 60.0, k) if mode == &"grab" else reach)
		RAISE:
			return _lying(t, out, 60.0 if mode == &"grab" else reach).lerp(_upright(t), k)
	return Vector2.ZERO


func _draw() -> void:
	draw_set_transform(Vector2(0, 4), 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 15.0, Color(Art.INK, 0.55))
	draw_arc(Vector2.ZERO, 16.0 + sin(age * 6.0), 0, TAU, 24, Color(Art.FOAM, 0.4), 1.0)
	draw_set_transform(Vector2.ZERO)
	if head == null:
		return
	var sheet := Art.tex("tentacle")
	var length := _pose(0.5).length() + _pose(1.0).distance_to(_pose(0.5))
	var n := clampi(int(length / 5.5), 11, 46)
	var glow := Color(0.68, 0.66, 0.88).lerp(Color(2.5, 2.5, 2.5), _flash)
	if chill > 0.0:
		glow *= Color(0.7, 0.9, 1.3)
	var shiver := Vector2(sin(age * 70.0) * 1.2, 0) if stun > 0.05 else Vector2.ZERO
	var flat := state in [STRIKE, HOLD] or (state == WIND and mode != &"slam")
	var spots: Array[Vector2] = []
	for i in n:
		spots.append(_pose(i / float(n - 1)) + shiver)
		if flat:
			draw_circle(spots[i] + Vector2(0, 7), lerpf(8.0, 3.0, i / float(n)), Color(Art.INK, 0.3))
	for j in n:
		var i := n - 1 - j if flat and aim.y < 0.0 else j
		var frame := mini(int(i * 7.0 / n), 6)
		draw_texture_rect_region(sheet, Rect2((spots[i] - Vector2(11, 11)).round(), Vector2(22, 22)), Art.cell(sheet, frame, 7), glow)


## The floor marking for a sweep: a fan that fills as the arm winds up.
func _draw_mark() -> void:
	if mode != &"sweep" or state != WIND:
		return
	for part: Vector2 in [Vector2(1.0, 0.16), Vector2(maxf(progress(), 0.05), 0.26)]:
		var fan := PackedVector2Array()
		for i in 17:
			fan.append(Vector2.from_angle(aim.angle() + lerpf(-ARC, ARC, i / 16.0)) * (reach + 4.0) * part.x)
		for i in range(16, -1, -1):
			fan.append(Vector2.from_angle(aim.angle() + lerpf(-ARC, ARC, i / 16.0)) * 20.0 * part.x)
		mark.draw_colored_polygon(fan, Color(Art.RED, part.y))
