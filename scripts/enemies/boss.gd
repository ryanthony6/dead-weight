class_name Boss
extends Enemy
## What the bosses share: phases, picking the next move, helpers, an answer to being hugged, and taking
## a while to die. Game.BOSSES has their names and the weakness each one lays on the diver.

const HUG_TELL := 0.42  ## warning before a boss throws someone off
const HIDE := 0.9  ## what gets through to a boss in its last phase
const STUN := 0.4  ## how much of a stun a boss sits out, whoever or whatever dealt it

var cuts := [0.66, 0.33]  ## health fractions that start phase 2 and 3
var phase := 1
var state := &"start"
var timer := 1.0
var dying := -1.0  ## seconds since the killing blow
var death_time := 1.7
var helpers: Array[Enemy] = []
var hardens := true  ## takes less in its last phase; off for those with armour of their own
var gasps := true  ## leaves 1 air behind with every phase that is broken
var blows_up := true  ## goes out with a bang; off for whoever just leaves

var hug_reach := 24.0  ## this far past its own size counts as too close; 0 turns it off
var hug_blast := 34.0  ## how far past its own size the answer reaches
var hug_patience := 0.8
var _stunned := 0.0  ## what was left of a stun a tick ago
var _hug := 0.0
var _hug_blow := -1.0  ## seconds until it lands
var _hug_at := Vector2.ZERO
var _last := &""
var _final: Hit
var _boom := 0.0


# ------------------------------------------------------------ for subclasses
func on_phase(_n: int) -> void:
	pass


## Extra movement while going down.
func sink(_dt: float) -> void:
	pass


## False while it is stunned, away or showing off: no answer to being hugged then.
func can_shrug() -> bool:
	return true


## The moment it throws the diver off, for looks. The damage is done already.
func on_shrug() -> void:
	squash(0.16)


## For the dev bot: extra danger at a spot, beyond the warnings on the floor.
func peril(_at: Vector2) -> float:
	return 0.0


## For the dev bot: {at: where to throw, stand: where to be, pull: how badly, wait: don't throw now, haul: do haul now,
## whale: call her here even though the boss itself is out of reach}.
func advice(_p: Player) -> Dictionary:
	return {}


## Whether the diver's whale answers to this boss just now. The meter then fills to win her back.
func holds_whale() -> bool:
	return false


## She has been called back. Returns where she comes up.
func whale_called(at: Vector2) -> Vector2:
	return at


## False while a call would be wasted on somebody who can't be hurt.
func whale_may_come() -> bool:
	return true


## Blood in the water: the Countess lives off what she takes.
func feed(from: Vector2) -> void:
	if dying >= 0.0 or hp >= max_hp:
		return
	hp = minf(max_hp, hp + max_hp * 0.02)
	world.fx.bolt(from, global_position, Art.RED)
	world.fx.text(global_position + Vector2(0, -44), "Drinks", Art.CORAL)


func enter(next: StringName, seconds: float) -> void:
	state = next
	timer = seconds


## Random move from the pool, never the same twice in a row.
func pick(pool: Array) -> StringName:
	var fresh_ones := pool.filter(func(m: StringName) -> bool: return m != _last)
	_last = (fresh_ones if not fresh_ones.is_empty() else pool).pick_random()
	return _last


## How far a body of radius r can travel before it meets a wall.
func run_length(from: Vector2, dir: Vector2, most: float, r := 14.0) -> float:
	var d := 0.0
	while d < most and not world.room.wall_at(from + dir * (d + r)):
		d += 4.0
	return minf(d, most)


## Where the diver will be in a moment, as far as walls allow.
func lead(seconds: float) -> Vector2:
	var p := world.player
	var step := (p.velocity * seconds).limit_length(70.0) if p.state == Player.NORMAL else Vector2.ZERO  # a roll says nothing
	return p.global_position + step if world.room.line_clear(p.global_position, p.global_position + step) else p.global_position


func call_helper(who: StringName, at: Vector2) -> void:
	var e := world.spawn(who, world.free_spot(at, 60.0), {no_drop = true})
	if e:
		helpers.append(e)


func helpers_alive() -> int:
	for i in range(helpers.size() - 1, -1, -1):
		var e: Variant = helpers[i]
		if not is_instance_valid(e) or e.dead:
			helpers.remove_at(i)
	return helpers.size()


