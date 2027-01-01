class_name Enemy
extends CharacterBody2D
## Base for everything that fights the diver. Subclasses override ready_up() and think().

signal died(enemy: Enemy)

const SMACK_SPEED := 75.0  ## knockback speed at which hitting a wall hurts
const TOUGHER := [1.0, 1.1, 1.2, 1.2, 1.2]  ## health of the ordinary crew, per tier, to keep up with the charms by then

var world: World
var kind: StringName
var title := "something"  ## finishes the line "Killed by ..."
var max_hp := 20.0
var hp := 20.0
var radius := 8.0
var speed := 40.0
var weight := 1.0
var touch := true
var flying := false
var boss := false
var elite := false
var no_drop := false
var pearls := 1
var attacking := false  ## set while swinging; world.may_attack() limits how many do it at once

var stun := 0.0
var chill := 0.0
var burn := 0.0
var warded := false
var facing := Vector2.RIGHT
var knock := Vector2.ZERO
var drift := Vector2.ZERO  ## outside pull for this tick, in px/s
var age := 0.0
var rising := 0.0  ## seconds until it finishes surfacing; harmless and untouchable until then
var fresh := true  ## not hurt yet, for Cheap Shot
var dead := false
var warning: Fx.Mark  ## its attack marking on the floor; removed if it dies first
var gone := false  ## out of reach right now (burrowed, mid-hop, dying); still counts as alive
var jostle := Vector2.ZERO  ## shoving from the crowd; unlike drift it never pushes anyone into a pit
var tripped := 0.0  ## seconds left lying on the floor
var falling := 0.0  ## seconds left of dropping into a pit

var sprite: Sprite2D
var ward_sprite: Sprite2D
var _flash := 0.0
var _burn_tick := 0.0
var _touch_time := 0.0
var _smacked := false
var _squash := 0.0


# ------------------------------------------------------------ for subclasses
## Set stats and call set_sprite() here.
func ready_up() -> void:
	pass


## Called every tick while awake. Set `velocity`, change state, start attacks.
func think(_dt: float) -> void:
	pass


## Return true to shrug a hit off completely.
func blocks(_hit: Hit) -> bool:
	return false


func on_death() -> void:
	pass


func set_sprite(sheet: String, frames: int, offset := Vector2(0, -6)) -> void:
	sprite = Art.sprite(sheet, frames, true)
	sprite.offset = offset
	add_child(sprite)


## Cycles frames first..first+count-1 at fps.
func animate(first: int, count: int, fps: float) -> void:
	sprite.frame = first + int(age * fps) % count


func face(dir: Vector2) -> void:
	if dir.length_squared() > 0.01:
		facing = dir.normalized()
		if absf(dir.x) > 0.05:
			sprite.flip_h = dir.x < 0


func to_player() -> Vector2:
	return world.player.global_position - global_position


## Direction to walk: straight when the way is clear, else along the flow field.
func path_dir() -> Vector2:
	var d := to_player()
	if flying or world.room.line_clear(global_position, world.player.global_position):
		return d.normalized()
	var f := world.room.flow_dir(global_position)
	return f if f != Vector2.ZERO else d.normalized()


func squash(amount := 0.3) -> void:
	_squash = amount


# --------------------------------------------------------------------- engine
func setup(w: World, k: StringName, opts: Dictionary) -> void:
	world = w
	kind = k
	elite = opts.get("elite", false)
	no_drop = opts.get("no_drop", false)
	collision_layer = 0
	collision_mask = 1
	ready_up()
	var scale_hp: float = 1.0 + 0.15 * Game.run.strength()
	if boss:
		scale_hp = 1.0
	elif Waves.COST.has(k):
		scale_hp *= TOUGHER[Game.run.tier()]
	if elite:
		scale_hp *= 2.0
		speed *= 1.12
		pearls += 3
		title = "an elite " + title.trim_prefix("a ").trim_prefix("an ")
	max_hp = roundf(max_hp * scale_hp)
	hp = max_hp
	var shape := CircleShape2D.new()
	shape.radius = minf(radius, 7.0) if not boss else minf(radius, 15.0)
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)
	if sprite == null:
		set_sprite("deckhand", 6)
	if elite:
		sprite.material.set_shader_parameter("rim", Art.GOLD)
	elif Game.run.depth >= 2 and Game.run.depth != Game.ATLANTIS and not boss:  # the trench floor is dark; keep them readable
		sprite.material.set_shader_parameter("rim", Color("565a94"))


func _draw() -> void:
	# soft shadow under the feet
	if rising <= 0.0 and falling <= 0.0:
		draw_set_transform(Vector2(0, 3), 0.0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, radius * 1.05, Color(Art.INK, 0.4))


func tick(dt: float) -> void:
	age += dt
	if falling > 0.0:
		_fall(dt)
		return
	stun = maxf(0.0, stun - dt)
	tripped = maxf(0.0, tripped - dt)
	chill = maxf(0.0, chill - dt)
	_flash = maxf(0.0, _flash - dt * 7.0)
	_squash = move_toward(_squash, 0.0, dt * 2.2)
	if burn > 0.0:
		burn -= dt
		_burn_tick -= dt
		if _burn_tick <= 0.0:
			_burn_tick = 0.5
			world.fx.burst(global_position, Art.ORANGE, 4, 40.0, {rise = 80.0})
			hurt(Hit.new(&"burn", 3.0 * Game.run.stacks(&"powder")))
			if hp <= 0.0:  # a boss takes a while to be dead
				return
	if stun <= 0.0:
		think(dt)
		if dead:
			return
	else:
		velocity = Vector2.ZERO
	var pace := 1.0 if chill <= 0.0 else 0.7
	var steps := _mind_the_gap(velocity * pace + jostle, dt)
	var tow := world.terrain.push_at(global_position, flying) if weight < 50.0 and not gone else Vector2.ZERO
	_move((steps + knock + drift + tow) * dt)
	drift = Vector2.ZERO
	jostle = Vector2.ZERO
	if world.room.pit_at(global_position) and world.terrain.catches(self):
		_start_falling()
		return
	knock = knock.move_toward(Vector2.ZERO, (260.0 + knock.length() * 4.0) * dt)
	_check_touch(dt)
	_paint()


