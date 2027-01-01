class_name Nightmare
extends Node2D
## Once in every phase the Sleeper dreams of a boss the diver has put down this run. The ghost makes one
## attack, warned like any other, and is gone.

const TONE := Color(0.72, 0.5, 1.0)

var world: World
var who := &""

var _title := ""
var _steps := []  ## [seconds from now, Callable]
var _age := 0.0
var _ghost: Sprite2D
var _fade := 0.0
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _go := -1.0  ## 0..1 along a charge or glide, -1 when standing
var _pace := 1.0
var _wide := 14.0
var _spare: Array[StringName] = []  ## not dreamt of yet


func setup(w: World, title: String) -> void:
	world = w
	_title = title
	material = Art.unlit()
	_spare = Game.run.beaten.filter(has_method)  # those of the other road have no memory here
	if _spare.is_empty():
		_spare.assign([&"shipworm", &"bosun", &"starfish", &"clam", &"countess", &"undertow", &"barreleye", &"lantern", &"isopod"])
	_spare.erase(&"sleeper")
	_spare.shuffle()


func busy() -> bool:
	return not _steps.is_empty() or _go >= 0.0


func stop() -> void:
	_steps.clear()
	_go = -1.0
	_fade = minf(_fade, 0.3)


## `quick` above 1 shortens the warnings.
func dream(floor_top: float, quick: float) -> void:
	who = _spare.pop_back() if not _spare.is_empty() else [&"shipworm", &"bosun", &"starfish", &"clam", &"countess", &"undertow", &"barreleye", &"lantern", &"isopod"].pick_random()
	Sfx.play(&"whisper", 0.0, 4.0)
	Sfx.play(&"gate", 0.0, -2.0, 0.6)
	world.fx.text(world.player.global_position + Vector2(0, -36), "You remember", Art.LILAC, 10, 1.3)
	call(who, floor_top, quick)


func _at(seconds: float, what: Callable) -> void:
	_steps.append([_age + seconds, what])


func _show(sheet: String, frames: int, frame: int, at: Vector2, offset: Vector2, left: bool) -> void:
	if _ghost:
		_ghost.queue_free()
	_ghost = Art.sprite(sheet, frames, false, false)
	_ghost.frame = frame
	_ghost.position = at
	_ghost.offset = offset
	_ghost.flip_h = left
	_ghost.modulate = Color(TONE, 0.0)
	world._actors.add_child(_ghost)
	_fade = 9.0
	world.fx.burst(at + offset, Art.LILAC, 20, 120.0)


func _done() -> void:
	_fade = 0.35


# ------------------------------------------------------------------ the memories
## Charges the length of the room.
func bosun(floor_top: float, quick: float) -> void:
	var r := world.room.rect
	var y := clampf(world.player.global_position.y, floor_top + 20.0, r.end.y - 18.0)
	var side := 1.0 if world.player.global_position.x > r.get_center().x else -1.0
	_from = Vector2(r.position.x + 18.0 if side > 0.0 else r.end.x - 18.0, y)
	_to = Vector2(r.end.x - 18.0 if side > 0.0 else r.position.x + 18.0, y)
	_show("bosun", 7, 4, _from, Vector2(0, -20), side < 0.0)
	world.fx.warn_line(_from, _to, 34.0, 0.95 / quick)
	Sfx.play(&"whistle", 0.0, -4.0)
	_at(0.95 / quick, _rush.bind(340.0, 17.0, 0))


## Comes down on the diver, and the pearls scatter.
func clam(_floor_top: float, quick: float) -> void:
	_to = world.player.global_position
	_show("clam", 4, 0, _to, Vector2(0, -110), false)
	world.fx.warn_circle(_to, 38.0, 1.0 / quick)
	_at(1.0 / quick, func() -> void:
		_ghost.offset.y = -20.0
		_blow(_to, 37.0)
		world.bullets.ring(&"pearl", _to, 14, 80.0, randf() * TAU, {source = _title, life = 4.0})
		_done())


## Three arms come down side by side.
func undertow(floor_top: float, quick: float) -> void:
	var r := world.room.rect
	var x := clampf(world.player.global_position.x, r.position.x + 30.0, r.end.x - 30.0)
	_show("undertow", 7, 5, Vector2(x, floor_top - 6.0), Vector2(0, -30), false)
	for wave in 2:
		for i: int in [-1, 0, 1]:
			var lane := x + (i + wave * 0.5) * 84.0
			if lane < r.position.x + 8.0 or lane > r.end.x - 8.0:
				continue
			var a := Vector2(lane, floor_top)
			var b := Vector2(lane, r.end.y - 4.0)
			_at(wave * 0.75 / quick, func() -> void: world.fx.warn_line(a, b, 24.0, 0.8 / quick))
			_at((0.8 + wave * 0.75) / quick, func() -> void:
				world.fx.streak(a, b, Art.LILAC, 0.25, 22.0)
				world.fx.burst(b, Art.LILAC, 10, 130.0)
				world.hurt_player_segment(a, b, 10.0, _title)
				world.shake(3.0)
				Sfx.play(&"tentacle"))
	_at(1.7 / quick, _done)


