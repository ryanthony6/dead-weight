class_name World
extends Node2D
## One room in play. Everything that moves is stepped from _physics_process here, in a fixed order,
## which is what makes hitstop and slow motion simple.

signal cleared
signal door_entered(reward: StringName)
signal player_died
signal chest_opened(luck: float)
signal prompt(text: String)
signal goal_changed(text: String, progress: float)
signal idol_touched(idol: Idol)
signal lobby_used(what: StringName)  ## locker or book

const RISE_TIME := 0.8
const BIG_STOP := 0.08  ## hitstops from here on are for special moments and always happen
const STOP_REST := 14.0  ## after a small one, this many times its length until the next. Without it a flurry of hits reads as lag
const PLAIN := [2, 4]  ## rooms that pay pearls or air, never a charm
const BREATHER := 2  ## and this much air on top, so nobody has to meet a boss half drowned
const PEARLS := 0.6  ## how much of what they are worth on paper is really paid
const BAR_ROOM := 11.0  ## extra view below a boss room; UiHud._boss_bar needs about 31 px in all
const THRONE_ROOM := 14.0  ## extra view above the hall of the Throne of Tides
const DAYLIGHT := [Color(0.66, 0.70, 0.82), Color(0.78, 0.75, 0.86), Color(0.50, 0.52, 0.76), Color(0.40, 0.47, 0.66), Color(0.62, 0.74, 0.74), Color(0.86, 0.76, 0.70), Color(0.94, 0.93, 0.92), Color(0.84, 0.84, 0.94)]
const GLOOM := Color(0.035, 0.035, 0.075)
const LAMP_TONE := [Color("f8c450"), Color("f9aaa2"), Color("5b93c4"), Color("f0b060"), Color("acd152"), Color("f8c450"), Color("fdeea0"), Color("f8c450")]
const LAMP_POWER := [0.75, 0.5, 0.6, 0.45, 0.5, 0.8, 0.7, 0.7]
const HELMET := [0.35, 0.3, 0.95, 1.0, 0.6, 0.15, 0.25, 0.4]  ## the diver's own light

var player: Player
var room: Room
var enemies: Array[Enemy] = []
var bullets: Bullets
var fx: Fx
var gear: Gear
var hex: Hex
var boss: Enemy
var remains := {}  ## what a beaten boss wants to know again when this room is built without it; see put_back() there
var shop: Shop
var lobby: Lobby
var terrain: Terrain
var ambience: Ambience
var goal: Objective  ## null in an ordinary fight
var rift: Rift  ## folded space, only while the Sleeper is about
var doors: Array[Door] = []
var over := false  ## the diver is down or the run is won: nothing can hurt any more
var is_clear := false
var hold_waves := false  ## the tutorial keeps the first wave back
var damage_taken := 0
var hit_log := {}
var room_time := 0.0

var _stage: Node2D
var _actors: Node2D
var _chain: Node2D
var _daylight: CanvasModulate
var _lamps: Array[PointLight2D] = []
var _camera := Camera2D.new()
var _rising: Array[Enemy] = []
var _props: Array[Prop] = []
var _pickups: Array[Pickup] = []
var _bombs: Array[Bomb] = []
var _waves := []
var _wave_size := 0
var _wave_wait := 0.0
var _delayed := []  ## [seconds left, Callable]
var _freeze := 0.0
var _stop_rest := 0.0  ## until another small hitstop may come
var _stop_size := 0.0  ## of the last small one; a heavier blow still gets its own
var _slow := 0.0
var _shake := 0.0
var _gloom := 0.0
var _gloom_to := 0.0
var _gloom_rate := 1.0
var _look := Vector2.ZERO
var _tilt := Vector2.ZERO  ## the view leans with the deck
var _dim := 0.0  ## how dark this room is to begin with
var _helmet: PointLight2D
var _hints := []  ## first-time tips waiting their turn
var _hint_left := 0.0
var last_layout := ""
var _low_beat := 0.0
var _muffled := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_camera)


# ------------------------------------------------------------------ room setup
func leave() -> void:
	if _stage:
		remove_child(_stage)
		_stage.queue_free()
		_stage = null
	player = null
	_set_muffle(false)


