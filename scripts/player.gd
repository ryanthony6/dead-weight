class_name Player
extends CharacterBody2D
## The diver. Two buttons: attack (throw, haul, Heave) and dodge (roll, zip).

signal hurt_taken
signal heaved(streak: int)
signal fumbled
signal did(what: StringName)  ## throw, haul, zip, heave, roll: the tutorial listens

enum { NORMAL, ROLL, ZIP, DEAD, FALL }

const HURT_RADIUS := 4.5  ## smaller than the diver looks
const SPEED := 95.0
const FREE_SPEED := 104.0  ## without the anchor in hand
const ACCEL := 1100.0
const ROLL_SPEED := 260.0
const ROLL_TIME := 0.22
const ROLL_WAIT := 1.0
const ZIP_WAIT := 2.0  ## from landing; the zip is untouchable, so it can't be the answer to everything
const ZIP_SPEED := 540.0
const HURT_GRACE := 1.0
const BUFFER := 0.14  ## how long an early press is remembered
const HEAVE_WINDOW := 0.25
const HEAVE_EARLY := 0.11  ## pressing this long before the catch still counts
const STREAK_CAP := 5
const SLAM_RADIUS := 34.0
const SLAM_RUN := 70.0  ## a zip this long lands with full force, and sets up a Heave
const FRAMES := 24
const BRISK := 1.5  ## seconds after a roll that Running Start waits for a hit

var world: World
var anchor: Anchor
var aim := Vector2.UP
var device := &"mouse"
var state := NORMAL
var move_input := Vector2.ZERO
var want_attack := 0.0
var want_dodge := 0.0
var want_special := 0.0
var iframes := 0.0
var drift := Vector2.ZERO  ## outside push in px/s; set it every tick, it is cleared after use
var shove := Vector2.ZERO  ## like drift, but a planted anchor is no help against it
var snared := false  ## something has the chain: the dodge button rolls, there is no zipping to it. Cleared after use, like drift
var burden := 0  ## things clinging on, each one slows; counted afresh every tick
var god := false
var brain: Callable  ## dev bot: called instead of reading the controls

var _roll_dir := Vector2.ZERO
var _roll_left := 0.0
var _roll_wait := 0.0
var _brisk := 0.0
var _zip_wait := 0.0
var _denied := 0.0  ## keeps the "not yet" click from rattling
var _soft := 0  ## blows this room with too little chain behind them
var _heave := 0.0
var _landed := true  ## the last Heave has hit someone; one that hits nobody ends the streak
var _early := false
var _spoiled := false
var _zip_to := Vector2.ZERO
var _zip_from := Vector2.ZERO
var _zip_hit := {}
var _zip_folds: Array[Rift.Fold] = []  ## doors still to go through on this zip
var _zip_end := Vector2.ZERO
var _pose := 0.0  ## seconds the current action pose stays up
var _pose_frame := 10
var _flash := 0.0
var _squash := 0.0
var _age := 0.0
var _step := 0.0
var _dead_time := 0.0
var _safe := Vector2.ZERO  ## last solid ground, to climb back out to
var _ledge := 0.0  ## seconds spent running on nothing
var _drop := 0.0
var _bubble := 1.0
var _shout: Fx.Word  ## the last Heave text, so quick ones replace each other

var sprite: Sprite2D
var ring := Node2D.new()  ## catch timing circle, drawn over everything


func setup(w: World) -> void:
	world = w
	_safe = position
	collision_layer = 0
	collision_mask = 1
	var shape := CircleShape2D.new()
	shape.radius = 5.0
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)
	sprite = Art.sprite("diver", FRAMES, true)
	sprite.position = Vector2(0, -6)
	add_child(sprite)
	ring.material = Art.unlit()
	ring.z_index = 5
	ring.draw.connect(_draw_ring)
	add_child(ring)
	anchor = Anchor.new()
	anchor.setup(w, self)


# ------------------------------------------------------------------- controls
func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		device = &"mouse"
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		device = &"pad"
	elif event is InputEventKey and event.pressed and event.physical_keycode in [KEY_J, KEY_K]:
		device = &"keys"


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadMotion or event is InputEventJoypadButton:
		return  # triggers report many events per pull, so the pad is polled in _read_controls
	if event.is_action_pressed("attack"):
		want_attack = BUFFER
	elif event.is_action_pressed("dodge"):
		want_dodge = BUFFER
	elif event.is_action_pressed("special"):
		want_special = BUFFER