## Glides through twice.
func countess(floor_top: float, quick: float) -> void:
	Sfx.play(&"countess_laugh", 0.0, -3.0, 0.9)
	_line_up(floor_top, quick)
	_at(0.75 / quick, _rush.bind(420.0, 15.0, 5))
	_at(1.6 / quick, _line_up.bind(floor_top, quick))
	_at(2.35 / quick, _rush.bind(420.0, 15.0, 5))


func _line_up(floor_top: float, quick: float) -> void:
	var r := world.room.rect
	var p := world.player.global_position
	var side := -1.0 if p.x > r.get_center().x else 1.0
	_from = Vector2(clampf(p.x - side * -150.0, r.position.x + 24.0, r.end.x - 24.0), clampf(p.y + randf_range(-60, 60), floor_top + 14.0, r.end.y - 16.0))
	_to = _from + _from.direction_to(p) * (_from.distance_to(p) + 100.0)
	_to = _to.clamp(Vector2(r.position.x + 14.0, floor_top + 8.0), r.end - Vector2(14, 10))
	_show("countess", 9, 4, _from, Vector2(0, -30), _to.x < _from.x)
	world.fx.warn_line(_from, _to, 32.0, 0.75 / quick)


## Snaps three times, wherever the diver goes.
func lantern(_floor_top: float, quick: float) -> void:
	Sfx.play(&"lure_on", 0.0)
	for i in 3:
		_at(i * 0.72 / quick, func() -> void:
			_to = world.player.global_position
			_show("lantern", 9, 8, _to + Vector2(-20, 6), Vector2(0, -9), false)
			world.fx.warn_circle(_to, 40.0, 0.66 / quick))
		_at((i * 0.72 + 0.66) / quick, func() -> void:
			if _ghost:
				_ghost.frame = 5
			_blow(_to, 39.0)
			Sfx.play(&"jaws"))
	_at(2.3 / quick, _done)


## Two arms at once, and their beams cross where the diver stands.
func starfish(floor_top: float, quick: float) -> void:
	var r := world.room.rect
	var p := world.player.global_position
	var side := -1.0 if p.x > r.get_center().x else 1.0
	var at := Vector2(clampf(p.x + side * 130.0, r.position.x + 48.0, r.end.x - 48.0), clampf(p.y, floor_top + 46.0, r.end.y - 46.0))
	var turn := at.direction_to(p).angle() - TAU / 10.0  # an arm on each side of the line to the diver
	_show("starfish_core", 6, 3, at, Vector2.ZERO, false)
	for i in 5:
		var arm := Art.sprite("starfish_arm", 40, false, false)
		arm.vframes = 3
		arm.show_behind_parent = true
		MorningStar.pose(arm, turn + i * TAU / 5.0, int(i < 2))
		_ghost.add_child(arm)
	Sfx.play(&"laser_charge")
	for i in 2:
		var a := at + Vector2.from_angle(turn + i * TAU / 5.0) * MorningStar.TIP
		var way := a.direction_to(p)
		var long := 0.0
		while long < 600.0 and not world.room.wall_at(a + way * long):
			long += 4.0
		var b := a + way * long
		world.fx.warn_line(a, b, 9.0, 0.85 / quick)
		_at(0.85 / quick, func() -> void:
			world.fx.streak(a, b, Art.LILAC, 0.35, 13.0)
			world.fx.streak(a, b, Color.WHITE, 0.25, 5.0)
			world.hurt_player_segment(a, b, 4.0, _title)
			world.shake(2.0)
			Sfx.play(&"laser"))
	_at(1.2 / quick, _done)


