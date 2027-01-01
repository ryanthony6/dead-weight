class_name Dev
extends Node
## Test tools, only loaded when the game is started with arguments after "--". See docs/architecture.md.

var main: Node
var args := {}
var shots := []  ## [seconds, path]
var presses := []  ## [seconds, what]
var time := 0.0
var bot: Bot
var runs_left := 1
var rooms_left := -1  ## --rooms=N stops after that many
var results := []
var perf := PackedFloat32Array()  ## --perf: how long each frame of the last second really took, in ms
var perf_all := PackedFloat32Array()
var _perf_was := 0
var _ticks_was := 0
var _still := 0  ## frames of the last second held by a hitstop, and in all
var _still_all := 0
var _uneven := 0  ## frames that showed no step or more than one
var _uneven_all := 0
var _still_worst := 0.0
var _window := 0.0  ## game time in this second so far
var _stops := 0  ## separate hitstops in it
var _stops_worst := 0
var _busy_seconds := 0  ## with five stops or more
var _seconds := 0
var _held := false
var _rests := {}  ## --breaks: room -> seconds left until it is broken off [while fighting, once won]
var _broken := 0


static func wanted() -> bool:
	return not OS.get_cmdline_user_args().is_empty()


func _init(m: Node) -> void:
	main = m
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	var paths := []
	var times := []
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		var value := kv[1] if kv.size() > 1 else ""
		match kv[0]:
			"shot": paths.append(value)
			"at": times.append(float(value))
			_: args[kv[0]] = value
	for i in paths.size():
		shots.append([times[i] if i < times.size() else 2.0, paths[i]])
	for p: String in args.get("press", "").split(",", false):
		var parts := p.split(":")
		presses.append([float(parts[0]), parts[1]])
	if args.has("feature"):
		Terrain.force.features = Array(args.feature.split(",", false)).map(func(s: String) -> StringName: return StringName(s))
	for k: String in ["objective", "layout", "idol"]:
		if args.has(k):
			Terrain.force[k] = args[k]
	if args.has("nohints"):
		Game.meta.hints = Terrain.HINTS.keys().map(func(k: StringName) -> String: return String(k))
	if args.has("seed"):
		seed(int(args.seed))
	if args.has("notutorial") or args.has("bot"):
		Game.meta.tutorial_done = true
	runs_left = int(args.get("runs", "1"))
	rooms_left = int(args.get("rooms", "-1"))
	main.run_over.connect(_on_run_over)
	main.room_entered.connect(_on_room)
	main.world.cleared.connect(_report_room)
	if args.has("bot"):
		bot = Bot.new(main.world, float(args.get("skill", "0.6")))
		bot.spam = args.has("spam") and args.spam != "left"
		if args.get("spam", "") == "left":
			bot.beat = float(args.get("beat", "0.12"))
		if not args.has("menus"):
			main.choose = bot.choose_charm
			main.bargain = func() -> bool: return randf() < 0.75
	if ["bot", "depth", "room", "reward", "charms", "anchor", "feature", "objective", "curse"].any(func(k: String) -> bool: return args.has(k)):
		_begin.call_deferred()
	elif args.has("lobby"):
		_enter_lobby.call_deferred()
	else:
		main._to_title()


## --lobby starts there; --lobby=book or --lobby=locker opens that too.
func _enter_lobby() -> void:
	await main._to_base()
	if args.lobby != "":
		main._on_lobby_used(StringName(args.lobby))


func _begin() -> void:
	var run := Game.new_run()
	run.depth = int(args.get("depth", "0"))
	run.room = int(args.get("room", "0"))
	run.reward = StringName(args.get("reward", "charm"))
	run.pearls += int(args.get("pearls", "0"))
	if args.has("anchor"):
		run.anchor = StringName(args.anchor)
	for id: String in args.get("charms", "").split(",", false):
		Game.add_charm(StringName(id))
	if args.has("breach"):
		run.breach = float(args.breach)
	if args.has("curse"):
		run.curse = StringName(args.curse)
		run.curse_rooms = 2
	for i in int(args.get("build", "0")):  # --build=24 is about what a run has collected by the end
		Game.add_charm(Charms.roll(run.charms, 3).pick_random())
	if args.has("hp"):
		run.hp = int(args.hp)
	main._go_to_room()