func _read_controls() -> void:
	if brain.is_valid():
		brain.call()
		return
	move_input = Input.get_vector("move_left", "move_right", "move_up", "move_down", 0.25)
	if device == &"pad":
		if Input.is_action_just_pressed("attack"):
			want_attack = BUFFER
		if Input.is_action_just_pressed("dodge"):
			want_dodge = BUFFER
		if Input.is_action_just_pressed("special"):
			want_special = BUFFER
	match device:
		&"mouse":
			var d := get_global_mouse_position() - global_position - Vector2(0, -4)
			if d.length() > 3.0:
				aim = d.normalized()
		&"pad":
			var stick := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down", 0.35)
			if stick != Vector2.ZERO:
				aim = _assist(stick.normalized(), 0.21)
			elif move_input != Vector2.ZERO:
				aim = _assist(move_input.normalized(), 0.35)
		&"keys":
			if move_input != Vector2.ZERO:
				aim = move_input.normalized()
			aim = _assist(aim, 0.8)


## Bends `dir` onto the closest enemy inside `cone` radians.
func _assist(dir: Vector2, cone: float) -> Vector2:
	var best := dir
	var score := INF
	for e in world.enemies:
		var d := e.global_position - global_position
		var off := absf(dir.angle_to(d))
		if not e.gone and off < cone and d.length() < 190.0 and off * 90.0 + d.length() < score:
			score = off * 90.0 + d.length()
			best = d.normalized()
	return best


# ----------------------------------------------------------------------- tick
func tick(dt: float) -> void:
	_age += dt
	if state == DEAD:
		_sink(dt)
		return
	_read_controls()
	iframes = maxf(0.0, iframes - dt)
	_roll_wait = maxf(0.0, _roll_wait - dt)
	_brisk = maxf(0.0, _brisk - dt)
	_zip_wait = maxf(0.0, _zip_wait - dt)
	_denied = maxf(0.0, _denied - dt)
	_pose = maxf(0.0, _pose - dt)
	_flash = maxf(0.0, _flash - dt * 5.0)
	_squash = move_toward(_squash, 0.0, dt * 2.4)
	if _heave > 0.0:
		_heave -= dt
		if _heave <= 0.0:
			Game.run.streak = 0

	_use_attack()
	_use_dodge()
	_use_special()
	want_special = maxf(0.0, want_special - dt)
	want_attack = maxf(0.0, want_attack - dt)
	want_dodge = maxf(0.0, want_dodge - dt)

	match state:
		NORMAL: _walk(dt)
		ROLL: _roll(dt)
		ZIP: _zip(dt)
		FALL: _fall(dt)
	if state == DEAD:  # that drop was the last one
		return
	burden = 0
	drift = Vector2.ZERO
	shove = Vector2.ZERO
	snared = false
	_mind_the_drop(dt)
	_animate(dt)
	ring.queue_redraw()


## Moves a body and lets it slide along walls. Works with any time step.
static func slide(body: CharacterBody2D, motion: Vector2) -> void:
	for i in 3:
		var c := body.move_and_collide(motion)
		if c == null:
			return
		motion = c.get_remainder().slide(c.get_normal())


func top_speed() -> float:
	var s := SPEED if anchor.state == Anchor.HELD else FREE_SPEED
	return s * (1.0 + 0.1 * Game.run.stacks(&"boots")) * (0.88 if Game.run.stacks(&"ballast") else 1.0) \
			* (0.85 if Game.run.weakness == &"leaden" else 1.0) * (1.0 - 0.13 * mini(burden, 3))


func _walk(dt: float) -> void:
	velocity = velocity.move_toward(move_input.limit_length() * top_speed(), ACCEL * dt)
	var before := global_position
	Player.slide(self, (velocity + _carry()) * dt)
	_step_through(before)


## Whatever is moving the floor or the water. A planted anchor holds fast against all of it.
func _carry() -> Vector2:
	if anchor.holding():
		return shove
	return shove + drift + world.terrain.push_at(global_position)