## Fixes its eyes on the diver, and the light comes down three times where they are.
func barreleye(floor_top: float, quick: float) -> void:
	var r := world.room.rect
	var p := world.player.global_position
	var side := -1.0 if p.x > r.get_center().x else 1.0
	_show("barreleye", 7, 0, Vector2(clampf(p.x + side * 140.0, r.position.x + 50.0, r.end.x - 50.0), clampf(p.y, floor_top + 40.0, r.end.y - 30.0)), Stargazer.LIFT, side > 0.0)
	for sheet: Array in [["barreleye_eyes", 6, Stargazer.WIDE], ["barreleye_dome", 4, 0]]:
		var s := Art.sprite(sheet[0], sheet[1], false, false)
		s.frame = sheet[2]
		s.offset = _ghost.offset
		s.flip_h = _ghost.flip_h
		_ghost.add_child(s)
	Sfx.play(&"sight")
	for i in 3:
		_at((0.3 + i * 0.55) / quick, func() -> void:
			var at := world.player.global_position
			world.fx.warn_circle(at, 30.0, 0.8 / quick)
			_at(0.8 / quick, func() -> void:
				world.fx.streak(at + Vector2(0, -240), at, Art.LILAC, 0.35, 44.0)
				world.fx.streak(at + Vector2(0, -240), at, Color.WHITE, 0.25, 14.0)
				Sfx.play(&"shaft")
				_blow(at, 29.0)))
	_at(2.3 / quick, _done)


## Rolls across the room once.
func isopod(floor_top: float, quick: float) -> void:
	var r := world.room.rect
	var p := world.player.global_position
	var side := -1.0 if p.x > r.get_center().x else 1.0
	_from = Vector2(r.position.x + 24.0 if side > 0.0 else r.end.x - 24.0, clampf(p.y + randf_range(-40, 40), floor_top + 24.0, r.end.y - 24.0))
	var way := _from.direction_to(p)
	_to = _from + way * (r.size.x - 48.0) / maxf(absf(way.x), 0.5)
	_to.y = clampf(_to.y, floor_top + 24.0, r.end.y - 24.0)
	_show("isopod_ball", 9, 0, _from, Vector2(0, -14), side < 0.0)
	world.fx.warn_line(_from, _to, 38.0, 0.95 / quick)
	Sfx.play(&"curl")
	_at(0.95 / quick, func() -> void:
		_rush(330.0, 17.0, 0)
		Sfx.play(&"ball_roll"))


## Comes up under the diver, twice.
func shipworm(_floor_top: float, quick: float) -> void:
	for i in 2:
		_at(i * 1.0 / quick, func() -> void:
			_to = world.player.global_position
			world.fx.warn_circle(_to, 34.0, 0.9 / quick)
			Sfx.play(&"gnaw", 0.0, -2.0))
		_at((i + 0.9) / quick, func() -> void:
			_show("shipworm", 6, 3, _to, Shipworm.FOOT, false)
			_blow(_to, 33.0))
	_at(2.1 / quick, _done)


# ----------------------------------------------------------------------- moving
func _rush(speed: float, wide: float, frame: int) -> void:
	_go = 0.0
	_wide = wide
	_pace = speed / maxf(_from.distance_to(_to), 1.0)
	_ghost.frame = frame
	Sfx.play(&"heave", 0.0, -2.0, 0.6)


func _blow(at: Vector2, r: float) -> void:
	world.shake(4.0)
	Sfx.play(&"boss_slam", 0.05, -3.0)
	world.fx.ring(at, r + 6.0, Art.LILAC, 0.25, 4.0)
	world.fx.burst(at, Art.LILAC, 16, 160.0)
	world.hurt_player_circle(at, r, _title)


func tick(dt: float) -> void:
	_age += dt
	for s: Array in _steps.duplicate():
		if _age >= s[0]:
			_steps.erase(s)
			(s[1] as Callable).call()
	if _go >= 0.0:
		var before := _from.lerp(_to, _go)
		_go = minf(1.0, _go + _pace * dt)
		var now := _from.lerp(_to, _go)
		_ghost.position = now
		if who == &"isopod":
			_ghost.frame = int(_age * 16.0) % 8
		world.hurt_player_segment(before, now, _wide, _title)
		if randf() < 0.6:
			world.fx.ghost(_ghost, Color(TONE, 0.6), 0.25)
		if _go >= 1.0:
			_go = -1.0
			_done()
	if _ghost:
		_fade -= dt
		_ghost.modulate.a = move_toward(_ghost.modulate.a, 0.8 if _fade > 0.35 else 0.0, dt * 4.0) * (0.92 + 0.08 * sin(_age * 30.0))
		if _fade <= 0.0:
			_ghost.queue_free()
			_ghost = null


## For the bot.
func peril(at: Vector2) -> float:
	if _go >= 0.0 and Geometry2D.get_closest_point_to_segment(at, _from.lerp(_to, _go), _to).distance_to(at) < _wide + 8.0:
		return 1.8
	return 0.0