func _process(dt: float) -> void:
	time += dt
	if args.has("stress") and main.world.player:
		_stress(int(args.stress))
	if args.has("perf"):
		_clock_frame(dt)
	if args.has("breaks"):
		_maybe_break(dt)
	if args.has("god") and is_instance_valid(main.drop):
		main.drop.god = true
	for s: Array in shots.duplicate():
		if time >= s[0]:
			shots.erase(s)
			_shoot(s[1])
	for p: Array in presses.duplicate():
		if time >= p[0]:
			presses.erase(p)
			_press(p[1])
	if args.has("quit") and time >= float(args.quit):
		_quit()
	if bot and main.world.player and main.world.room_time > ((480.0 if Game.run.depth not in [Game.CITY, Game.TIDE] else 1100.0) if main.world.room.layout == "boss" else 240.0):
		var p: Player = main.world.player
		print("diver %s state %d move %s, anchor %d at %s, layout %s, line clear %s" % [p.global_position, p.state, p.move_input,
			p.anchor.state, p.anchor.global_position, main.world.room.layout, main.world.enemies.map(
			func(e: Enemy) -> bool: return main.world.room.line_clear(e.global_position, p.global_position))])
		print("clear %s, waves left %d, rising %d, doors open %s, on the floor %s" % [main.world.is_clear, main.world._waves.size(), main.world._rising.size(),
			main.world.doors.map(func(d: Door) -> bool: return d.is_open), main.world._pickups.map(func(c: Pickup) -> String: return "%s@%s" % [c.kind, c.position.round()])])
		print("STUCK in room ", Game.run.level(), " enemies ", main.world.enemies.map(
			func(e: Enemy) -> String: return "%s@%s hp %d" % [e.kind, e.global_position.round(), e.hp]))
		_quit(1)


## Keeps this many shots in the air, thrown in rings from the middle of the room.
func _stress(count: int) -> void:
	var w: World = main.world
	if w.bullets.list.size() < count:
		var kinds := [&"pearl", &"ink", &"wave", &"spine"]
		w.bullets.ring(kinds[Engine.get_process_frames() % 4], w.room.rect.get_center(), 16, randf_range(40.0, 90.0), randf() * TAU, {life = 9.0})