func _use_special() -> void:
	if world.shop or world.lobby:  # the same key buys and opens things there
		want_special = 0.0
	if want_special > 0.0 and Game.run.curse == &"calm" and Game.run.breach >= 1.0:
		want_special = 0.0
		Sfx.play(&"deny")
		world.fx.text(global_position + Vector2(0, -22), "She can't hear you", Art.LILAC)
	if want_special > 0.0 and state != FALL and not world.over and Breach.can(Game.run) \
			and not (is_instance_valid(world.boss) and not (world.boss as Boss).whale_may_come()):
		want_special = 0.0
		world.call_whale(_special_spot())
		Game.run.whale_wait = Breach.WAIT


func _special_spot() -> Vector2:
	var at := global_position + aim * 80.0
	if device == &"mouse" and not brain.is_valid():
		at = global_position + (get_global_mouse_position() - global_position).limit_length(170.0)
	return at.clamp(world.room.rect.position, world.room.rect.end)


func _use_attack() -> void:
	if want_attack <= 0.0 or state == FALL:
		return
	if state == ZIP:  # the same timing as a haul: a press well before landing spoils the Heave
		if global_position.distance_to(_zip_to) / ZIP_SPEED > HEAVE_EARLY or not _zip_folds.is_empty():
			want_attack = 0.0
			if not _spoiled:
				_spoiled = true
				fumbled.emit()
		return
	match anchor.state:
		Anchor.HELD:
			want_attack = 0.0
			_throw()
		Anchor.FLYING, Anchor.STUCK:
			want_attack = 0.0
			anchor.haul()
			did.emit(&"haul")
		Anchor.RETURNING:
			want_attack = 0.0
			if anchor.eta() <= HEAVE_EARLY:
				_early = true
			elif not _spoiled:
				_spoiled = true
				fumbled.emit()


func _throw() -> void:
	var heave := _heave > 0.0
	_heave = 0.0
	_landed = not heave
	if heave:
		var streak := Game.run.streak + 1  # if it hits
		heaved.emit(streak)
		did.emit(&"heave")
		Sfx.play(&"heave", 0.03, 0.0, 1.0 + 0.05 * mini(streak, STREAK_CAP))
		var shout := "Heave!" if streak < 2 else "Heave x%d" % streak
		world.fx.unsay(_shout)
		_shout = world.fx.text(global_position + Vector2(0, -22), shout, Art.GOLD)
		world.fx.ring(global_position, 22.0, Art.GOLD, 0.25)
		world.shake(1.2)
	else:
		Game.run.streak = 0
		Sfx.play(&"throw")
	anchor.throw(aim, heave)
	velocity -= aim * 60.0
	_strike_pose(10, 0.14)
	_squash = -0.18
	did.emit(&"throw")


## Called when the anchor is back in hand.
func on_catch(clean: bool) -> void:
	if not _landed:
		_landed = true
		Game.run.streak = 0
	if _spoiled or not clean:
		_heave = 0.0
		Game.run.streak = 0
		Sfx.play(&"catch")
	else:
		_heave = _heave_window()
		if _early:
			want_attack = BUFFER
		Sfx.play(&"catch_heave")
	_early = false
	_spoiled = false
	_squash = 0.16


func _heave_window() -> float:
	return HEAVE_WINDOW * (1.0 + 0.35 * Game.run.stacks(&"rhythm")) * (0.65 if Game.run.weakness == &"brittle" else 1.0)


func heave_left() -> float:
	return maxf(0.0, _heave) / _heave_window()


## Seconds until the move is back, for the HUD and the bot.
func roll_wait() -> float:
	return _roll_wait


func zip_wait() -> float:
	return _zip_wait


## 0..1 for whichever move the dodge button does right now.
func dodge_ready() -> float:
	if anchor.state == Anchor.FLYING or anchor.state == Anchor.STUCK:
		return clampf(1.0 - _zip_wait / zip_gap(), 0.0, 1.0)
	return clampf(1.0 - _roll_wait / roll_gap(), 0.0, 1.0)


func roll_gap() -> float:
	return ROLL_WAIT * (1.0 - 0.2 * Game.run.stacks(&"boots")) * (1.6 if Game.run.weakness == &"dazzled" else 1.0)


