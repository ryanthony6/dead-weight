class_name SleeperHand
extends Enemy
## One hand of the Sleeper. It has no health of its own; whatever hurts it hurts the head.
## After a blow it is stuck in the floor for a moment. Haul the anchor through it then and it slips.

const LIFT := 78.0  ## how high it hangs before a slam
const BLOW := 32.0  ## radius of a slam
const LANE := 42.0  ## width of a rake or a clap
const REACH_IN := 22.0  ## how far from the side walls a rake starts

const GRIP := &"grip"
const STUCK := &"stuck"

var head: Boss
var side := 1.0  ## 1 is the hand on the right of the screen
var home := Vector2.ZERO
var state := GRIP
var timer := 0.0
var span := 1.0
var high := 0.0
var hold := 2  ## hauls it takes to pull it loose
var pace := 1.0
var stay := 1.3  ## how long it is stuck after a blow
var soft_grip := 0.35  ## share of damage while it just holds the edge
var again := 0  ## blows left in a pounding
var glyphs := 0  ## bullets thrown up by a blow
var pillar: Pillar  ## the one it is about to break

var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _lift_to := Vector2.ZERO
var _then := &""
var _mark: Fx.Mark


func ready_up() -> void:
	title = "the Sleeper"
	max_hp = 1.0
	radius = 21.0
	weight = 5000.0
	touch = false
	flying = true
	pearls = 0
	collision_mask = 0
	set_sprite("sleeper_hand", 5, Vector2(0, -20))


func begin(owner_head: Boss, which: float, at: Vector2) -> void:
	head = owner_head
	side = which
	home = at
	global_position = at
	sprite.flip_h = side < 0.0


func idle() -> bool:
	return state == GRIP


func _enter(next: StringName, seconds: float) -> void:
	state = next
	span = maxf(seconds / pace, 0.01)
	timer = span


func progress() -> float:
	return clampf(1.0 - timer / span, 0.0, 1.0)


# ------------------------------------------------------------------- orders
## Follows the diver from above, stops, comes down. `times` blows in a row.
func slam(times := 1) -> void:
	again = times - 1
	pillar = null
	_rise_to(_on_floor(world.player.global_position), &"hover", 0.45)


## Comes down on a pillar, and on anyone still hiding behind it.
func crush(what: Pillar) -> void:
	again = 0
	pillar = what
	what.doom()
	_rise_to(what.position, &"poise", 0.5)


## Drags itself across the whole room at the height the diver is standing.
func rake() -> void:
	var r := world.room.rect
	var y := clampf(world.player.global_position.y, world_floor() + 18.0, r.end.y - 16.0)
	var x := r.end.x - REACH_IN if side > 0.0 else r.position.x + REACH_IN
	_to = Vector2(r.position.x + REACH_IN if side > 0.0 else r.end.x - REACH_IN, y)
	_rise_to(Vector2(x, y), &"plant", 0.55)


## Half of a clap. The head sends both hands to the same height.
func clap(y: float, meet_x: float) -> void:
	var r := world.room.rect
	_to = Vector2(meet_x + side * 16.0, y)
	_rise_to(Vector2(r.end.x - REACH_IN if side > 0.0 else r.position.x + REACH_IN, y), &"cup", 0.5)


func let_go() -> void:
	world.fx.cancel(_mark)
	_from = global_position
	_enter(&"home", 0.5)


## The head has been dragged down; both hands lie where they are.
func go_limp(seconds: float) -> void:
	world.fx.cancel(_mark)
	high = 0.0
	hold = 2
	_enter(&"limp", seconds * pace)


func world_floor() -> float:
	return head.call(&"floor_top")


func _rise_to(at: Vector2, then: StringName, seconds: float) -> void:
	_from = global_position
	_lift_to = at
	_then = then
	_enter(&"lift", seconds)
	squash(-0.15)


