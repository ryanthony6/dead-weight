extends Node
## Plays the takes for the trailer. record.py adds this as an autoload to a throwaway copy of the game;
## the game itself never loads it. The player here turns its aim at a human pace and presses the
## same buttons as anyone else: nothing is invulnerable and nothing is scripted to hit.

signal ticked

const BOSS_TIPS := [
	"boss_belly", "boss_bind", "boss_bite", "boss_blood", "boss_breath", "boss_bug", "boss_cast", "boss_clap",
	"boss_cloak", "boss_constellation", "boss_copies", "boss_cork", "boss_crown", "boss_flex", "boss_gaze",
	"boss_grave", "boss_guns", "boss_headstone", "boss_ink", "boss_invite", "boss_lift", "boss_lunch", "boss_lure",
	"boss_mast", "boss_meal", "boss_mirage", "boss_noose", "boss_pearl", "boss_plates", "boss_pool", "boss_powder",
	"boss_retrace", "boss_sight", "boss_spear", "boss_star", "boss_star_arm", "boss_string", "boss_tail", "boss_tap",
	"boss_toast", "boss_trawl", "boss_trip", "boss_warm", "boss_wave",
]
const POINTER := 15.0  ## how briskly the pointer follows the eye

var args := {}
var take := ""
var main: Node
var world: World
var p: Player
var bot: Dev.Bot
var auto := true  ## the bot decides; otherwise the take does
var pointer := Vector2.ZERO  ## in the room
var eye: Variant = null  ## an Enemy, a Vector2 or null
var walk := Vector2.ZERO
var held := {}  ## buttons the bot wants, waiting for the pointer to get there
var log := []
var clock := 0
var _mark := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	take = args.get("take", "")
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), true)  # the cut brings its own
	main = get_tree().root.get_node("Main")
	world = main.world
	main.room_entered.connect(_on_room)
	for h in ["whale", "swing", "sleeper_hand", "sleeper_door", "sleeper_gaze", "sleeper_dream", "flood", "guard", "his_whale", "last_haul",
			"outranked", "trident", "tug", "whale_back"] + BOSS_TIPS:  # as if seen before
		Game.meta.hints.append(h)
	if take in ["drop", "deep"]:
		_ride_drop()
	elif take == "card":
		await get_tree().process_frame
		main.ui._title._menu.visible = false


func _process(_dt: float) -> void:
	clock = Engine.get_process_frames()
	if args.has("frames") and clock == int(args.frames):
		var f := FileAccess.open(args.log, FileAccess.WRITE)
		f.store_string(JSON.stringify(log))
		f.close()
		get_tree().quit()


func note(what: String) -> void:
	log.append([clock, what])


func _on_room() -> void:
	p = world.player
	pointer = p.global_position + Vector2(20, -60)
	bot = Dev.Bot.new(world, float(args.get("skill", "0.9")))
	bot.enter()
	p.brain = _think
	p.did.connect(func(w: StringName) -> void: note(w))
	p.heaved.connect(func(n: int) -> void: note("streak%d" % n))
	p.hurt_taken.connect(func() -> void: note("hurt"))
	if args.has("worn") and world.boss:  # a fight that has been going on for a while
		world.boss.hp = world.boss.max_hp * float(args.worn)
	auto = not has_method("take_" + take)
	if not auto:
		call("take_" + take)


# ------------------------------------------------------------------------- the player
func _think() -> void:
	_watch()
	if auto:
		bot.think()
		eye = p.global_position + p.aim * 90.0
		for e in world.enemies:
			var d := e.global_position - p.global_position
			if not e.gone and absf(p.aim.angle_to(d)) < 0.2 and d.length() < 170.0:
				eye = e.global_position + Vector2(0, -4)
		walk = walk.lerp(p.move_input, 0.3)
		for b: String in ["want_attack", "want_special"]:  # don't fire before the pointer is on it
			if p.get(b) > 0.0 and p.anchor.state == Anchor.HELD and p.heave_left() <= 0.0:
				held[b] = p.aim
				p.set(b, 0.0)
	var dt := 1.0 / 60.0
	var goal := pointer
	if typeof(eye) == TYPE_OBJECT and not is_instance_valid(eye):
		eye = null
	if eye is Vector2:
		goal = eye
	elif eye is Enemy and not eye.dead:
		goal = eye.global_position + Vector2(0, -4)
	pointer = pointer.lerp(goal, 1.0 - exp(-POINTER * dt))
	var line := pointer - p.global_position - Vector2(0, -4)
	if line.length() > 3.0:
		p.aim = line.normalized()
	for b: String in held.keys():
		if absf(p.aim.angle_to(held[b])) < 0.14 or auto == false:
			p.set(b, 0.1)
			held.erase(b)
	p.move_input = walk
	_show_pointer()
	ticked.emit()


