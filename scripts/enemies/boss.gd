class_name Boss
extends Enemy
## What the bosses share: phases, picking the next move, helpers, and taking a while to die.

var cuts := [0.66, 0.33]  ## health fractions that start phase 2 and 3
var phase := 1
var state := &"start"
var timer := 1.0
var dying := -1.0  ## seconds since the killing blow
var death_time := 1.7
var helpers: Array[Enemy] = []

var _last := &""
var _final: Hit
var _boom := 0.0


# ------------------------------------------------------------ for subclasses
func on_phase(_n: int) -> void:
	pass


## Extra movement while going down.
func sink(_dt: float) -> void:
	pass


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
	if dying >= 0.0 or not super(hit):
		return false
	_flash = 0.45  # something this big going fully white on every hit is hard on the eyes
	check_phase()
	return true


func check_phase() -> void:
	if dying < 0.0 and phase < 3 and hp <= max_hp * cuts[phase - 1]:
		phase += 1
		on_phase(phase)


func die(hit: Hit) -> void:
	if dying >= 0.0:
		return
	dying = 0.0
	gone = true
	_final = hit
	hp = 0.0
	touch = false
	velocity = Vector2.ZERO
	world.bullets.clear()
	world.hitstop(0.25)
	world.shake(6.0)
	Sfx.stop_music(0.6)
	Sfx.play(&"boss_die")
	helpers_alive()
	for e in helpers:
		if not world.call_off(e):
			e.die(Hit.new(&"blast", 0.0))
	helpers.clear()


func tick(dt: float) -> void:
	if dying < 0.0:
		super(dt)
		if dying < 0.0:
			_make_room()
		return
	age += dt
	dying += dt
	_flash = maxf(0.0, _flash - dt * 7.0)
	go_down(dt)
	_paint()
	sprite.position.x += sin(age * 80.0) * 2.0
	if dying >= death_time:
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


## Bosses don't hurt just by standing there; they shove you aside instead.
func _make_room() -> void:
	var d := to_player()
	if not touch and d.length() < radius + 5.0:
		var out := d.normalized() if d.length() > 1.0 else Vector2.DOWN
		world.player.shove += out * 130.0