# -------------------------------------------------------------------- moving
func think(dt: float) -> void:
	timer -= dt
	velocity = Vector2.ZERO
	var k := progress()
	attacking = state in [&"drop", &"sweep", &"close"]
	gone = high > 14.0 or head.call(&"changing")
	match state:
		GRIP:
			sprite.frame = 0
			high = 0.0
			global_position = home + Vector2(sin(age * 1.1 + side) * 2.0, 0)
		&"lift":
			sprite.frame = 1
			high = LIFT * ease(k, 0.45)
			global_position = _from.lerp(_lift_to, smoothstep(0.1, 1.0, k))
			if timer <= 0.0:
				_lifted()
		&"hover":
			high = LIFT + sin(age * 9.0) * 2.0
			var want := world.player.global_position + world.player.velocity * 0.12
			global_position = global_position.move_toward(_on_floor(want), 175.0 * pace * dt)
			if timer <= 0.0:
				_poise(0.5)
		&"poise":
			high = LIFT + 8.0 * sin(k * PI * 0.5)
			if timer <= 0.0:
				_enter(&"drop", 0.1 * pace)
		&"drop":
			sprite.frame = 2
			high = LIFT * (1.0 - k)
			if timer <= 0.0:
				_land()
		&"plant":  # rests at the side, claws out
			sprite.frame = 3
			high = 0.0
			sprite.offset.x = randf_range(-1.0, 1.0)
			if timer <= 0.0:
				sprite.offset.x = 0.0
				_from = global_position
				_enter(&"sweep", 0.74)
				Sfx.play(&"hand_rake")
		&"sweep":
			sprite.frame = 3
			var before := global_position
			global_position = _from.lerp(_to, ease(k, -1.4))
			world.hurt_player_segment(before, global_position, LANE * 0.5 - 2.0, title)
			world.smash_props(global_position, 24.0)
			world.fx.burst(global_position + Vector2(side * 14.0, 6), Art.CREAM, 2, 90.0, {dir = Vector2(side, -0.4), spread = 0.8})
			world.shake(1.5)
			if timer <= 0.0:
				_stick()
		&"cup":
			sprite.frame = 3
			high = 0.0
			if timer <= 0.0:
				_from = global_position
				_enter(&"close", 0.3)
				Sfx.play(&"hand_rake", 0.05, 0.0, 1.3)
		&"close":
			var was := global_position
			global_position = _from.lerp(_to, k * k)
			world.hurt_player_segment(was, global_position, LANE * 0.5 - 2.0, title)
			if timer <= 0.0:
				if side > 0.0:
					head.call(&"clapped", _to - Vector2(16.0, 0))
				_stick()
		STUCK:
			sprite.frame = 4
			high = 0.0
			sprite.rotation = sin(age * 38.0) * 0.05 * k  # works itself loose
			if timer <= 0.0:
				sprite.rotation = 0.0
				let_go()
		&"limp":
			sprite.frame = 4
			sprite.rotation = 0.0
			if timer <= 0.0:
				let_go()
		&"home":
			sprite.frame = 1
			high = 42.0 * sin(k * PI)
			global_position = _from.lerp(home, smoothstep(0.0, 1.0, k))
			if timer <= 0.0:
				state = GRIP
				world.shake(1.0)
				squash(0.12)
				Sfx.play(&"thunk", 0.1, -8.0, 0.5)
	queue_redraw()


func _on_floor(at: Vector2) -> Vector2:
	var r := world.room.rect
	return Vector2(clampf(at.x, r.position.x + 20.0, r.end.x - 20.0), clampf(at.y, world_floor() + 12.0, r.end.y - 14.0))


func _lifted() -> void:
	match _then:
		&"hover":
			_enter(&"hover", 0.55)
		&"poise":
			_poise(0.75)
		&"plant":
			_enter(&"plant", 0.75)
			_mark = world.fx.warn_line(Vector2(global_position.x, _to.y), _to, LANE, span)
			world.shake(2.0)
			Sfx.play(&"thunk", 0.05, -2.0, 0.45)
		&"cup":
			_enter(&"cup", 0.7)
			_mark = world.fx.warn_line(global_position, _to, LANE, span)
			Sfx.play(&"thunk", 0.05, -4.0, 0.5)


func _poise(seconds: float) -> void:
	_enter(&"poise", seconds)
	_mark = world.fx.warn_circle(global_position, BLOW, span + 0.1)


