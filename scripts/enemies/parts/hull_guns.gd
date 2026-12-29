class_name HullGuns
extends Feature
## The Bosun's broadside: guns run out along one side wall, their lanes light up, and all of them fire
## but one or two. A gun the anchor touches first swings round and fires at him instead.

const LANE := 34.0  ## height of one gun's lane
const WIDE := 27.0  ## of which this much is deadly
const SLIDE := 0.55  ## seconds to run out, and to go back in
const DAMAGE := 36.0

enum { AWAY, OUT, FUSE, BACK }


class Gun:
	var y := 0.0
	var live := false
	var tripped := false
	var reach := 0.0  ## how far its shot carries before something solid
	var sprite: Sprite2D
	var mark: Fx.Mark


var master: Boss
var guns: Array[Gun] = []
var state: int = AWAY
var side := 1.0  ## 1 fires right, from the left wall

var _left := 0.0
var _fuse := 1.5


static func install(w: World, owner_boss: Boss) -> HullGuns:
	var g := HullGuns.new()
	g.world = w
	g.land = w.terrain
	g.master = owner_boss
	w.terrain.add_child(g)
	w.terrain.parts.append(g)
	return g


func busy() -> bool:
	return state == OUT or state == FUSE


## `gaps` lanes stay silent. One of them is always within reach of the diver.
func run_out(gaps: int, fuse: float) -> void:
	var r := world.room.rect
	side = 1.0 if randf() < 0.5 else -1.0
	_fuse = fuse
	_clear()
	var count := int(r.size.y / LANE)
	var here := clampi(int((world.player.global_position.y - r.position.y) / LANE), 0, count - 1)
	var quiet: Array[int] = []
	var near := range(maxi(0, here - 3), mini(count, here + 4)).filter(func(i: int) -> bool: return i != here)
	quiet.append(near.pick_random())
	while quiet.size() < gaps:
		var i := randi() % count
		if i not in quiet:
			quiet.append(i)
	for i in count:
		var g := Gun.new()
		g.y = r.position.y + LANE * (i + 0.5)
		g.live = i not in quiet
		g.sprite = Art.sprite("hull_gun", 3)
		g.sprite.flip_h = side < 0.0
		g.sprite.visible = g.live
		world._actors.add_child(g.sprite)
		while g.reach < r.size.x and not world.room.wall_at(_mouth(g) + Vector2(side * g.reach, 0)):
			g.reach += 8.0
		guns.append(g)
	state = OUT
	_left = SLIDE
	Sfx.play(&"gun_out")
	world.shake(2.0)


func _wall() -> float:
	return world.room.rect.position.x if side > 0.0 else world.room.rect.end.x


func _mouth(g: Gun) -> Vector2:
	return Vector2(_wall() + side * 20.0, g.y)


func tick(dt: float) -> void:
	if state == AWAY:
		return
	_left -= dt
	var out := 1.0
	match state:
		OUT:
			out = 1.0 - maxf(_left, 0.0) / SLIDE
			if _left <= 0.0:
				state = FUSE
				_left = _fuse
				for g in guns:
					if g.live and not g.tripped:
						g.mark = world.fx.warn_line(_mouth(g), _mouth(g) + Vector2(side * g.reach, 0), WIDE, _fuse)
		FUSE:
			for g in guns:
				if g.live and not g.tripped:
					g.sprite.frame = 1
					if randf() < dt * 12.0:
						world.fx.burst(g.sprite.position + Vector2(-side * 2.0, -10), Art.ORANGE, 1, 40.0, {rise = 60.0})
			if _left <= 0.0:
				_fire()
		BACK:
			out = maxf(_left, 0.0) / SLIDE
			if _left <= 0.0:
				_clear()
				state = AWAY
				return
	for g in guns:
		g.sprite.position = Vector2(_wall() + side * lerpf(-14.0, 9.0, out), g.y + 6.0)
		g.sprite.offset.y = -6.0


func _fire() -> void:
	state = BACK
	_left = SLIDE
	Sfx.play(&"broadside")
	world.shake(6.0)
	for g in guns:
		if not g.live or g.tripped:
			continue
		var from := _mouth(g)
		var to := from + Vector2(side * g.reach, 0)
		g.sprite.frame = 2
		world.fx.disc(from, 13.0, Art.GOLD, 0.14)
		world.fx.burst(from, Art.ORANGE, 8, 240.0, {dir = Vector2(side, 0), spread = 0.6, size = 3.0})
		world.fx.burst(from, Art.SILVER, 5, 70.0, {dir = Vector2(side, 0), spread = 1.4, life = 0.7, size = 3.0})
		world.fx.streak(from, to, Art.CREAM, 0.16, WIDE * 0.5)
		world.fx.burst(to, Art.CREAM, 6, 120.0, {dir = Vector2(-side, 0), spread = 2.2})
		world.hurt_player_segment(from, to, WIDE * 0.5 - Player.HURT_RADIUS + 1.0, master.title)
	world.smash_props(world.room.rect.get_center(), 9999.0)


func anchor_hit(_anchor: Anchor, from: Vector2, to: Vector2) -> bool:
	if busy():
		for g in guns:
			if g.live and not g.tripped and near_segment(g.sprite.position, from, to) < 17.0:
				_trip(g)
	return false


func slam_at(pos: Vector2, radius: float) -> void:
	if busy():
		for g in guns:
			if g.live and not g.tripped and g.sprite.position.distance_to(pos) < radius + 8.0:
				_trip(g)


## Knocked round to face its own master.
func _trip(g: Gun) -> void:
	g.tripped = true
	world.fx.cancel(g.mark)
	g.sprite.frame = 2
	var from := _mouth(g)
	Sfx.play(&"cannon")
	world.shake(4.0)
	world.hitstop(0.06)
	world.charge(0.03)
	world.fx.disc(from, 16.0, Art.GOLD, 0.14)
	if is_instance_valid(master) and master.dying < 0.0:
		var at := master.global_position + Vector2(0, -16)
		world.fx.streak(from, at, Art.GOLD, 0.2, 8.0)
		world.fx.burst(at, Art.ORANGE, 20, 200.0, {size = 3.0})
		world.fx.text(from + Vector2(side * 14.0, -20), "Tripped", Art.GOLD)
		master.call(&"shot_by_own_gun", DAMAGE * land.power())


func stand_down() -> void:
	for g in guns:
		world.fx.cancel(g.mark)
	if busy():
		state = BACK
		_left = SLIDE


func _clear() -> void:
	for g in guns:
		g.sprite.queue_free()
	guns.clear()


## Where the shots don't go, for the bot.
func quiet_lanes() -> Array[float]:
	var out: Array[float] = []
	for g in guns:
		if not g.live or g.tripped:
			out.append(g.y)
	return out


func live_guns() -> Array[Vector2]:
	var out: Array[Vector2] = []
	if busy():
		for g in guns:
			if g.live and not g.tripped:
				out.append(g.sprite.position)
	return out
