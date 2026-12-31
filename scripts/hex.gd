class_name Hex
extends RefCounted
## The two curses that strike by themselves: the dead that burst and the Eye. The others are looked up where they matter:
## murk, crew, thin and famine in World, Waves, Shop and Terrain, frenzy in World and Bullets, tithe in Player, calm in Breach.

const HURRY := 1.2  ## frenzy: how much faster the crew and all shots are
const TITHE := 5  ## pearls
const BURST := 26.0  ## the diver is hit up to this far from the middle
const BURST_TIME := 0.9
const EYE := 28.0
const LEDGE := 22.0  ## both of them where there are pits, so there is still floor to step to
const EYE_TIME := 0.95
const EYE_EVERY := 7.0
const EYE_BOSS := 11.0  ## a boss is enough to look at

var world: World
var _wait := 4.0
var _marks: Array[Fx.Mark] = []


func _init(w: World) -> void:
	world = w


func tick(dt: float) -> void:
	if Game.run.curse != &"eye" or world.is_clear or world.over or world.hold_waves:
		return
	_wait -= dt
	if _wait > 0.0:
		return
	var at := world.player.global_position
	if _busy(at) or not _way_out(at, EYE):
		_wait = 0.25
		return
	_wait = EYE_BOSS if is_instance_valid(world.boss) else EYE_EVERY
	Sfx.play(&"eye_turn", 0.0, -3.0)
	_strike(at, EYE, EYE_TIME, "the Eye")


## It never strikes into something else that is about to land there.
func _busy(at: Vector2) -> bool:
	for m in world.fx._shapes:
		if (m.kind == &"circle" and m.a.distance_to(at) < m.radius + 45.0) \
				or (m.kind == &"line" and Feature.near_segment(at, m.a, m.b) < m.width / 2.0 + 45.0):
			return true
	return is_instance_valid(world.boss) and (world.boss as Boss).peril(at) > 0.5


func died(e: Enemy, hit: Hit) -> void:
	if Game.run.curse != &"vengeful" or e.boss or hit.kind == &"pit" or world.is_clear or world.room.pit_at(e.global_position):
		return
	if is_instance_valid(world.boss) and (world.boss as Boss).dying >= 0.0:  # they go down with their master
		return
	if _way_out(e.global_position, BURST):
		_strike(e.global_position, BURST, BURST_TIME, "the restless dead")


func _reach(r: float) -> float:
	return LEDGE if world.room.has_pits else r


## Whether the diver can step clear of a circle round `at`. On the smallest ledges there is nowhere to go.
func _way_out(at: Vector2, r: float) -> bool:
	var here := world.player.global_position
	for i in 12:
		var to := here
		var step := Vector2.from_angle(i * TAU / 12.0) * 6.0
		for k in 11:
			if to.distance_to(at) > _reach(r):
				return true
			if not world.room.fits(to + step, 3.0):
				break
			to += step
	return false


func _strike(at: Vector2, r: float, time: float, who: String) -> void:
	var mark := world.fx.warn_circle(at, _reach(r), time)
	mark.life = time  # not hurried along with the crew
	_marks.append(mark)
	world.later(time, _land.bind(mark, who))


func _land(mark: Fx.Mark, who: String) -> void:
	if mark not in _marks:
		return
	_marks.erase(mark)
	var at := mark.a
	world.fx.disc(at, mark.radius, Art.LILAC, 0.14)
	world.fx.ring(at, mark.radius + 6.0, Art.LILAC, 0.3, 3.0)
	world.fx.burst(at, Art.LILAC, 14, 150.0)
	world.shake(2.0)
	Sfx.play(&"burst", 0.08, -2.0, 0.8)
	world.hurt_player_circle(at, mark.radius - Player.HURT_RADIUS, who)


## The room is won: nothing more lands.
func rest() -> void:
	for m in _marks:
		world.fx.cancel(m)
	_marks.clear()
