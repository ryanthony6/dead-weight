class_name SleeperCoach
## What the dev bot knows about the Sleeper: hide from the gaze, haul through stuck hands, throw at the
## door, stay off the edge. It reads the same warnings a player sees, later the less skilled it is.


## Takes over the bot's controls for one tick. False leaves it to the bot's usual habits.
static func play(bot: Dev.Bot, p: Player) -> bool:
	var s := bot.world.boss as Sleeper
	if s.rift == null or s.dying >= 0.0:
		p.move_input = Vector2.ZERO
		return true
	var here := p.global_position
	bot._look_wait -= bot._dt
	if bot._look_wait <= 0.0:
		bot._look_wait = 0.05 + 0.3 * (1.0 - bot.skill)
		bot._move = _step(bot, s, p)
	p.move_input = bot._move
	var danger := bot._danger(here)
	if danger > 1.2 and bot._dodge_wait <= 0.0 and p.state == Player.NORMAL:
		bot._dodge_wait = 0.4
		if randf() < 0.15 + 0.7 * bot.skill:
			var held := p.anchor.state == Anchor.HELD
			var there := here + (p.move_input if p.move_input else p.aim) * 50.0 if held else p.anchor.global_position
			if bot._danger(there) < danger and not _over_the_edge(bot, here, there):
				p.want_dodge = 0.05
				return true
	if s.changing():
		return true
	_attack(bot, s, p)
	return true


static func _over_the_edge(bot: Dev.Bot, here: Vector2, there: Vector2) -> bool:
	var way := here.direction_to(there)
	for reach: float in [20.0, 40.0, 60.0, 72.0]:
		if bot.world.room.pit_at(here + way * minf(reach, here.distance_to(there) + 22.0)):
			return true
	return false


## Where it would like to throw, and how much it wants to. INF when there is nothing to hit.
static func _target(s: Sleeper, p: Player) -> Vector2:
	var here := p.global_position
	var door := s.rift.seal_gate()
	if door and door.grown >= 0.8 and door.left > 0.35:
		return door.at
	if not s.gone and s.phase != 2:
		return s.global_position
	var best := Vector2.INF
	for h in s.hands:
		if is_instance_valid(h) and not h.gone and (h.state == SleeperHand.STUCK or best == Vector2.INF):
			if best == Vector2.INF or h.global_position.distance_to(here) < best.distance_to(here) or h.state == SleeperHand.STUCK:
				best = h.global_position
	return best


static func _attack(bot: Dev.Bot, s: Sleeper, p: Player) -> void:
	var here := p.global_position
	var a := p.anchor
	if Breach.can(Game.run) and s.breath > 0.4:
		for h in s.hands:
			if is_instance_valid(h) and h.global_position.distance_to(here) < 170.0:
				p.aim = here.direction_to(h.global_position)
				p.want_special = 0.05
				return
	var at := _target(s, p)
	if at == Vector2.INF or bot._wait > 0.0:
		if a.state == Anchor.STUCK and bot._wait <= 0.0:
			p.want_attack = 0.05
		return
	match a.state:
		Anchor.HELD:
			var wobble := randfn(0.0, 0.02 + 0.13 * (1.0 - bot.skill))
			p.aim = here.direction_to(at + Vector2(0, 4)).rotated(wobble)
			if here.distance_to(at) < Anchor.REACH * Game.ANCHORS[Game.run.anchor].range * 1.05 and bot.world.room.sees(here, at):
				p.want_attack = 0.05
		Anchor.STUCK:
			p.want_attack = 0.05


static func _step(bot: Dev.Bot, s: Sleeper, p: Player) -> Vector2:
	var here := p.global_position
	var room := bot.world.room
	var goal := Vector2.INF
	var pull := 1.0
	if s.gaze.busy():
		# somewhere behind a pillar, once it has noticed
		if not s.gaze.sheltered(here) and s.gaze.warning_left() < 0.6 + 1.2 * bot.skill:
			goal = s.gaze.shelter(here)
			pull = 3.0
		elif s.gaze.sheltered(here):
			goal = here
			pull = 2.0
	if goal == Vector2.INF:
		var at := _target(s, p)
		if at != Vector2.INF:
			goal = at + (here - at).normalized() * 74.0
			if s.phase == 3:
				goal = Vector2(at.x, at.y + 60.0) + Vector2((here.x - at.x) * 0.4, 0)
	var best := Vector2.ZERO
	var score := INF
	for i in 17:
		var dir := Vector2.ZERO if i == 16 else Vector2.from_angle(i * TAU / 16.0)
		var at := here + dir * 22.0
		if i < 16 and not room.fits(here + dir * 12.0, 6.0) and not (s.rift.folded and absf(dir.x) > 0.7):
			continue
		if i < 16 and room.pit_at(at + dir * 6.0):
			continue
		var cost := bot._danger(at) * 3.0 + bot._danger(here + dir * 9.0)
		if goal != Vector2.INF:
			cost += at.distance_to(goal) / 55.0 * pull
		if not room.rect.grow(-26.0).has_point(at):
			cost += 0.35
		cost -= dir.dot(p.velocity.normalized()) * 0.12
		if cost < score:
			score = cost
			best = dir
	if s.gaze.busy() and goal != Vector2.INF and bot._danger(here) < 1.0 and here.distance_to(goal) > 14.0:
		best = bot._walk_to(p, goal)
	return best


## Extra danger at a spot that the usual warnings don't cover.
static func peril(s: Sleeper, at: Vector2) -> float:
	if s.rift == null:
		return 0.0
	var d := s.dreams.peril(at) + s.nightmare.peril(at)
	if s.gaze.caught(at):
		d += 2.0
	elif s.gaze.state == Gaze.SWEEP and not s.gaze.sheltered(at):
		var off := angle_difference(s.gaze.angle, s.gaze.eye.angle_to_point(at)) * s.gaze._way
		if off > 0.0 and off < 0.45:
			d += 1.5
	for h in s.hands:
		if is_instance_valid(h) and h.state in [&"hover", &"drop"] and h.global_position.distance_to(at) < SleeperHand.BLOW + 6.0:
			d += 0.7
	return d