# --------------------------------------------------------------------- engine
func hurt(hit: Hit) -> bool:
	if hardens and phase == 3:
		hit.damage *= HIDE
	if dying >= 0.0 or not super(hit):
		return false
	_flash = 0.45  # something this big going fully white on every hit is hard on the eyes
	check_phase()
	return true


func check_phase() -> void:
	if dying < 0.0 and phase < 3 and hp <= max_hp * cuts[phase - 1]:
		phase += 1
		on_phase(phase)
		if gasps:
			world.drop(&"air", world.free_spot(global_position, 60.0), 1)


func die(hit: Hit) -> void:
	if dying >= 0.0:
		return
	dying = 0.0
	gone = true
	Game.run.weakness = &""
	if kind not in Game.run.beaten:
		Game.run.beaten.append(kind)
	world.fx.cancel(warning)
	_final = hit
	hp = 0.0
	touch = false
	velocity = Vector2.ZERO
	world.bullets.clear()
	world.hitstop(0.25)
	world.shake(6.0)
	Sfx.stop_music(0.6)
	if blows_up:
		Sfx.play(&"boss_die")
	helpers_alive()
	for e in helpers:
		if not world.call_off(e):
			e.die(Hit.new(&"blast", 0.0))
	helpers.clear()


func tick(dt: float) -> void:
	if dying < 0.0:
		if stun > _stunned:  # a new one, from the whale, a wall or a snare
			stun = maxf(_stunned, stun * STUN)
		super(dt)
		_stunned = stun
		if dying < 0.0:
			_make_room()
			_mind_hugs(dt)
		return
	age += dt
	dying += dt
	_flash = maxf(0.0, _flash - dt * 7.0)
	go_down(dt)
	_paint()
	if blows_up:
		sprite.position.x += sin(age * 80.0) * 2.0
	if dying >= death_time and not blows_up:
		super.die(_final)
	elif dying >= death_time:
		world.fx.disc(global_position, 90.0, Color.WHITE, 0.3)
		world.fx.ring(global_position, 130.0, Art.CREAM, 0.6, 5.0)
		world.fx.burst(global_position, Art.GOLD, 40, 220.0, {life = 0.9})
		world.shake(6.0)
		super.die(_final)


## What the last seconds look like.
func go_down(dt: float) -> void:
	_boom -= dt
	if _boom <= 0.0:
		_boom = lerpf(0.2, 0.07, dying / death_time)
		var at := global_position + Vector2(randf_range(-1, 1), randf_range(-1.6, 0.6)) * radius
		world.fx.disc(at, randf_range(10, 20), Art.CREAM)
		world.fx.burst(at, [Art.ORANGE, Art.GOLD, Art.CREAM].pick_random(), 8, 130.0)
		world.shake(2.0 + 2.0 * dying / death_time)
		_flash = 0.5
		if randf() < 0.5:
			Sfx.play(&"burst", 0.2, -5.0)
	sink(dt)


## Whoever stays right next to it gets a short warning and then a blow, whatever else it is doing.
func _mind_hugs(dt: float) -> void:
	if hug_reach <= 0.0:
		return
	if _hug_blow >= 0.0:
		_hug_blow -= dt
		if _hug_blow < 0.0:
			_hug = 0.0
			var r := radius + hug_blast
			world.fx.ring(_hug_at, r, Art.CREAM, 0.25, 4.0)
			world.fx.burst(_hug_at, Art.CREAM, 16, 170.0)
			world.shake(3.0)
			Sfx.play(&"smack", 0.05, 0.0, 0.7)
			world.hurt_player_circle(_hug_at, r - 2.0, title)
			if world.player.global_position.distance_to(_hug_at) < r + 6.0:
				world.player.velocity = _hug_at.direction_to(world.player.global_position) * 330.0
			on_shrug()
		return
	var near := not gone and stun <= 0.0 and can_shrug() and to_player().length() < radius + hug_reach
	_hug = _hug + dt if near else maxf(0.0, _hug - dt * 0.5)
	if _hug > hug_patience:
		_hug_blow = HUG_TELL
		_hug_at = global_position
		world.fx.warn_circle(_hug_at, radius + hug_blast, HUG_TELL)
		Sfx.play(&"clam_open", 0.05, -4.0, 1.3)


## Bosses don't hurt just by standing there; they shove you aside instead.
func _make_room() -> void:
	var d := to_player()
	if not touch and d.length() < radius + 5.0:
		var out := d.normalized() if d.length() > 1.0 else Vector2.DOWN
		world.player.shove += out * 130.0