func zip_gap() -> float:
	return ZIP_WAIT * (1.0 - 0.12 * Game.run.stacks(&"boots")) * (1.6 if Game.run.weakness == &"waterlogged" else 1.0)


# --------------------------------------------------------------- roll and zip
func _use_dodge() -> void:
	if want_dodge <= 0.0 or state != NORMAL:
		return
	if not snared and (anchor.state == Anchor.FLYING or anchor.state == Anchor.STUCK):
		if _zip_wait <= 0.0:
			want_dodge = 0.0
			_start_zip()
		elif _denied <= 0.0 and _zip_wait > BUFFER:
			_denied = 0.35
			Sfx.play(&"skill_wait", 0.0)
	elif _roll_wait <= 0.0:
		want_dodge = 0.0
		state = ROLL
		_roll_dir = move_input.normalized() if move_input != Vector2.ZERO else aim
		_roll_left = ROLL_TIME
		_roll_wait = roll_gap() + ROLL_TIME
		iframes = maxf(iframes, ROLL_TIME + 0.05)
		Sfx.play(&"roll")
		world.fx.bubbles(global_position, 4)
		did.emit(&"roll")


func _roll(dt: float) -> void:
	_roll_left -= dt
	velocity = _roll_dir * ROLL_SPEED
	var before := global_position
	Player.slide(self, (velocity + _carry()) * dt)
	_step_through(before)
	sprite.rotation = (1.0 - _roll_left / ROLL_TIME) * TAU * (-1.0 if _roll_dir.x < 0 else 1.0)
	world.fx.ghost(sprite, Color(Art.SKY, 0.5), 0.12)
	if _roll_left <= 0.0:
		state = NORMAL
		sprite.rotation = 0.0
		velocity = _roll_dir * top_speed()
		_brisk = BRISK


## Walking or rolling into a wrong door.
func _step_through(before: Vector2) -> void:
	var f := world.rift.cross(before, global_position) if world.rift else null
	if f == null:
		return
	if f.seal:  # on foot you land on its neck, and hop down in front
		_zip_folds = [f]
		_zip_from = before
		_zip_to = f.enter
		_zip_hit.clear()
		sprite.rotation = 0.0
		state = ZIP
		return
	anchor.follow(f)
	global_position = world.room.nearest_fit(f.exit, 5.0)


func _start_zip() -> void:
	anchor.plant()
	if not anchor.folds.is_empty():
		_zip_folds = anchor.folds.duplicate()
		_zip_end = world.room.nearest_fit(anchor.global_position, 6.0)
		_begin_zip(_zip_folds[0].enter)
		return
	var to := world.room.nearest_fit(anchor.global_position, 6.0)
	if world.room.pit_at(anchor.global_position) and to.distance_to(anchor.global_position) > 26.0:
		Sfx.play(&"deny")
		world.fx.text(global_position + Vector2(0, -22), "Nothing to hold", Art.SILVER)
		anchor.haul()
		return
	_begin_zip(to)


func _begin_zip(to: Vector2) -> void:
	state = ZIP
	_zip_from = global_position
	_zip_to = to
	_zip_hit.clear()
	_squash = -0.3
	Sfx.play(&"zip")
	for i in Game.run.stacks(&"depth"):
		world.drop_bomb(global_position + Vector2(9 * i, 0))
	did.emit(&"zip")


func _zip(dt: float) -> void:
	var before := global_position
	global_position = before.move_toward(_zip_to, ZIP_SPEED * dt)
	iframes = maxf(iframes, 0.1)
	var dir := _zip_from.direction_to(_zip_to)
	for e in world.touching(before, global_position, 13.0):
		if not _zip_hit.has(e):
			_zip_hit[e] = true
			strike(e, 6.0, &"zip", dir.rotated(0.9 * signf(dir.cross(e.global_position - before))), 90.0, before)
	world.fx.ghost(sprite, Color(Art.FOAM, 0.7), 0.16)
	if global_position.distance_to(_zip_to) < 1.0:
		world.gear.wake(_zip_from, _zip_to)
		if not _zip_folds.is_empty():
			var f: Rift.Fold = _zip_folds.pop_front()
			global_position = f.exit
			_zip_from = f.exit
			if f.seal:
				_zip_to = world.rift.on_neck.call()
				_zip_folds.clear()
			else:
				_zip_to = _zip_folds[0].enter if not _zip_folds.is_empty() else _zip_end
			return
		state = NORMAL
		velocity = dir * 70.0
		anchor.grab()
		_strike_pose(11, 0.12)
		_squash = 0.35
		# a hop of a few pixels is not a full slam
		var power := clampf(_zip_from.distance_to(_zip_to) / SLAM_RUN, 0.25, 1.0)
		slam(global_position, power)
		if power >= 0.8:
			world.gear.raise_arm(global_position)
		on_catch(power >= 0.8)
		_zip_wait = zip_gap()
		for i in Game.run.stacks(&"echo"):
			world.later(0.16 * (i + 1), slam.bind(global_position, power * 0.8, 1.4 + 0.3 * i))