## `left` is what leftovers() kept of a room that was already won; the diver comes back to that.
func start_room(run: Game.Run, left := {}) -> void:
	leave()
	enemies.clear()
	_rising.clear()
	_props.clear()
	_pickups.clear()
	_bombs.clear()
	_delayed.clear()
	doors.clear()
	_lamps.clear()
	hit_log.clear()
	remains = {}
	boss = null
	shop = null
	lobby = null
	goal = null
	rift = null
	_tilt = Vector2.ZERO
	_hints.clear()
	_hint_left = 0.0
	goal_changed.emit("", -1.0)
	over = false
	is_clear = false
	hold_waves = false
	damage_taken = 0
	room_time = 0.0
	_freeze = 0.0
	_slow = 0.0
	_shake = 0.0
	_wave_size = 0
	_wave_wait = 0.7

	_stage = Node2D.new()
	add_child(_stage)
	_daylight = CanvasModulate.new()
	_daylight.color = DAYLIGHT[run.depth]
	_stage.add_child(_daylight)

	run.weakness = &""
	_wear_off_curse()
	var kind := run.kind()
	var paths := next_rewards(run)
	var plan := Lobby.plan() if kind == &"lobby" else Terrain.plan(run, kind, last_layout)
	room = Room.new()
	_stage.add_child(room)
	room.build(plan, run.depth, paths.size())
	last_layout = room.layout
	terrain = Terrain.new()
	terrain.world = self
	_stage.add_child(terrain)

	fx = Fx.new()
	fx.world = self
	_stage.add_child(fx.decal_layer)
	_stage.add_child(fx.floor_layer)
	_chain = Node2D.new()
	_chain.draw.connect(func() -> void: player.anchor.draw_chain(_chain))
	_stage.add_child(_chain)
	_actors = Node2D.new()
	_actors.y_sort_enabled = true
	_stage.add_child(_actors)
	gear = Gear.new()
	gear.setup(self)
	_stage.add_child(gear)
	hex = Hex.new(self)
	bullets = Bullets.new()
	bullets.world = self
	_stage.add_child(bullets)
	_stage.add_child(fx)

	for i in paths.size():
		var d := Door.new()
		d.setup(self, paths[i], room.door_spots[i])
		_stage.add_child(d)
		_stage.move_child(d, _chain.get_index())
		doors.append(d)
	if run.depth not in [Game.CITY, Game.TIDE] or kind != &"boss":  # nothing hangs over the drop, or in front of the throne
		_hang_lamps(run.depth, 2 if kind == &"lobby" else 4)
	for c: Vector2i in room.prop_cells:
		var p := Prop.new()
		p.setup(self, room.prop_cells[c], c)
		_actors.add_child(p)
		_props.append(p)

	player = Player.new()
	player.position = room.start
	player.setup(self)
	_actors.add_child(player)
	_actors.add_child(player.anchor)
	player.anchor.global_position = room.start
	_helmet = _add_light(player, Color("fdeea0") if run.depth < 2 or run.depth == Game.ATLANTIS else Color("c8f2d4"), HELMET[run.depth], 1.0)
	room.update_flow(player.position)
	terrain.setup(plan.features)
	_dim = maxf(terrain.darkness(), 0.8 if run.curse == &"murk" else 0.0)
	_gloom = _dim
	_gloom_to = _dim
	_light_room()
	run.shield = maxi(run.shield, run.stacks(&"bell"))

	match kind:
		&"fight":
			_waves = Waves.plan(run)
			if run.objective != &"" and (left.is_empty() or run.objective == &"bells"):  # the bells stay and still ring
				goal = Objective.make(run.objective)
				goal.world = self
				_stage.add_child(goal)
				_stage.move_child(goal, terrain.get_index() + 1)
				goal.setup()
			terrain.place_idol()
		&"rest":
			_waves = []
			shop = Shop.new()
			shop.setup(self)
			_actors.add_child(shop)
			is_clear = true
			later(0.6, open_doors)
		&"lobby":
			_waves = []
			lobby = Lobby.new()
			lobby.setup(self)
			_actors.add_child(lobby)
			is_clear = true
			open_doors()
		&"boss" when left.is_empty():
			_waves = []
			var at := Vector2(room.rect.get_center().x, room.rect.position.y + room.rect.size.y * 0.36)
			boss = spawn(run.boss_kind(), at, {boss = true})
			run.weakness = Game.BOSSES[run.boss_kind()].weakness
			Game.discover(run.weakness)
	if not left.is_empty():
		_put_back(left)
	_look = Vector2.ZERO
	_place_camera(1.0)
	ambience = Ambience.new()
	ambience.setup(self)
	if run.depth + run.room > 0 or Game.meta.tutorial_done:
		_hints = terrain.hints()
		_hint_left = 1.2