## Nobody walks into a pit by choice. A lunge is another matter.
func _mind_the_gap(v: Vector2, dt: float) -> Vector2:
	if not world.room.has_pits or attacking or not world.terrain.catches(self):
		return v
	var ahead := v * dt + v.normalized() * 5.0
	if not world.room.pit_at(global_position + ahead):
		return v
	if not world.room.pit_at(global_position + Vector2(ahead.x, 0)):
		return Vector2(v.x, 0)
	if not world.room.pit_at(global_position + Vector2(0, ahead.y)):
		return Vector2(0, v.y)
	return Vector2.ZERO


func _start_falling() -> void:
	falling = 0.4
	gone = true
	attacking = false
	Sfx.play(&"overboard", 0.08, -2.0)


func _fall(dt: float) -> void:
	falling -= dt
	var k := clampf(falling / 0.4, 0.0, 1.0)
	var c := world.room.centre(world.room.cell(global_position))
	global_position = global_position.lerp(c, 1.0 - exp(-9.0 * dt))
	sprite.scale = Vector2.ONE * maxf(0.05, k)
	sprite.rotation += dt * 5.0
	sprite.position.y += 26.0 * dt
	sprite.modulate = Color(k, k, k, minf(1.0, k * 3.0))
	if falling <= 0.0:
		world.terrain.swallow(self)


func _move(motion: Vector2) -> void:
	for i in 3:
		var c := move_and_collide(motion)
		if c == null:
			return
		if knock.length() > SMACK_SPEED and knock.normalized().dot(c.get_normal()) < -0.55 and not _smacked:
			_smack(c.get_position())
			return
		motion = c.get_remainder().slide(c.get_normal())


func _smack(at: Vector2) -> void:
	_smacked = true
	var dmg := 7.0 + knock.length() * 0.02
	dmg *= 1.0 + Game.run.stacks(&"crusher")
	knock = -knock * 0.25
	stun = maxf(stun, 0.45)
	world.fx.burst(at, Art.CREAM, 8, 110.0)
	world.fx.ring(at, 14.0, Art.CREAM, 0.2)
	world.shake(1.6)
	Sfx.play(&"smack")
	world.smash_props(at, 12.0)
	hurt(Hit.new(&"wall", dmg, Vector2.ZERO, 0.0, at))


func _check_touch(dt: float) -> void:
	var p := world.player
	if touch and not gone and stun <= 0.0 and knock.length() < 60.0 \
			and global_position.distance_to(p.global_position) < radius + p.HURT_RADIUS:
		_touch_time += dt
		if _touch_time > 0.07:  # brushing past is forgiven
			p.take_hit(global_position, title)
	else:
		_touch_time = 0.0


func _paint() -> void:
	var m: ShaderMaterial = sprite.material
	m.set_shader_parameter("flash", _flash)
	var tint := Color(0, 0, 0, 0)
	if burn > 0.0:
		tint = Color(Art.ORANGE, 0.3 + 0.15 * sin(age * 30.0))
	elif chill > 0.0:
		tint = Color(Art.SKY, 0.45)
	m.set_shader_parameter("tint", tint)
	sprite.scale = Vector2(1.0 + _squash, 1.0 - _squash)
	sprite.position.x = sin(age * 70.0) * 1.2 if stun > 0.05 else 0.0
	sprite.rotation = 1.35 * minf(1.0, tripped * 7.0) * (-1.0 if sprite.flip_h else 1.0)
	if warded and ward_sprite == null:
		ward_sprite = Art.sprite("ward", 2, false, false)
		ward_sprite.position = Vector2(0, -5)
		add_child(ward_sprite)
	if ward_sprite:
		ward_sprite.visible = warded
		ward_sprite.frame = int(age * 4.0) % 2


## Applies a blow. False means it was blocked and did nothing.
func hurt(hit: Hit) -> bool:
	if dead or rising > 0.0:
		return false
	if hit.kind not in [&"burn", &"wall", &"whale"]:  # the whale goes through wards and shields
		if warded or (not hit.pierce and blocks(hit)):
			world.fx.burst(hit.from.lerp(global_position, 0.7), Art.SILVER, 6, 90.0)
			Sfx.play(&"block")
			return false
	fresh = false
	hp -= hit.damage
	_flash = 1.0
	_squash = 0.28 if not boss else 0.05
	if hit.push > 0.0:
		knock = hit.dir * hit.push / weight
		_smacked = false
		stun = maxf(stun, 0.0 if boss else 0.16)
	var color := Color.WHITE
	match hit.kind:
		&"burn": color = Art.ORANGE
		&"bolt": color = Color("fdeea0")
		&"chain": color = Art.SILVER
		&"wall": color = Art.CORAL
	world.fx.number(global_position, hit.damage, Art.GOLD if hit.heave else color, hit.heave)
	if hp <= 0.0:
		die(hit)
	return true


func die(hit: Hit) -> void:
	if dead:
		return
	dead = true
	world.fx.cancel(warning)
	on_death()
	world.enemy_died(self, hit)
	died.emit(self)
	queue_free()