## `reach` widens it; echoes need that to catch what the first slam threw back.
func slam(pos: Vector2, power := 1.0, reach := 1.0) -> void:
	var powder: int = Game.run.stacks(&"powder")
	var r: float = SLAM_RADIUS * (1.0 + 0.2 * powder) * sqrt(Game.ANCHORS[Game.run.anchor].radius) * reach
	Sfx.play(&"slam")
	world.shake(2.5 * power)
	world.ambience.disturb(pos, r * 2.2, power)
	if power > 0.7:
		world.ambience.ripple(pos, 0.8 * power)
	world.fx.ring(pos, r, Art.CREAM if powder == 0 else Art.ORANGE, 0.28, 3.0)
	world.fx.burst(pos, Art.CREAM, 10, 130.0, {life = 0.35})
	if powder:
		world.fx.disc(pos, r * 0.8, Art.ORANGE)
		world.fx.burst(pos, Art.GOLD, 14, 150.0, {life = 0.5})
	world.smash_props(pos, r * 0.8)
	world.terrain.slam_at(pos, r * 0.8)
	for e in world.enemies_near(pos, r):
		var away := pos.direction_to(e.global_position)
		if strike(e, 14.0 * power, &"slam", away, 230.0 * power, pos) and powder and not e.dead:
			e.burn = 3.0


# ----------------------------------------------------------------------- pits
func _mind_the_drop(dt: float) -> void:
	if state != NORMAL or not world.room.has_pits:
		return
	if not _on_nothing():
		_ledge = 0.0
		if world.room.fits(global_position, 6.0):
			_safe = global_position
		return
	_ledge += dt
	if _ledge > 0.13:  # a moment to zip or step back
		_ledge = 0.0
		state = FALL
		_drop = 0.2
		velocity = Vector2.ZERO
		Sfx.play(&"overboard")


func _on_nothing() -> bool:
	for d: Vector2 in [Vector2.ZERO, Vector2(4, 0), Vector2(-4, 0), Vector2(0, 4), Vector2(0, -4)]:
		if not world.room.pit_at(global_position + d):
			return false
	return true


func _fall(dt: float) -> void:
	_drop -= dt
	if _drop > 0.0:
		return
	state = NORMAL
	global_position = world.room.nearest_fit(_safe, 6.0)
	if anchor.state != Anchor.HELD:
		anchor.haul()
	var sore := iframes > 0.3
	iframes = 0.0
	if not sore:
		take_hit(global_position, "the drop")
	iframes = maxf(iframes, 0.8)
	world.fx.bubbles(global_position, 10)


# -------------------------------------------------------------------- hitting
func damage_scale() -> float:
	var run := Game.run
	var m: float = Game.ANCHORS[run.anchor].damage
	m *= 1.0 + 0.2 * run.stacks(&"fluke") + 0.3 * run.stacks(&"ballast") + 0.5 * run.stacks(&"helmet")
	m *= 1.0 + 0.08 * mini(run.streak, STREAK_CAP) * (1.6 if run.stacks(&"chorus") else 1.0)
	if run.hp <= 1 and run.stacks(&"last"):
		m *= 1.5
	if run.stacks(&"miser"):
		m *= 1.0 + minf(0.4, run.pearls / 3 * 0.01)
	return m