## What a room that is won still holds, for a dive that is put aside. Empty while it is being fought over.
func leftovers() -> Dictionary:
	if not is_clear:
		return {}
	var left := {at = player.global_position, air = 0, remains = remains, idol = terrain.idol != null and terrain.idol.spent,
		owed = not shop and Game.run.boss_kind() != &"undertow" and not doors[0].is_open}
	for p in _pickups:
		match p.kind:  # what was on its way to the diver has arrived
			&"pearl": Game.run.pearls += p.worth
			&"brass": Game.run.brass += p.worth
			&"air": left.air += 1
	if shop:
		left.goods = shop.goods.map(func(g: Shop.Good) -> Array: return [g.id, g.price, g.sold])
	return left


func _put_back(left: Dictionary) -> void:
	var run := Game.run
	is_clear = true
	_waves = []
	goal_changed.emit("", -1.0)
	remains = left.get("remains", {})  # 1.4.0 didn't keep any
	match run.boss_kind():
		&"kings": Kings.put_back(self)
		&"atlas": Atlas.put_back(self)
	player.global_position = room.nearest_fit(left.at, 6.0)
	player.anchor.global_position = player.global_position
	drop(&"air", player.global_position, left.air)
	if terrain.idol and left.idol:
		terrain.idol.spend()
	if shop:
		for i in shop.goods.size():
			var g := shop.goods[i]
			g.id = left.goods[i][0]
			g.price = left.goods[i][1]
			g.sold = left.goods[i][2]
	elif left.owed:
		later(0.6, pay_reward.bind(&"boss" if run.kind() == &"boss" else run.reward, player.global_position))
	else:
		later(0.6, open_doors)


## What the doors out of this room lead to.
func next_rewards(run: Game.Run) -> Array[StringName]:
	var out: Array[StringName] = []
	if run.depth == Game.BASE:
		out.append(Lobby.HATCH)
		return out
	if run.depth in [Game.CITY, Game.TIDE]:
		if run.kind() == &"rest":
			out.append(&"boss")
		return out
	if Game.BOSS_ROOMS[run.depth].get(run.room + 1, &"") != &"" and run.kind() == &"fight":
		out.append(&"boss")
		return out
	match Game.ROOMS_PER_DEPTH - run.room:
		1:
			if run.depth < 2:
				out.append(&"charm")
			elif run.depth == 2:
				out.assign([&"surface", &"deeper", &"lost"])
			else:
				out.append(&"deeper")
			return out
		2:
			out.append(&"boss")
			return out
		3:
			out.append(&"shop")
			return out
	var odds := {&"charm": 5.0, &"pearls": 2.5, &"elite": 2.2, &"air": 0.8 + 1.3 * (run.max_hp - run.hp)}
	if run.curse == &"thin":
		odds.erase(&"air")
	var count := 3 if randf() < 0.25 else 2
	if run.room + 1 in PLAIN:
		odds.erase(&"charm")
		odds.erase(&"elite")
		count = mini(randi_range(1, 2), odds.size())
	while out.size() < count:
		var total := 0.0
		for v: float in odds.values():
			total += v
		var r := randf() * total
		for k: StringName in odds:
			r -= odds[k]
			if r <= 0.0:
				out.append(k)
				odds.erase(k)
				break
	return out