## The reticle sits along the aim, as it does on a gamepad. A pointer can't be shown: the window is off screen.
func _show_pointer() -> void:
	p.device = &"pad"
	main.ui.device = &"pad"


## Writes down the moments the cut is looking for.
func _watch() -> void:
	for e in world.enemies:
		if e.falling > 0.0 and not _mark.has(e):
			_mark[e] = true
			note("overboard")
	var kills := Game.run.kills
	if kills > _mark.get("kills", 0):
		note("kill%d" % (kills - _mark.get("kills", 0)))
	_mark.kills = kills
	for part in world.terrain.parts:
		if &"guns" in part:
			for g in part.guns:
				if &"wait" in g and g.wait > 5.9 and _mark.get(g, 0) < clock - 60:
					_mark[g] = clock
					note("cannon")
		if &"shards" in part:
			for s in part.shards:
				if s.left > 7.9 and _mark.get(s, 0) < clock - 60:
					_mark[s] = clock
					note("crystal")
	if world.boss and is_instance_valid(world.boss) and &"state" in world.boss and world.boss.state != _mark.get("boss", &""):
		_mark.boss = world.boss.state
		note("boss:" + String(world.boss.state))


# ------------------------------------------------------------------- verbs for the takes
func wait(seconds: float) -> void:
	for i in maxi(1, roundi(seconds * 60.0)):
		await ticked


func go(dir: Vector2) -> void:
	walk = dir


## Walks to a spot. Gives up after a while so a take can't hang.
func to(at: Vector2, close := 6.0) -> void:
	for i in 240:
		var d := at - p.global_position
		if d.length() < close:
			break
		walk = d.normalized()
		await ticked
	walk = Vector2.ZERO


func look(at: Variant, seconds := 0.0) -> void:
	eye = at
	if seconds > 0.0:
		await wait(seconds)


func on_target() -> void:
	for i in 40:
		await ticked
		var goal: Variant = eye.global_position if typeof(eye) == TYPE_OBJECT and is_instance_valid(eye) else eye
		if not goal is Vector2 or pointer.distance_to(goal) < 9.0:
			return


## Throws where the pointer is and waits until the anchor is down.
func throw(at: Variant = null) -> void:
	if at != null:
		eye = at
		await on_target()
	p.want_attack = 0.1
	for i in 60:
		await ticked
		if p.anchor.state == Anchor.STUCK:
			await wait(0.1)  # nobody's thumb is faster than that
			return


## Hauls. `on` keeps the rhythm: the next throw leaves as a Heave, at whatever is under the pointer.
func haul(on := false) -> void:
	p.want_attack = 0.1
	await ticked
	for i in 90:
		if p.anchor.state == Anchor.HELD:
			break
		if on and p.anchor.state == Anchor.RETURNING and p.anchor.eta() < 0.07:
			p.want_attack = 0.1
			await ticked
			await ticked
			break
		await ticked
	if on:
		for i in 60:
			if p.anchor.state == Anchor.STUCK:
				return
			await ticked


func zip() -> void:
	p.want_dodge = 0.1
	for i in 50:
		await ticked
		if p.anchor.state == Anchor.HELD:
			return


func roll(dir: Vector2) -> void:
	walk = dir
	await ticked
	p.want_dodge = 0.1
	await wait(0.25)


## Where to throw to catch the most of them: past the furthest one in the best line.
func best_line() -> Vector2:
	var best := pointer
	var score := -1.0
	for e in world.enemies:
		var d := e.global_position - p.global_position
		if e.gone or d.length() > 145.0:
			continue
		var n := 0.0
		for o in world.enemies:
			var q := o.global_position - p.global_position
			if absf(d.angle_to(q)) < 0.16 and q.length() < 150.0:
				n += 1.0
		n += d.length() * 0.004
		if n > score:
			score = n
			best = e.global_position
	return best