## Prints once a second what the frames cost, and a summary at the end.
func _clock_frame(dt: float) -> void:
	var now := Time.get_ticks_usec()
	if _perf_was and main.world.player:
		perf.append((now - _perf_was) / 1000.0)
		if perf[-1] > 30.0:
			print("hitch %.0f ms, %.1f s into room %d" % [perf[-1], main.world.room_time, Game.run.level()])
	_perf_was = now
	var steps := Engine.get_physics_frames() - _ticks_was
	_ticks_was = Engine.get_physics_frames()
	if main.world.player:
		_window += dt
		var held: bool = main.world._freeze > 0.0
		_stops += int(held and not _held)
		_held = held
		_still += int(held)
		_uneven += int(steps != 1)
	if _window < 1.0 or perf.is_empty():
		return
	_window = 0.0
	_seconds += 1
	_stops_worst = maxi(_stops_worst, _stops)
	_busy_seconds += int(_stops >= 5)
	perf_all.append_array(perf)
	perf.sort()
	print("stops %d  frozen %4.1f%%  uneven steps %d | " % [_stops, 100.0 * _still / perf.size(), _uneven], "perf %3d fps  typical %5.1f  worst %5.1f ms | physics %5.1f  process %5.1f | shots %d  bits %d  enemies %d  draws %d  nodes %d" % [perf.size(),
		perf[perf.size() / 2], perf[-1], Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		main.world.bullets.list.size(), main.world.fx._bits.size(), main.world.enemies.size(),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	_still_worst = maxf(_still_worst, 100.0 * _still / maxi(1, perf.size()))
	_still_all += _still
	_uneven_all += _uneven
	_still = 0
	_uneven = 0
	_stops = 0
	perf.clear()


func _perf_summary() -> void:
	perf_all.sort()
	var n := perf_all.size()
	if n:
		print("PERF up to %d separate hitstops in a second, five or more in %d of %d seconds" % [_stops_worst, _busy_seconds, _seconds])
		print("PERF frozen by hits %.1f%% of the time, worst second %.0f%%; uneven steps in %.1f%% of frames" % [100.0 * _still_all / n, _still_worst, 100.0 * _uneven_all / n])
		print("PERF %d frames: typical %.1f ms, 95%% under %.1f, 99%% under %.1f, worst %.1f, over 17.5 ms %.1f%%" % [n, perf_all[n / 2], perf_all[int(n * 0.95)],
			perf_all[int(n * 0.99)], perf_all[-1], 100.0 * Array(perf_all).filter(func(ms: float) -> bool: return ms > 17.5).size() / n])


## Silences everything first; sounds cut off by quitting are reported as leaks.
func _quit(code := 0) -> void:
	set_process(false)
	_perf_summary()
	for c in Sfx.get_children():
		if c is AudioStreamPlayer:
			c.stop()
			c.stream = null
	main.world.leave()
	OS.delay_msec(120)  # let the audio thread let go of them
	for i in 6:
		await get_tree().process_frame
	get_tree().quit(code)


func _on_room() -> void:
	main.world.player.god = args.has("god")
	if bot:
		bot.enter()


## --breaks: puts the dive aside twice in every room, once in the fight and once after it, and once in every drop. Each
## time it is read back from the disk and gone on with, and has to be what it was.
func _maybe_break(dt: float) -> void:
	if not main.can_save() or get_tree().paused:
		return
	var run := Game.run
	var built := Game.entry.has("seed")
	var at := "%d.%d%s" % [run.depth, run.room, "" if built else " drop"]
	if at not in _rests:
		_rests[at] = [randf_range(0.2, 12.0), randf_range(0.0, 2.8)]
	var i := int(built and main.world.is_clear)
	if _rests[at][i] == INF:
		return
	_rests[at][i] -= dt
	if _rests[at][i] > 0.0:
		return
	_rests[at][i] = INF
	var was := _picture(i == 1) if built else {}
	main._save_and_exit()
	var now: Dictionary = Game.aside.now
	Game.aside = {}
	Game._load_aside()
	if Game.aside.is_empty():
		printerr("ERROR: break at %s: nothing came back" % at)
		_quit(1)
		return
	await main._to_base()
	if built:
		main.room_entered.connect(_compare.bind(at, was, now, i == 1), CONNECT_ONE_SHOT)
	_broken += 1
	print("break %d at %s, %s" % [_broken, at, "won" if i == 1 else "in the fight" if built else "on the way down"])
	main._continue_run()


func _picture(won: bool) -> Dictionary:
	var w: World = main.world
	var out := {layout = w.room.layout, doors = w.doors.map(func(d: Door) -> StringName: return d.reward), features = w.terrain.names,
		props = w.room.prop_cells.size() if not won else 0, idol = w.terrain.idol.position if w.terrain.idol else null}
	if w.shop:
		out.goods = w.shop.goods.map(func(g: Shop.Good) -> Array: return [g.id, g.price, g.sold])
	if won and Game.run.boss_kind() in [&"kings", &"atlas"]:  # what they leave standing, not the plants or the cracks in the floor
		out.scenery = []
		for s in w._actors.get_children() + w.fx.decal_layer.get_children() + w.terrain.find_children("*", "Sprite2D", true, false):
			if s is Sprite2D and s.texture.resource_path.get_file() not in ["", "cracks.png"]:
				out.scenery.append("%s at %s" % [s.texture.resource_path.get_file(), s.global_position.round()])
		out.scenery.sort()
	return out


func _compare(at: String, was: Dictionary, now: Dictionary, won: bool) -> void:
	var is_now := _picture(won)
	var run := Game.run.pack()
	for k: String in was:
		if was[k] != is_now[k]:
			printerr("ERROR: break at %s: %s was %s, is %s" % [at, k, was[k], is_now[k]])
	for k: String in now if won else ["hp", "charms", "anchor", "depth", "room", "reward", "curse", "curse_rooms", "objective", "time", "goals"]:
		if now[k] != run[k]:
			printerr("ERROR: break at %s: run.%s was %s, is %s" % [at, k, now[k], run[k]])


func _shoot(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.resize(img.get_width() * 3, img.get_height() * 3, Image.INTERPOLATE_NEAREST)
	img.save_png(path)
	print("shot ", path, " ", img.get_size())


## "attack" taps the first real control bound to that action, "hold/move_left/0.5" holds it,
## "mouse/x/y" moves the pointer to a spot in the 480x270 view.
func _press(what: String) -> void:
	var parts := what.split("/")
	if parts[0] == "mouse":
		var m := InputEventMouseMotion.new()
		m.position = get_viewport().get_screen_transform() * Vector2(float(parts[1]), float(parts[2]))
		m.global_position = m.position
		Input.parse_input_event(m)
		return
	var action := parts[1] if parts[0] == "hold" else parts[0]
	var e: InputEvent = InputMap.action_get_events(action)[0].duplicate()
	if e is InputEventMouseButton:
		e.position = get_viewport().get_screen_transform() * get_viewport().get_mouse_position()
	e.pressed = true
	Input.parse_input_event(e)
	await get_tree().create_timer(float(parts[2]) if parts[0] == "hold" else 0.05).timeout
	var up := e.duplicate()
	up.pressed = false
	Input.parse_input_event(up)


func _report_room() -> void:
	var w: World = main.world
	rooms_left -= 1
	if rooms_left == 0:
		_quit.call_deferred()
	if bot:
		print("room %2d %-7s %-10s %-16s %5.1fs  safe %2d%%  hurt %d  air %d/%d  kills %d  streak %d  %s" % [Game.run.level(), Game.run.reward,
			w.room.layout, ",".join(w.terrain.names) + (" !" + Game.run.curse if Game.run.curse else ""), w.room_time, bot.safe_share() if bot else 0, w.damage_taken, Game.run.hp, Game.run.max_hp, Game.run.kills, Game.run.best_streak, w.hit_log if w.hit_log else ""])


func _on_run_over(won: bool) -> void:
	if not bot:
		return
	var run := Game.run
	print("%s at room %d after %.0fs, killer: %s, kills %d, best streak %d, brass %d, pearls %d, charms %s" % [
		"WON" if won else "DIED", run.level(), run.time, run.killer, run.kills, run.best_streak, run.brass, run.pearls, run.charms])
	results.append([won, run.level(), run.time, run.killer])
	runs_left -= 1
	if runs_left > 0:
		_begin.call_deferred()
		return
	var wins := results.filter(func(r: Array) -> bool: return r[0]).size()
	var depth := 0.0
	for r: Array in results:
		depth += r[1]
	print("SUMMARY %d runs, %d won, average last room %.1f" % [results.size(), wins, depth / results.size()])
	if not args.has("menus"):
		_quit()


## A so-so player. `skill` 0..1 sets reaction time, aim and how often it lands a Heave.
class Bot:
	var world: World
	var skill: float
	var spam := false  ## --spam: only throw and mash dodge, never step aside
	var beat := 0.0  ## --spam=left --beat=0.12: moves as usual, but clicks attack this often, whatever happens
	var _next_beat := 0.0
	var safe := 0  ## ticks spent invulnerable, out of `ticks`
	var ticks := 0
	var _left := false
	var _wait := 0.0
	var _goal_dist: PackedInt32Array
	var _goal_age := 0.0
	var _dodge_wait := 0.0
	var _last_state := 0
	var _look_wait := 0.0
	var _move := Vector2.ZERO
	var _dt := 1.0 / 60.0
	var _leap := Vector2.INF  ## platform it is throwing at
	var _charted := 0
	var _island := {}  ## cell -> platform number
	var _ways := {}  ## platform -> {platform: [from, to]}

	func _init(w: World, s: float) -> void:
		world = w
		skill = s

	func safe_share() -> int:
		return 100 * safe / maxi(1, ticks)

	func enter() -> void:
		safe = 0
		ticks = 0
		world.player.brain = think
		_goal_dist = PackedInt32Array()
		_goal_age = 0.0
		_wait = 0.3
		_leap = Vector2.INF

	func choose_charm(options: Array[StringName]) -> StringName:
		return options.pick_random()

	func think() -> void:
		_think()
		if beat <= 0.0 or world.enemies.is_empty() or (world.room.has_pits and not is_instance_valid(world.boss)) or (world.goal and not world.is_clear):
			return
		var p := world.player
		p.want_attack = 0.0
		p.aim = p.global_position.direction_to(_closest(p.global_position).global_position)
		_next_beat -= _dt
		if _next_beat <= 0.0:
			_next_beat = beat * randf_range(0.9, 1.1)
			p.want_attack = Player.BUFFER

	func _think() -> void:
		var p := world.player
		_wait -= _dt
		_dodge_wait -= _dt
		_goal_age -= _dt
		if not spam:
			_note_state(p)
		ticks += 1
		safe += int(p.iframes > 0.0 or p.state == Player.ZIP)
		if spam and not world.enemies.is_empty():
			_mash(p)
			return
		if is_instance_valid(world.boss) and world.boss is Sleeper and SleeperCoach.play(self, p):
			return
		if is_instance_valid(world.boss) and world.boss is Boss and not world.boss is Sleeper and _duel(p, world.boss):
			return
		if world.goal and not world.is_clear and _pursue(p):
			return
		if world.enemies.is_empty():
			_wander(p)
			return
		var target := _closest(p.global_position)
		var gap := p.global_position.distance_to(target.global_position)
		if Breach.can(Game.run) and (world.enemies.size() > 2 or target.boss) and gap < 110.0:
			p.aim = p.global_position.direction_to(target.global_position)
			p.want_special = 0.05
			return
		if world.room.has_pits and gap > 112.0 and not target.flying and not world.room.reachable(target.global_position, true):
			_travel(p, target.global_position)
			return
		_look_wait -= _dt
		if _look_wait <= 0.0:  # people don't re-plan sixty times a second
			_look_wait = 0.06 + 0.34 * (1.0 - skill)
			_move = _steer(p, target, gap)
		p.move_input = _move
		_fight(p, target, gap)

	## What someone hammering both mouse buttons does: eight clicks a second, left and right in turn.
	func _mash(p: Player) -> void:
		p.aim = p.global_position.direction_to(_closest(p.global_position).global_position)
		p.move_input = Vector2.ZERO
		if _wait > -0.12:
			return
		_wait = randf_range(-0.03, 0.03)
		_left = not _left
		if _left:
			p.want_attack = Player.BUFFER
		else:
			p.want_dodge = Player.BUFFER

	## A boss fight: the boss says where the openings are, the bot is only as quick as its skill.
	func _duel(p: Player, b: Boss) -> bool:
		if b.rising > 0.0 or b.dying >= 0.0:
			p.move_input = Vector2.ZERO
			return true
		var here := p.global_position
		var tip := b.advice(p)
		var side := _closest(here)
		var minor: bool = side != b and not side.gone and (side.global_position.distance_to(here) < 62.0 and not tip.get("wait", false) and not tip.has("must"))
		var at: Vector2 = side.global_position if minor else tip.get("at", b.global_position)
		_look_wait -= _dt
		if _look_wait <= 0.0:
			_look_wait = 0.06 + 0.34 * (1.0 - skill)
			_move = _place(p, tip.get("stand", at + (here - at).normalized() * 84.0), tip.get("pull", 1.0))
		p.move_input = _move
		var danger := _danger(here)
		var a := p.anchor
		if tip.get("roll", false):  # caught by the chain: roll out of it, or wrench it loose
			if _dodge_wait <= 0.0:
				_dodge_wait = 0.4
				if randf() < 0.15 + 0.6 * skill:
					if p.roll_wait() <= 0.0:
						p.want_dodge = 0.05
					else:
						p.want_attack = 0.05
			return true
		if danger > 1.2 and _dodge_wait <= 0.0 and p.state == Player.NORMAL:
			_dodge_wait = 0.4
			if randf() < 0.15 + 0.6 * skill:
				var held := a.state == Anchor.HELD
				var there := here + (p.move_input if p.move_input else p.aim) * 52.0 if held else a.global_position
				if (p.roll_wait() if held else p.zip_wait()) <= 0.0 and _danger(there) < danger and not world.room.pit_at(there):
					p.want_dodge = 0.05
					return true
		var gap := here.distance_to(at)
		var reach: float = Anchor.REACH * Game.ANCHORS[Game.run.anchor].range * (1.0 + 0.2 * Game.run.stacks(&"chain")) * (0.8 if Game.run.weakness == &"frayed" else 1.0)
		if Breach.can(Game.run) and (not b.gone or tip.has("whale")) and here.distance_to(b.global_position) < 150.0 and not tip.get("wait", false):
			p.aim = here.direction_to(b.global_position)
			p.want_special = 0.05
			return true
		if tip.get("haul", false) and a.state == Anchor.STUCK:
			p.want_attack = 0.05
			return true
		if _wait > 0.0:
			return true
		match a.state:
			Anchor.HELD:
				p.aim = here.direction_to(at).rotated(randfn(0.0, 0.02 + 0.14 * (1.0 - skill)))
				if (minor or not tip.get("wait", false)) and gap < reach * 1.03 and world.room.sees(here, at + at.direction_to(here) * 14.0):
					p.want_attack = 0.05
			Anchor.STUCK:
				if tip.get("plant", false):  # holding fast is the point
					return true
				if tip.get("zip", false) and p.zip_wait() <= 0.0 and _danger(a.global_position) < 1.0:
					p.want_dodge = 0.05
				else:
					p.want_attack = 0.05
		return true

	## The least dangerous step that still leads somewhere useful.
	func _place(p: Player, goal: Vector2, pull: float) -> Vector2:
		var here := p.global_position
		var room := world.room
		var best := Vector2.ZERO
		var score := INF
		for i in 17:
			var dir := Vector2.ZERO if i == 16 else Vector2.from_angle(i * TAU / 16.0)
			var at := here + dir * 22.0
			if i < 16 and not room.fits(here + dir * 12.0, 6.0):
				continue
			var cost := _danger(at) * 3.0 + _danger(here + dir * 9.0) + at.distance_to(goal) / 55.0 * pull
			if not room.rect.grow(-30.0).has_point(at):
				cost += 0.4
			cost -= dir.dot(p.velocity.normalized()) * 0.12
			if cost < score:
				score = cost
				best = dir
		if not room.line_clear(here, goal) and _danger(here) < 0.8 and room.reachable(room.nearest_fit(goal, 6.0), true):
			best = _walk_to(p, goal)
		return best

	func _closest(from: Vector2) -> Enemy:
		var best := world.enemies[0]
		var score := INF
		for e in world.enemies:
			var s := e.global_position.distance_to(from)
			if e.warded:
				s += 150.0
			if e.gone:
				s += 1000.0
			if s < score:
				score = s
				best = e
		return best

	func _note_state(p: Player) -> void:
		var a := p.anchor
		if a.state != _last_state:
			_last_state = a.state
			_wait = randf_range(0.05, 0.12) + (1.0 - skill) * randf_range(0.05, 0.3)
			if a.state == Anchor.HELD:
				_wait = 0.05 if randf() < 0.1 + 0.7 * skill else 0.3 + _wait

	## Works on the room's goal. False hands over to the fight for a moment.
	func _pursue(p: Player) -> bool:
		var at := world.goal.bot_goal()
		if at == Vector2.INF:
			return false
		var a := p.anchor
		var here := p.global_position
		if Game.run.objective == &"crossing":
			if a.state == Anchor.HELD and not world.enemies.is_empty():
				var foe := _closest(here)
				if foe.global_position.distance_to(here) < 50.0:
					p.move_input = Vector2.ZERO
					_fight(p, foe, foe.global_position.distance_to(here))
					return true
			_travel(p, at)
			return true
		if a.state == Anchor.HELD and not world.enemies.is_empty() \
				and _closest(here).global_position.distance_to(here) < 58.0:
			return false
		var stand := world.goal.bot_stand()
		var ready_to_pull := here.distance_to(stand) < 24.0 or a.cargo == null
		p.move_input = _walk_to(p, stand) if here.distance_to(stand) > 10.0 else Vector2.ZERO
		if _danger(here) > 1.2 and _dodge_wait <= 0.0 and a.cargo == null:
			_dodge_wait = 0.4
			p.want_dodge = 0.05
			return true
		if _wait > 0.0:
			return true
		if a.state == Anchor.STUCK and ready_to_pull:
			p.want_attack = 0.05
		elif a.state == Anchor.HELD and here.distance_to(at) < 118.0 and here.distance_to(stand) < 60.0 \
				and world.room.sees(here, at + at.direction_to(here) * 14.0):
			p.aim = here.direction_to(at)
			p.want_attack = 0.05
		return true

	## Gets to `goal` on foot, or by throwing across the gaps when there is no way round.
	func _travel(p: Player, goal: Vector2) -> void:
		var room := world.room
		if room.reachable(room.nearest_fit(goal, 6.0), true):
			_leap = Vector2.INF
			p.move_input = _walk_to(p, goal)
			return
		p.move_input = Vector2.ZERO
		var a := p.anchor
		if a.state == Anchor.STUCK and _wait <= 0.0:
			if room.pit_at(a.global_position) or _leap == Vector2.INF:
				p.want_attack = 0.05
			elif p.zip_wait() <= 0.0:
				p.want_dodge = 0.05
				_leap = Vector2.INF
		if a.state == Anchor.FLYING and _leap != Vector2.INF and a.global_position.distance_to(_leap) < 9.0:
			p.want_dodge = 0.05  # zipping plants it there, however far the throw reaches by now
			_leap = Vector2.INF
		if a.state != Anchor.HELD or p.zip_wait() > 0.3:
			return
		_chart(room)
		var mine: int = _island.get(room.cell(room.nearest_fit(p.global_position, 6.0)), -1)
		var home: int = _island.get(room.cell(room.nearest_fit(goal, 6.0)), -1)
		var hops := {home: 0}
		var queue := [home]
		while not queue.is_empty():
			var i: int = queue.pop_front()
			for n: int in _ways.get(i, {}):
				if not hops.has(n):
					hops[n] = hops[i] + 1
					queue.append(n)
		for n: int in _ways.get(mine, {}):
			if hops.get(n, 999) < hops.get(mine, 999):
				var way: Array = _ways[mine][n]  # stand on the first, throw at the second
				if p.global_position.distance_to(way[0]) > 7.0:
					p.move_input = _walk_to(p, way[0])
				elif _wait <= 0.0:
					_leap = way[1]
					p.aim = p.global_position.direction_to(_leap)
					p.want_attack = 0.05
				return

	## Numbers the platforms and notes the shortest throw between each two in reach of each other.
	func _chart(room: Room) -> void:
		var now := hash(room._grid)
		if now == _charted:
			return
		_charted = now
		_island.clear()
		_ways.clear()
		var spots := []
		for y in room.size.y:
			for x in room.size.x:
				var c := Vector2i(x, y)
				if room.value(c) != 0 or _island.has(c):
					continue
				var cells: Array[Vector2i] = [c]
				_island[c] = spots.size()
				var k := 0
				while k < cells.size():
					for d in 4:
						var n: Vector2i = cells[k] + Room.DIRS[d]
						if room.value(n) == 0 and not _island.has(n):
							_island[n] = spots.size()
							cells.append(n)
					k += 1
				spots.append(cells)
		for a in spots.size():
			_ways[a] = {}
			for b in spots.size():
				var short := 108.0
				for q: Vector2i in spots[a] if a != b else []:
					for r: Vector2i in spots[b]:
						var gap := room.centre(q).distance_to(room.centre(r))
						if gap < short and room.fits(room.centre(q), 6.0) and room.fits(room.centre(r), 6.0) and room.sees(room.centre(q), room.centre(r)):
							short = gap
							_ways[a][b] = [room.centre(q), room.centre(r)]

	## Now and then it plays with whatever the room has to offer.
	func _toy(p: Player) -> bool:
		if randf() > 0.12 + 0.25 * skill:
			return false
		for part in world.terrain.parts:
			for at in part.targets():
				if at.distance_to(p.global_position) < 118.0 and world.room.sees(p.global_position, at + at.direction_to(p.global_position) * 14.0):
					p.aim = p.global_position.direction_to(at)
					return true
		return false

	func _fight(p: Player, target: Enemy, gap: float) -> void:
		var a := p.anchor
		var lead: Vector2 = target.global_position + target.velocity * gap / (Anchor.SPEED * Game.ANCHORS[Game.run.anchor].speed)
		p.aim = p.global_position.direction_to(lead).rotated(randfn(0.0, 0.03 + 0.16 * (1.0 - skill)))
		var danger := _danger(p.global_position)
		if danger > 1.2 and _dodge_wait <= 0.0:
			_dodge_wait = 0.4
			if randf() < 0.15 + 0.6 * skill:
				var safe := a.state == Anchor.HELD or (p.zip_wait() <= 0.0 and _danger(a.global_position) < danger)
				if safe:
					p.want_dodge = 0.05
					return
		if _wait > 0.0:
			return
		match a.state:
			Anchor.HELD:
				if _toy(p) or (not target.gone and gap < Anchor.REACH * 1.05 and world.room.sees(p.global_position, target.global_position)):
					p.want_attack = 0.05
			Anchor.STUCK:
				if danger < 1.0 and world.terrain.parts.any(func(f: Feature) -> bool: return f is WeightPlate and f.pressed and f.wanted):
					return  # it does more good where it is
				var crowd := world.enemies_near(a.global_position, 30.0).size() if a.cargo == null else 0
				if p.zip_wait() <= 0.0 and ((crowd >= 2 and randf() < 0.5) or (crowd == 1 and randf() < 0.25)):
					p.want_dodge = 0.05
				else:
					p.want_attack = 0.05

	## How bad it is to stand here for the next moment. Above 1 means a hit is likely.
	func _danger(at: Vector2) -> float:
		var d := 0.0
		for e in world.enemies:
			var gap := e.global_position.distance_to(at) - e.radius
			if e.attacking:
				gap -= 14.0
			if gap < 30.0:
				d += (30.0 - gap) / 22.0
		for s in world.bullets.list:
			var near := Geometry2D.get_closest_point_to_segment(at, s.pos, s.pos + s.vel * 0.4)
			var gap := near.distance_to(at) - s.radius
			if gap < 14.0:
				d += 1.5 * (14.0 - gap) / 14.0
		for c in world.terrain.cargos:
			if c is Mine and c.position.distance_to(at) < 32.0:
				d += 0.9
		d += _footing(at)
		if is_instance_valid(world.boss) and world.boss is Sleeper:
			d += SleeperCoach.peril(world.boss, at)
		elif is_instance_valid(world.boss) and world.boss is Boss:
			d += (world.boss as Boss).peril(at)
		for m in world.fx._shapes:
			if m.kind == &"circle" and m.a.distance_to(at) < m.radius + 8.0:
				d += 1.6
			elif m.kind == &"line" and Geometry2D.get_closest_point_to_segment(at, m.a, m.b).distance_to(at) < m.width / 2.0 + 8.0:
				d += 1.6
		return d

	## The part of it that comes out of the floor.
	func _footing(at: Vector2) -> float:
		var d := 0.0
		for part in world.terrain.parts:
			d += part.peril(at)
		return d

	func _steer(p: Player, target: Enemy, gap: float) -> Vector2:
		var best := Vector2.ZERO
		var score := INF
		var clear := world.room.line_clear(p.global_position, target.global_position)
		for i in 17:
			var dir := Vector2.ZERO if i == 16 else Vector2.from_angle(i * TAU / 16.0)
			var at := p.global_position + dir * 22.0
			if i < 16 and not world.room.fits(p.global_position + dir * 11.0, 5.0):
				continue
			var s := _danger(at) * 3.0 + _danger(p.global_position + dir * 9.0)
			var after := at.distance_to(target.global_position)
			s += absf(after - 78.0) / 60.0
			var edge := world.room.rect.grow(-34.0)
			if not edge.has_point(at):
				s += 0.5
			s -= dir.dot(p.velocity.normalized()) * 0.12
			if s < score:
				score = s
				best = dir
		if not clear and _danger(p.global_position) < 1.0:
			var walk := _walk_to(p, target.global_position)
			if _footing(p.global_position + walk * 14.0) < 1.0:
				best = walk
		return best

	func _wander(p: Player) -> void:
		p.move_input = Vector2.ZERO
		if p.anchor.state == Anchor.STUCK:
			p.want_attack = 0.05
		if not world.is_clear:
			p.move_input = p.global_position.direction_to(world.room.rect.get_center()) * 0.4
			if _footing(p.global_position) > 0.0 or _footing(p.global_position + p.move_input * 30.0) > 0.0:
				p.move_input = _place(p, world.room.rect.get_center(), 1.0)
			return
		var goal := Vector2.INF
		if world.shop:
			for g in world.shop.goods:
				var wanted: bool = g.id != &"air" or Game.run.hp < Game.run.max_hp
				if not g.sold and wanted and Game.run.pearls >= world.shop.cost(g):
					goal = world.shop.position + g.pos
					if p.global_position.distance_to(goal) < 12.0:
						world.shop.buy()
					break
		var idol := world.terrain.idol
		if idol and not idol.spent and not idol.has_meta("met") and Game.run.curse == &"":
			goal = idol.position + Vector2(0, 14)
			if p.global_position.distance_to(idol.position) < 19.0:
				idol.set_meta("met", true)
		if goal == Vector2.INF:
			for c in world._pickups:
				if c.kind == &"chest" or (c.kind == &"air" and Game.run.hp < Game.run.max_hp):
					goal = c.position
		if goal == Vector2.INF and not world.doors.is_empty() and world.doors[0].is_open:
			var door := _pick_door()
			goal = door.position + Vector2(0, 6)
			if world.doors[0].reward == &"surface" and absf(p.global_position.x - door.position.x) > 8.0:
				goal.y += 36.0  # from the front, or it brushes the other hatch on the way
		if goal != Vector2.INF:
			_travel(p, goal)
			p.aim = p.move_input if p.move_input else p.aim

	func _pick_door() -> Door:
		var best := world.doors[0]
		var score := -1.0
		for d in world.doors:
			var s: float = {&"charm": 3.0, &"elite": 2.5 if Game.run.hp > 3 else 0.5, &"pearls": 1.0, &"deeper": 5.0 if OS.get_cmdline_user_args().has("--deeper") else 0.0, &"lost": 6.0 if OS.get_cmdline_user_args().has("--lost") else 0.0,
				&"air": 4.0 if Game.run.hp <= 2 else 0.8}.get(d.reward, 1.0)
			if s > score:
				score = s
				best = d
		return best

	func _walk_to(p: Player, goal: Vector2) -> Vector2:
		if world.room.line_clear(p.global_position, goal) and p.global_position.distance_to(goal) < 90.0:
			return p.global_position.direction_to(goal)
		if _goal_age <= 0.0:
			_goal_age = 0.3
			_goal_dist = world.room.flood(world.room.nearest_fit(goal, 6.0))
		var d := world.room.downhill(_goal_dist, p.global_position)
		return d if d else p.global_position.direction_to(goal)