func _add_light(to: Node2D, color: Color, energy: float, light_scale: float) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = Art.tex("light")
	l.color = color
	l.energy = energy
	l.texture_scale = light_scale
	to.add_child(l)
	return l


func _hang_lamps(depth: int, count: int) -> void:
	var r := room.rect
	for i in count:
		var x := r.position.x + r.size.x * (i + 0.5) / count
		x = floorf(x / 16.0) * 16.0 + 8.0
		if doors.any(func(d: Door) -> bool: return absf(d.position.x - x) < 26.0):
			x += 32.0
		var s := Art.sprite("lamp", 2, false, false)
		s.position = Vector2(x, r.position.y - 22)  # hangs from its hook, so it can swing
		s.offset.y = 11
		_stage.add_child(s)
		_stage.move_child(s, _chain.get_index())
		_lamps.append(_add_light(s, LAMP_TONE[depth], LAMP_POWER[depth], 0.8))
		_lamps[-1].position.y = 11


# ---------------------------------------------------------------------- step
func _physics_process(dt: float) -> void:
	if player == null:
		return
	_shake = move_toward(_shake, 0.0, dt * (6.0 + _shake * 6.0))
	_fade_gloom(dt)
	_stop_rest -= dt
	if _freeze > 0.0:
		_freeze -= dt
		_place_camera(dt)
		return
	if _slow > 0.0:
		_slow -= dt
		dt *= 0.3
	if not over:
		Game.run.time += dt
		_rest_whale(dt)
		room_time += dt
	for i in range(_delayed.size() - 1, -1, -1):
		_delayed[i][0] -= dt
	var due := _delayed.filter(func(d: Array) -> bool: return d[0] <= 0.0)
	_delayed = _delayed.filter(func(d: Array) -> bool: return d[0] > 0.0)
	for d: Array in due:
		(d[1] as Callable).call()
	if player == null:  # one of them ended the room
		return

	room.update_flow(player.global_position)
	terrain.tick(dt)
	player.tick(dt)
	player.anchor.tick(dt)
	_tick_rising(dt)
	for e: Enemy in enemies.duplicate():
		if not e.dead:
			fx.hurry = Hex.HURRY if Game.run.curse == &"frenzy" and Waves.COST.has(e.kind) else 1.0  # a boss and its parts keep their own time
			e.tick(dt * fx.hurry)
	fx.hurry = 1.0
	_spread_out()
	bullets.tick(dt)
	gear.tick(dt)
	hex.tick(dt)
	_tick_list(_props, dt)
	_tick_list(_pickups, dt)
	_tick_list(_bombs, dt)
	for d in doors:
		d.tick(dt)
	if shop:
		shop.tick(dt)
	if lobby:
		lobby.tick(dt)
	fx.tick(dt)
	_run_waves(dt)
	_beat(dt)
	_tick_hints(dt)
	_chain.queue_redraw()
	for l in _lamps:
		var s: Sprite2D = l.get_parent()
		s.frame = int(room_time * 5.0 + s.position.x) % 2
	_place_camera(dt)


func _tick_list(list: Array, dt: float) -> void:
	for i in range(list.size() - 1, -1, -1):
		if not list[i].gone:
			list[i].tick(dt)
		if list[i].gone:
			if not (list[i] is Pickup and list[i].kind == &"chest"):  # an opened chest stays on show
				list[i].queue_free()
			list.remove_at(i)


func _tick_rising(dt: float) -> void:
	for i in range(_rising.size() - 1, -1, -1):
		var e := _rising[i]
		e.rising -= dt
		var s: Sprite2D = e.get_meta("spot")
		s.frame = clampi(int((1.0 - e.rising / e.get_meta("time")) * 6.0), 0, 5)
		if e.rising <= 0.0:
			s.queue_free()
			_rising.remove_at(i)
			_surface(e)


func _surface(e: Enemy) -> void:
	e.rising = 0.0
	e.visible = true
	e.squash(-0.35)
	enemies.append(e)
	e.queue_redraw()
	Sfx.play(&"spawn", 0.1, -5.0)
	fx.burst(e.global_position, Art.FOAM, 10, 90.0, {rise = 40.0})
	fx.bubbles(e.global_position, 6)