## Plays on in rhythm until the room is empty: throw through the crowd, haul, throw again as it lands.
func fight_on() -> void:
	while not world.enemies.is_empty():
		var line := best_line()
		if line.distance_to(p.global_position) > 125.0:
			walk = p.global_position.direction_to(line) * 0.8
		else:
			walk = line.direction_to(p.global_position).rotated(0.9) * 0.55
		if p.anchor.state == Anchor.HELD:
			await throw(line)
		look(best_line())
		if world.enemies_near(p.anchor.global_position, 30.0).size() >= 2 and p.anchor.state == Anchor.STUCK:
			await zip()
			look(best_line())
		else:
			await haul(true)


func foe(kind: StringName, at: Vector2, opts := {}) -> Enemy:
	return world.spawn(kind, at, opts)


func closest() -> Enemy:
	var best: Enemy = null
	for e in world.enemies:
		if not e.gone and (best == null or e.global_position.distance_squared_to(p.global_position) < best.global_position.distance_squared_to(p.global_position)):
			best = e
	return best


func _ride_drop() -> void:
	while not is_instance_valid(main.drop):
		await get_tree().process_frame
	var d: Drop = main.drop
	var lean := [0.0]
	d.brain = func() -> void:
		d.autopilot()
		lean[0] = lerpf(lean[0], d.steer, 0.35)
		d.steer = lean[0]


# ----------------------------------------------------------------------------- the takes
## The crew comes up around a diver standing alone, and then it starts.
func take_wreck() -> void:
	world.hold_waves = true
	var c := world.room.nearest_fit(world.room.rect.get_center() + Vector2(0, 20), 10.0)
	p.global_position = c
	look(c + Vector2(60, -40))
	await wait(1.5)
	for d: Vector2 in [Vector2(84, -34), Vector2(112, -46), Vector2(-92, 14), Vector2(-104, -26), Vector2(-76, -52), Vector2(20, 82)]:
		foe(&"deckhand", world.room.nearest_fit(c + d, 9.0))
	await wait(0.5)
	look(c + Vector2(-60, -10))
	await wait(0.7)
	look(c + Vector2(90, -36))
	await wait(0.35)
	note("go")
	await throw(best_line())
	await haul()
	look(best_line())
	await throw(best_line())
	await zip()
	await fight_on()


func _part(prop: StringName) -> Feature:
	for part in world.terrain.parts:
		if prop in part:
			return part
	return null


## A ship's gun and everyone who happens to be standing in front of it.
func take_cannon() -> void:
	world.hold_waves = true
	var gun: Variant = null
	for g in _part(&"guns").guns:
		if g.dir > 0.0 and (gun == null or g.cell.y > gun.cell.y):
			gun = g
	var at: Vector2 = world.room.centre(gun.cell)
	p.global_position = world.room.nearest_fit(at + Vector2(96, 42), 7.0)
	for i in 5:
		foe(&"deckhand", world.room.nearest_fit(at + Vector2(196 + i * 34, -4 + (i % 2) * 8), 9.0))
	look(at + Vector2(150, 0))
	await wait(1.1)
	go(Vector2(-0.8, -0.15))
	await wait(0.2)
	go(Vector2.ZERO)
	note("go")
	await throw(at + Vector2(6, 0))
	await wait(0.25)
	await haul()
	await fight_on()


## The hold is open. They can swim no better than you.
func take_overboard() -> void:
	world.hold_waves = true
	var hole := _pit_middle()
	p.global_position = world.room.nearest_fit(hole + Vector2(-152, 4), 8.0)
	for d: Vector2 in [Vector2(-76, -15), Vector2(-74, 15), Vector2(-75, 0), Vector2(100, 6)]:
		foe(&"deckhand", world.room.nearest_fit(hole + d, 8.0))
	look(hole)
	await wait(0.95)
	note("go")
	await throw(hole + Vector2(0, 2))
	await wait(0.1)
	await zip_over(hole + Vector2(96, 4))
	await fight_on()


func zip_over(at: Vector2) -> void:
	await haul()
	await throw(at)
	await zip()


func _pit_middle() -> Vector2:
	var sum := Vector2.ZERO
	var n := 0
	for y in world.room.size.y:
		for x in world.room.size.x:
			if world.room.value(Vector2i(x, y)) == Room.PIT:
				sum += world.room.centre(Vector2i(x, y))
				n += 1
	return sum / maxi(n, 1)