## Every blow the diver lands goes through here, so charms only need to be handled once.
func strike(e: Enemy, base: float, how: StringName, dir: Vector2, push: float, from: Vector2, heave := false) -> bool:
	var run := Game.run
	if heave and not _landed:
		_landed = true
		run.streak += 1
		run.best_streak = maxi(run.best_streak, run.streak)
	var dmg := base * damage_scale()
	if how == &"haul":
		dmg *= 1.0 + 0.15 * run.stacks(&"grease")
	if heave:
		dmg *= 1.5
		push *= 1.3
	if e.fresh:
		dmg *= 1.0 + 0.5 * run.stacks(&"cheap")
	var brisk := _brisk > 0.0 and run.stacks(&"running") > 0 and how != &"chain"
	if brisk:
		dmg *= 1.0 + 0.35 * run.stacks(&"running")
	var hit := Hit.new(how, dmg, dir, push, from, heave)
	hit.pierce = run.anchor == &"star" and how in [&"throw", &"haul"]
	if not e.hurt(hit):
		return false
	if how == &"chain":
		return true
	if brisk:
		_brisk = 0.0
		_roll_wait *= 0.5
		world.fx.ring(e.global_position, 16.0, Art.SKY, 0.22)
	var soft := how in [&"throw", &"haul"] and anchor.swing < 0.65
	if not soft:  # a tap brings no lightning
		world.gear.count_hit()
	else:
		_soft += 1
		if _soft == 3:
			world._hint(&"swing", "Too close to swing. Give the anchor room, and let it land")
	if run.stacks(&"cold"):
		if e.chill <= 0.0:
			Sfx.play(&"freeze", 0.1, -8.0)
		e.chill = 1.4 + 0.8 * run.stacks(&"cold")
	if run.stacks(&"elmo"):
		_arc(e, 5.0 * run.stacks(&"elmo") * damage_scale() * (anchor.bite if how in [&"throw", &"haul"] else 1.0))
	var heavy := heave or how == &"slam"
	world.charge(0.025 if heave else 0.006)
	Sfx.play(&"hit_heavy" if heavy else &"hit")
	world.hitstop(0.05 if heave else 0.02)
	world.shake(1.5 if heavy else 0.7)
	world.fx.burst(e.global_position + Vector2(0, -5), Art.CREAM, 5, 120.0, {dir = dir, spread = 1.4, life = 0.25})
	return true


func _arc(from: Enemy, dmg: float) -> void:
	var left := 2
	for e in world.enemies_near(from.global_position, 80.0):
		if e != from and left > 0 and not e.dead:
			left -= 1
			world.fx.bolt(from.global_position + Vector2(0, -5), e.global_position + Vector2(0, -5), Color("fdeea0"))
			e.hurt(Hit.new(&"bolt", dmg, Vector2.ZERO, 0.0, from.global_position))
	if left < 2:
		Sfx.play(&"zap", 0.1, -5.0)


# ---------------------------------------------------------------- being hit
## True when the blow landed (a shield soaking it up counts).
func take_hit(from: Vector2, source: String) -> bool:
	if state == DEAD or state == ZIP or state == FALL or iframes > 0.0 or world.over:
		return false
	var run := Game.run
	iframes = HURT_GRACE * (1.0 + 0.35 * run.stacks(&"spikes"))
	velocity = from.direction_to(global_position) * 160.0
	world.gear.spike(global_position)
	if run.shield > 0:
		run.shield -= 1
		Sfx.play(&"ward_pop")
		world.fx.ring(global_position, 20.0, Art.MINT, 0.3)
		world.fx.bubbles(global_position, 10)
		world.hitstop(0.06)
		return true
	if not god:
		run.hp -= 1
	world.damage_taken += 1
	world.hit_log[source] = world.hit_log.get(source, 0) + 1
	run.streak = 0
	_flash = 1.0
	_strike_pose(11, 0.2)
	Sfx.play(&"hurt")
	world.hitstop(0.12)
	world.shake(4.0)
	world.fx.ring(global_position, 30.0, Art.RED, 0.3, 3.0)
	world.fx.burst(global_position, Art.CORAL, 12, 130.0)
	world.fx.bubbles(global_position, 8)
	hurt_taken.emit()
	if run.curse == &"tithe" and run.pearls > 0:
		var lost := mini(Hex.TITHE, run.pearls)
		run.pearls -= lost
		world.fx.text(global_position + Vector2(0, -22), "-%d pearls" % lost, Art.LILAC, 10, 1.0)
		world.fx.burst(global_position, Art.CREAM, lost, 110.0, {size = 3.0, life = 0.6})
	if run.weakness == &"bleeding" and is_instance_valid(world.boss):
		(world.boss as Boss).feed(global_position)
	for e in world.enemies_near(global_position, 30.0):  # room to breathe
		if not e.boss:
			e.knock = global_position.direction_to(e.global_position) * 110.0 / e.weight
	if run.hp <= 0:
		_go_down(source)
	return true