## Keeps a crowd from stacking on one spot.
func _spread_out() -> void:
	for i in enemies.size():
		var a := enemies[i]
		for j in range(i + 1, enemies.size()):
			var b := enemies[j]
			var gap := b.global_position - a.global_position
			var want := (a.radius + b.radius) * 0.95
			var d := gap.length()
			if d < want and not a.gone and not b.gone:
				var push := (gap / d if d > 0.1 else Vector2.RIGHT) * (want - d) * 5.0
				if not a.boss:
					a.jostle -= push
				if not b.boss:
					b.jostle += push


func _run_waves(dt: float) -> void:
	if is_clear and goal:
		goal.idle(dt)
	if is_clear or over or hold_waves:
		return
	if goal:
		goal.tick(dt)
		return
	if not _waves.is_empty():
		_wave_wait -= dt
		var left := enemies.size() + _rising.size()
		if _wave_wait <= 0.0 and left <= int(_wave_size / 3.0):
			var wave: Array = _waves.pop_front()
			_wave_size = wave.size()
			_wave_wait = 1.0
			for w: Dictionary in wave:
				spawn(w.kind, spawn_spot(w.kind), {elite = w.elite})
	elif enemies.is_empty() and _rising.is_empty():
		_finish()


## The room's goal is met: whoever is left goes back under.
func finish_goal() -> void:
	if is_clear or over:
		return
	for e: Enemy in _rising.duplicate():
		call_off(e)
	for e: Enemy in enemies.duplicate():
		if not e.dead:
			e.no_drop = true
			fx.bubbles(e.global_position, 8)
			e.die(Hit.new(&"pit", 0.0))
	goal_changed.emit("", -1.0)
	_finish()


func _finish() -> void:
	is_clear = true
	_slow = 0.35
	bullets.clear()
	hex.rest()
	Game.run.rooms_cleared += 1
	Game.run.brass += 1
	for p in _pickups:
		p.rush = p.kind != &"air"
	cleared.emit()


func _beat(dt: float) -> void:
	var low := Game.run.hp <= 1 and not over
	if low != _muffled:
		_set_muffle(low)
	if low and not is_clear:
		_low_beat -= dt
		if _low_beat <= 0.0:
			_low_beat = 1.3
			Sfx.play(&"low_air", 0.0, -6.0)


func _set_muffle(on: bool) -> void:
	_muffled = on
	Sfx.muffle(on)


# -------------------------------------------------------------------- spawning
## opts: elite, no_drop, instant (skip the bubbling), boss
func spawn(kind: StringName, pos: Vector2, opts := {}) -> Enemy:
	var path := "res://scripts/enemies/%s.gd" % kind
	if not ResourceLoader.exists(path):
		path = "res://scripts/enemies/deckhand.gd"
	var e: Enemy = load(path).new()
	e.position = pos
	e.boss = opts.get("boss", false)
	e.setup(self, kind, opts)
	_actors.add_child(e)
	if opts.get("instant", false):
		_surface(e)
		return e
	e.visible = false
	e.rising = 1.4 if e.boss else RISE_TIME
	e.set_meta("time", e.rising)
	var s := Art.sprite("spawn", 6, false, false)
	s.position = pos + Vector2(0, -4)
	fx.floor_layer.add_child(s)
	e.set_meta("spot", s)
	_rising.append(e)
	return e


## Takes back a spawn that hasn't surfaced yet. False if it is already up.
func call_off(e: Enemy) -> bool:
	if e not in _rising:
		return false
	_rising.erase(e)
	(e.get_meta("spot") as Node2D).queue_free()
	e.queue_free()
	return true


## Somewhere fair for `kind` to come up. Shooters and swimmers may use spots only the zip reaches.
func spawn_spot(kind := &"deckhand") -> Vector2:
	var on_foot := kind in [&"deckhand", &"crab", &"lurker", &"hoplite"]
	var best := room.rect.get_center()
	for i in 40:
		var p := Vector2(randf_range(room.rect.position.x + 14, room.rect.end.x - 14),
			randf_range(room.rect.position.y + 18, room.rect.end.y - 14))
		if not room.fits(p, 11.0) or not room.reachable(p, on_foot) or terrain.crowded(p):
			continue
		var d := p.distance_to(player.global_position)
		if d > 85.0 and d < 280.0:
			return p
		if d > best.distance_to(player.global_position):
			best = p
	return room.nearest_fit(best, 9.0)