## Something on top of a vent, and a hit on the vent.
func take_geyser() -> void:
	world.hold_waves = true
	var vent: Variant = null
	for v in _part(&"vents").vents:
		v.left = 60.0
		if vent == null or v.pos.distance_to(world.room.start) < vent.pos.distance_to(world.room.start):
			vent = v
	p.global_position = world.room.nearest_fit(vent.pos + Vector2(-98, 10), 8.0)
	for d: Vector2 in [Vector2(4, -10), Vector2(-9, 6), Vector2(14, 8), Vector2(60, -30)]:
		foe(&"deckhand" if d.x < 50 else &"jelly", world.room.nearest_fit(vent.pos + d, 8.0))
	look(vent.pos)
	await wait(0.86)
	note("go")
	await throw(vent.pos)
	await wait(0.2)
	await haul(true)
	await haul(true)
	await fight_on()


## Lights out, something breathing, and then two crystals with one throw.
func take_dark() -> void:
	world.hold_waves = true
	var shards: Array = _part(&"shards").shards
	# the closest two in a row, and the next row of the same cluster
	var pair := []
	for s in shards:
		for o in shards:
			if s != o and absf(s.pos.y - o.pos.y) < 4.0 and s.pos.x < o.pos.x \
					and (pair.is_empty() or o.pos.x - s.pos.x < pair[1].pos.x - pair[0].pos.x):
				pair = [s, o]
	var a: Vector2 = pair[0].pos
	var b: Vector2 = pair[1].pos
	var mid := (a + b) / 2.0
	var other := mid
	for s in shards:
		if absf(s.pos.x - mid.x) < 40.0 and s != pair[0] and s != pair[1]:
			other = Vector2(mid.x, s.pos.y)
	var inward := signf(other.y - mid.y)
	p.global_position = world.room.nearest_fit(a + Vector2(-58, 8.0 * inward), 8.0)
	for d: Vector2 in [Vector2(-6, 26 * inward), Vector2(26, 44 * inward), Vector2(52, 14 * inward), Vector2(-34, 58 * inward)]:
		foe(&"lurker", world.room.nearest_fit(mid + d, 10.0))
	look(mid + Vector2(0, 40 * inward))
	await wait(1.0)
	note("go")
	await throw(b + Vector2(6, 0))
	await wait(0.12)
	look(mid + Vector2(4, 24 * inward))
	await haul(true)
	look(other + Vector2(20, 0))
	await haul(true)
	await zip()
	await fight_on()


## Everyone at once, and the answer to that.
func take_whale() -> void:
	world.hold_waves = true
	var c := world.room.nearest_fit(world.room.rect.get_center() + Vector2(-60, 18), 9.0)
	p.global_position = c
	var spot := c + Vector2(76, -18)
	for i in 9:
		var d := Vector2.from_angle(i * 2.4) * (16.0 + i * 5.0) * Vector2(1.2, 0.8)
		foe([&"deckhand", &"jelly", &"crab"][i % 3], world.room.nearest_fit(spot + Vector2(24, -8) + d, 9.0))
	look(spot)
	await wait(0.6)
	go(Vector2(-0.7, 0.35))
	await wait(0.55)
	go(Vector2.ZERO)
	await wait(0.1)
	note("go")
	p.want_special = 0.1
	await wait(0.2)
	go(Vector2(-0.6, 0.4))
	await wait(0.5)
	go(Vector2.ZERO)
	await wait(0.9)
	await fight_on()


## The Sleeper as it wakes. The fight is started just short of that point.
func take_sleeper() -> void:
	auto = true
	var s: Enemy = world.boss
	while not s.hands or s.changing():
		await ticked
	await wait(0.6)
	auto = false
	go(Vector2.ZERO)
	if p.anchor.state != Anchor.HELD:
		await haul()
	await to(Vector2(world.room.rect.get_center().x, world.room.rect.end.y - 62.0))
	look(s.global_position + Vector2(0, 40))
	await wait(0.4)
	s.hp = s.max_hp * s.cuts[0] + 1.0
	note("go")
	s.drain(Hit.new(&"wall", 2.0))
	await wait(4.5)
	auto = true