func _land() -> void:
	high = 0.0
	squash(0.25)
	world.shake(4.0)
	Sfx.play(&"hand_slam", 0.06)
	world.fx.ring(global_position, BLOW + 8.0, Art.CREAM, 0.25, 4.0)
	world.fx.burst(global_position, Art.SILVER, 16, 150.0)
	world.smash_props(global_position, BLOW)
	world.hurt_player_circle(global_position, BLOW - 1.0, title)
	if pillar:
		pillar.fall()
		pillar = null
	if glyphs > 0:
		var turn := randf() * TAU
		world.bullets.ring(&"glyph", global_position, glyphs, 76.0, turn, {source = title, life = 4.0})
	if again > 0:
		again -= 1
		_rise_to(_on_floor(world.player.global_position), &"hover", 0.3)
	else:
		_stick()


func _stick() -> void:
	sprite.frame = 4
	_enter(STUCK, stay * pace)  # the pause doesn't shrink with the tempo


# -------------------------------------------------------------------- damage
func softness() -> float:
	match state:
		STUCK, &"limp": return 1.4 if head.phase == 1 else 1.0
		&"sweep", &"plant", &"cup", &"close": return 0.5
		GRIP: return soft_grip
	return 0.0


func hurt(hit: Hit) -> bool:
	if dead or gone or head == null or head.dying >= 0.0:
		return false
	var soft := softness()
	if soft <= 0.0:
		return false
	hit.damage *= soft
	fresh = false
	_flash = 0.35
	_squash = 0.08
	var tone := Art.GOLD if hit.heave else (Color.WHITE if soft >= 1.0 else Art.SILVER)
	world.fx.number(global_position + Vector2(0, -14), hit.damage * Sleeper.TOUGH[head.phase - 1], tone, hit.heave and soft >= 1.0)
	if hit.kind == &"haul" and state == STUCK:
		hold -= 1
		if hold <= 0:
			hold = 2
			world.fx.text(global_position + Vector2(0, -34), "Pulled loose", Art.GOLD, 10, 1.0)
			world.fx.ring(global_position, 34.0, Art.GOLD, 0.3, 3.0)
			head.call(&"lose_grip", self)
		else:
			world.fx.text(global_position + Vector2(0, -34), "It slips", Art.MINT, 10, 0.8)
			timer += 0.25
	head.call(&"drain", hit)
	return true


func die(_hit: Hit) -> void:
	pass  # goes when the head does


func leave() -> void:
	world.fx.cancel(_mark)
	dead = true
	world.enemies.erase(self)
	queue_free()


func _move(_motion: Vector2) -> void:
	pass


# -------------------------------------------------------------------- looks
func _paint() -> void:
	super()
	sprite.position.y = -high
	z_index = 2 if high > 14.0 else 0


## A dark limb from the wrist back over the edge, thinning out into the drop.
func _draw_arm() -> void:
	if head == null:
		return
	var wrist := Vector2(0, -high - 46.0)
	var root := Vector2(head.call(&"middle") + side * 118.0, world_floor() - 16.0) - global_position
	var bow := (wrist + root) * 0.5 + Vector2(side * 26.0, -34.0)
	var sheet := Art.tex("sleeper_tendril")
	var n := int(wrist.distance_to(root) / 7.5) + 2
	for i in range(n, -1, -1):
		var t := i / float(n)
		var at := wrist.lerp(bow, t).lerp(bow.lerp(root, t), t)
		draw_texture_rect_region(sheet, Rect2((at - Vector2(10, 10)).round(), Vector2(20, 20)), Art.cell(sheet, 0 if t < 0.5 else 1, 7),
			Color(0.42, 0.44, 0.55, lerpf(0.8, 0.1, t * t)))


func _draw() -> void:
	var near := 1.0 - clampf(high / (LIFT + 10.0), 0.0, 1.0)
	draw_set_transform(Vector2(0, 5), 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, lerpf(16.0, 31.0, near), Color(Art.INK, lerpf(0.3, 0.5, near)))
	draw_set_transform(Vector2.ZERO)
	_draw_arm()
	if state == STUCK:  # how close it is to slipping
		for i in 2:
			var lit := i < 2 - hold
			draw_circle(Vector2(-4 + i * 8, 14), 2.0, Art.GOLD if lit else Color(Art.CREAM, 0.35))