func free_spot(near: Vector2, r := 60.0) -> Vector2:
	for i in 24:
		var p := near + Vector2.from_angle(randf() * TAU) * randf_range(r * 0.35, r)
		if room.rect.has_point(p) and room.fits(p, 10.0) and room.reachable(p, true) and not terrain.crowded(p):
			return p
	return room.nearest_fit(near, 10.0)


## Limits how many ordinary enemies swing at the same time.
func may_attack(who: Enemy) -> bool:
	var busy := 0
	for e in enemies:
		if e != who and e.attacking and not e.boss:
			busy += 1
	return busy < 3 + mini(Game.run.tier(), 3)


func enemy_died(e: Enemy, hit: Hit) -> void:
	enemies.erase(e)
	var run := Game.run
	run.kills += 1
	Sfx.play(&"kill")
	fx.burst(e.global_position + Vector2(0, -4), Art.FOAM, 12, 140.0, {dir = hit.dir, spread = 2.6} if hit.dir else {})
	fx.ring(e.global_position, e.radius * 2.2, Art.CREAM, 0.22)
	if hit.kind != &"pit":
		fx.decal(e.global_position, Color(0.06, 0.09, 0.14, 0.4))
	charge(0.012)
	hitstop(0.035)
	hex.died(e, hit)
	var fed := run.curse != &"famine"
	if not e.no_drop:
		if fed:
			drop(&"pearl", e.global_position, e.pearls)
		if e.elite:
			drop(&"brass", e.global_position, 2)
	if e.boss:
		drop(&"brass", e.global_position, 5, 2)
		if fed:
			drop(&"pearl", e.global_position, 20)
		drop(&"air", e.global_position, 2 if run.room < Game.ROOMS_PER_DEPTH - 1 else 1)  # the early ones took the place of a fight that could pay air
		shake(7.0)
		_slow = 0.9
	elif run.stacks(&"leech"):
		if run.kills % (14 if run.stacks(&"leech") == 1 else 7) == 0:
			drop(&"air", e.global_position, 1)


# ----------------------------------------------------------- the idol's bargain
## Counts a room off the curse, before the next one is built.
func _wear_off_curse() -> void:
	var run := Game.run
	if run.curse == &"" or not run.curse_live:
		run.curse_live = run.curse != &""
		return
	run.curse_rooms -= 1
	if run.curse_rooms <= 0:
		run.curse = &""
		run.curse_live = false
		Sfx.play(&"curse_end")


# --------------------------------------------------------------- room rewards
## Pays out what the door promised. Doors open once a chest is dealt with.
func pay_reward(reward: StringName, at := Vector2.INF) -> void:
	if at == Vector2.INF:
		at = goal.pay_spot() if goal else room.rect.get_center()
	var mid := room.nearest_fit(at, 14.0)
	if Game.run.room in PLAIN and Game.run.kind() == &"fight":
		drop(&"air", mid, BREATHER)
	match reward:
		&"pearls":
			for p in drop(&"pearl", mid, 26):
				p.rush = true
			open_doors()
		&"air":
			drop(&"air", mid, 2)
			open_doors()
		_:
			var c := drop(&"chest", mid, 1)[0]
			c.luck = 2.0 if Game.run.room < Game.ROOMS_PER_DEPTH - 1 and reward == &"boss" else {&"elite": 0.8, &"boss": 1.0}.get(reward, 0.0)
			fx.ring(mid, 40.0, Art.GOLD, 0.4)
			fx.burst(mid, Art.GOLD, 14, 90.0)


func open_doors() -> void:
	for d in doors:
		d.open()