func _go_down(source: String) -> void:
	var run := Game.run
	if run.revive:
		run.revive = false
		run.hp = 2
		iframes = 2.2
		world.fx.text(global_position + Vector2(0, -24), "Second wind", Art.MINT, 10, 1.4)
		world.explode(global_position, 70.0, 20.0)
		return
	run.hp = 0
	run.killer = source
	state = DEAD
	anchor.visible = false
	sprite.texture = Art.tex("diver_down")
	sprite.hframes = 4
	sprite.frame = 0
	sprite.rotation = 0.0
	sprite.scale = Vector2.ONE
	sprite.modulate.a = 1.0
	Sfx.play(&"die")
	world.player_went_down()


func _sink(dt: float) -> void:
	_dead_time += dt
	sprite.frame = mini(3, int(_dead_time * 5.0))
	(sprite.material as ShaderMaterial).set_shader_parameter("flash", 0.0)
	_bubble -= dt
	if _bubble <= 0.0:
		_bubble = 0.18
		world.fx.bubbles(global_position + Vector2(0, -6), 2)
	ring.queue_redraw()


# ---------------------------------------------------------------------- looks
func _strike_pose(frame: int, seconds: float) -> void:
	_pose_frame = frame
	_pose = seconds


func _animate(dt: float) -> void:
	var back := 12 if aim.y < -0.45 else 0
	if absf(aim.x) > 0.1:
		sprite.flip_h = aim.x < 0
	var moving := velocity.length() > 20.0 and state == NORMAL
	if _pose > 0.0:
		sprite.frame = back + _pose_frame
	elif moving:
		var was := int(_step) % 6
		_step += dt * velocity.length() / 7.5
		sprite.frame = back + 4 + int(_step) % 6
		if int(_step) % 6 != was and int(_step) % 3 == 0:
			world.fx.burst(global_position + Vector2(0, 4), Color(Art.CREAM, 0.35), 2, 18.0, {life = 0.3})
	else:
		sprite.frame = back + int(_age * 4.0) % 4
	sprite.scale = Vector2(1.0 + _squash, 1.0 - _squash)
	if state == FALL:
		sprite.scale = Vector2.ONE * maxf(0.1, _drop / 0.2)
	sprite.modulate.a = 0.45 if iframes > 0.0 and state == NORMAL and _pose <= 0.0 and int(_age * 20.0) % 2 else 1.0
	var m: ShaderMaterial = sprite.material
	m.set_shader_parameter("flash", _flash)
	m.set_shader_parameter("flash_color", Art.RED)
	_bubble -= dt
	if _bubble <= 0.0:
		_bubble = randf_range(1.2, 2.6)
		world.fx.bubbles(global_position + Vector2(0, -14), 2)


func _draw() -> void:
	if state == FALL:
		return
	draw_set_transform(Vector2(0, 4), 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, 8.0, Color(Art.INK, 0.45))


## A circle closes in as the anchor comes home; it turns gold while a Heave is on.
func _draw_ring() -> void:
	if state == DEAD:
		return
	var c := Vector2(0, -4)
	if anchor.state == Anchor.RETURNING:
		var k := clampf(anchor.eta() / 0.35, 0.0, 1.0)
		var tone := Color(Art.SILVER, 0.25) if _spoiled or not anchor.full else Color(Art.CREAM, 0.75 * (1.0 - k))
		ring.draw_arc(c, 13.0 + 20.0 * k, 0, TAU, 32, tone, 1.0)
	elif _heave > 0.0:
		ring.draw_arc(c, 13.0, -PI / 2, -PI / 2 + TAU * heave_left(), 32, Art.GOLD, 2.0)