func drop(kind: StringName, pos: Vector2, count: int, worth := 1) -> Array[Pickup]:
	var out: Array[Pickup] = []
	if kind == &"air" and Game.run.curse == &"thin":
		fx.text(pos + Vector2(0, -14), "Thin air", Art.LILAC)
		return out
	if kind == &"pearl":
		var due: float = count * PEARLS * (1.0 + 0.3 * Game.run.stacks(&"magpie"))
		count = int(due) + (1 if randf() < fmod(due, 1.0) else 0)
	for i in count:
		var p := Pickup.new()
		p.worth = worth
		p.setup(self, kind, pos)
		p.rush = (is_clear and kind != &"air" and kind != &"chest") or room.pit_at(pos)
		_actors.add_child(p)
		_pickups.append(p)
		out.append(p)
	return out


func drop_bomb(pos: Vector2) -> void:
	var b := Bomb.new()
	b.setup(self, pos)
	_actors.add_child(b)
	_bombs.append(b)


# ----------------------------------------------------------- hitting and space
func touching(a: Vector2, b: Vector2, r: float) -> Array[Enemy]:
	var out: Array[Enemy] = []
	for e in enemies:
		var p := e.global_position
		if not e.gone and Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < r + e.radius:
			out.append(e)
	return out


func enemies_near(pos: Vector2, r: float) -> Array[Enemy]:
	return touching(pos, pos, r)


func hurt_player_circle(pos: Vector2, r: float, source: String) -> bool:
	return hurt_player_segment(pos, pos, r, source)


func hurt_player_segment(a: Vector2, b: Vector2, r: float, source: String) -> bool:
	var p := player.global_position
	var near := Geometry2D.get_closest_point_to_segment(p, a, b)
	if near.distance_to(p) > r + Player.HURT_RADIUS:
		return false
	return player.take_hit(near, source)


func smash_props(pos: Vector2, r: float) -> void:
	for p in _props:
		if not p.gone and p.position.distance_to(pos) < r + 8.0:
			p.smash()


func explode(pos: Vector2, radius: float, damage: float, hurts_player := false, source := "") -> void:
	fx.disc(pos, radius, Art.CREAM, 0.1)
	fx.disc(pos, radius * 0.8, Art.ORANGE, 0.2)
	fx.ring(pos, radius * 1.15, Art.GOLD, 0.3, 3.0)
	fx.burst(pos, Art.ORANGE, 18, 190.0, {life = 0.5, size = 3.0})
	fx.decal(pos, Color(0.02, 0.02, 0.05, 0.5))
	shake(3.0)
	ambience.disturb(pos, radius * 1.8, 1.0)
	ambience.ripple(pos, 1.0)
	smash_props(pos, radius)
	terrain.slam_at(pos, radius)
	for e in enemies_near(pos, radius):
		e.hurt(Hit.new(&"blast", damage, pos.direction_to(e.global_position), 240.0, pos))
	if hurts_player:
		hurt_player_circle(pos, radius - 4.0, source)


## Fills the whale meter.
func charge(amount: float) -> void:
	var run := Game.run
	if run.breach >= 1.0 or over or run.curse == &"calm":
		return
	if run.weakness == &"dread":
		amount *= 0.5
	elif run.weakness == &"outranked":  # she is somebody else's, most of the time
		amount *= 0.65
	run.breach = minf(1.0, run.breach + amount * (1.0 + 0.3 * run.stacks(&"horn")))
	if Breach.can(run):
		_whale_ready()


func _rest_whale(dt: float) -> void:
	var run := Game.run
	if run.whale_wait > 0.0:
		run.whale_wait -= dt
		if Breach.can(run):
			_whale_ready()


func _whale_ready() -> void:
	Sfx.play(&"whale_ready")
	var taken := is_instance_valid(boss) and (boss as Boss).holds_whale()
	fx.text(player.global_position + Vector2(0, -26), "She hears you" if taken else "She's close", Art.MINT, 10, 1.4)
	fx.ring(player.global_position, 46.0, Art.MINT, 0.6)
	if taken:
		_hint(&"whale_back", "{special} calls her back, and she comes up under him", true)
	else:
		_hint(&"whale", "{special} calls the whale up under your aim")


func call_whale(at: Vector2) -> void:
	if is_instance_valid(boss):
		at = (boss as Boss).whale_called(at)
	var whale := Breach.new()
	whale.go(self, at)
	# she goes through rotten planks and sets off mines
	later(Breach.IMPACT, terrain.slam_at.bind(whale.position, Breach.RADIUS * 0.8))


## One short tip, the first time only. `now` is for those that are no use later: they don't wait their turn.
func _hint(id: StringName, text: String, now := false) -> void:
	if String(id) in Game.meta.hints:
		return
	if now:
		_hints.push_front([id, text])
		_hint_left = minf(_hint_left, 0.01)
	else:
		_hints.append([id, text])


func _tick_hints(dt: float) -> void:
	if _hint_left <= 0.0 and _hints.is_empty():
		return
	_hint_left -= dt
	if _hint_left > 0.0:
		return
	prompt.emit("")
	while not _hints.is_empty():
		var h: Array = _hints.pop_front()
		if String(h[0]) in Game.meta.hints:
			continue
		Game.meta.hints.append(String(h[0]))
		Game.save()
		prompt.emit(h[1])
		_hint_left = 5.5
		return


## Calls `what` after some game time; it stops for hitstop, pause and room changes.
func later(seconds: float, what: Callable) -> void:
	_delayed.append([seconds, what])


func player_went_down() -> void:
	over = true
	prompt.emit("")
	_slow = 0.8
	later(1.5, player_died.emit)


func _unhandled_input(event: InputEvent) -> void:
	if shop and player and event.is_action_pressed("interact"):
		shop.buy()
	elif lobby and player and event.is_action_pressed("interact"):
		lobby.use()


# --------------------------------------------------------------- feel and view
func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func hitstop(seconds: float) -> void:
	if seconds < BIG_STOP:
		if _stop_rest > 0.0 and seconds <= _stop_size:
			return
		_stop_rest = seconds * STOP_REST
		_stop_size = seconds
	_freeze = maxf(_freeze, seconds)


## 0 is this depth's usual light, 1 is almost black apart from the diver's lamp.
func set_gloom(amount: float, time := 1.0) -> void:
	_gloom_to = clampf(maxf(amount, _dim), 0.0, 1.0)
	_gloom_rate = absf(_gloom_to - _gloom) / maxf(time, 0.01)


func _fade_gloom(dt: float) -> void:
	if _gloom == _gloom_to:
		return
	_gloom = move_toward(_gloom, _gloom_to, _gloom_rate * dt)
	_light_room()


func _light_room() -> void:
	_helmet.energy = lerpf(HELMET[Game.run.depth], 0.95, _gloom)
	_daylight.color = DAYLIGHT[Game.run.depth].lerp(GLOOM, _gloom)
	for l in _lamps:
		l.energy = LAMP_POWER[Game.run.depth] * (1.0 - _gloom)


func _place_camera(dt: float) -> void:
	var view := get_viewport_rect().size
	var reach := 26.0 if player.device == &"mouse" else 14.0
	var want := player.aim * reach
	if player.device == &"mouse" and not player.brain.is_valid():
		want = ((get_global_mouse_position() - player.global_position) * 0.16).limit_length(reach)
	_look = _look.lerp(want, 1.0 - exp(-5.0 * dt))
	var at := player.global_position + _look + _tilt
	var area := Rect2(Vector2.ZERO, Vector2(room.size) * Room.T).grow(6)
	if Game.run.kind() == &"boss":  # lifts the floor clear of the boss bar
		area.size.y += BAR_ROOM
		if Game.run.depth == Game.TIDE:  # and keeps the king's head and his throne in the picture
			area = area.grow_side(SIDE_TOP, THRONE_ROOM)
	for axis in 2:
		if area.size[axis] <= view[axis]:
			at[axis] = area.get_center()[axis]
		else:
			at[axis] = clampf(at[axis], area.position[axis] + view[axis] / 2.0, area.end[axis] - view[axis] / 2.0)
	_camera.position = at.round()
	var s := _shake * float(Game.settings.shake)
	_camera.offset = Vector2(randf_range(-s, s), randf_range(-s, s)).round()
