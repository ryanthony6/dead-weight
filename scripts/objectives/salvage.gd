extends Objective
## A strongbox to drag onto the lit hatch, one haul at a time, with the crew objecting. Dawdling doesn't pay:
## every wave is bigger and tougher than the last and carries fewer pearls, until there are none.

const EVERY := 15.0  ## seconds between waves; sooner once one is down
const BREATH := 2.0
const MORE := 0.4  ## each wave grows by this much of the first
const TOUGHER := 0.4  ## and so does its health
const PAY := [1.0, 0.6, 0.3]  ## share of their pearls; nothing after these
const CROWD := 7  ## most of them up at once; the rest wait their turn

var box: Strongbox
var hatch: Sprite2D
var hatch_at: Vector2
var done := false
var wave := 0  ## how many have been called
var _due: Array = []  ## of them, still to come up
var _age := 0.0


func hint() -> String:
	return "Hook the strongbox and haul it onto the lit hatch"


func setup() -> void:
	hatch_at = marks("H")[0]
	hatch = Art.sprite("target_hatch", 2, false, false)
	hatch.position = hatch_at
	hatch.frame = 1
	add_child(hatch)
	box = Strongbox.new()
	world.terrain.add_cargo(box, marks("X")[0])
	world.goal_changed.emit("Haul the strongbox to the hatch", -1.0)


func tick(dt: float) -> void:
	_age += dt
	_crew(dt)
	hatch.modulate = Color.WHITE.lerp(Color(1.4, 1.3, 1.1), 0.5 + 0.5 * sin(_age * 4.0))
	queue_redraw()
	if not done and not box.sliding() and box.position.distance_to(hatch_at) < 26.0:
		done = true
		box.settle(hatch_at)
		Sfx.play(&"box_done")
		world.shake(4.0)
		world.fx.ring(hatch_at, 60.0, Art.GOLD, 0.5, 3.0)
		world.fx.burst(hatch_at, Art.GOLD, 26, 170.0, {rise = 60.0})
		for p in world.drop(&"pearl", hatch_at, 10 + 3 * Game.run.depth):
			p.rush = true
		world.finish_goal()


func _crew(dt: float) -> void:
	var up := world.enemies.size() + world._rising.size()
	if _due.is_empty() and up == 0:
		_wait = minf(_wait, BREATH)
	_wait -= dt
	if wave == 0 or _wait <= 0.0:
		_wait = EVERY
		wave += 1
		var run := Game.run
		_due.append_array(Waves._fill((2.7 + run.strength() * 0.42) * (1.0 + MORE * (wave - 1)) * (1.5 if run.curse == &"crew" else 1.0), run))
		if wave == PAY.size() + 1:
			world.fx.text(world.player.global_position + Vector2(0, -26), "No more pearls", Art.CORAL, 10, 1.4)
	while not _due.is_empty() and up < CROWD + Game.run.depth:
		up += 1
		var kind: StringName = _due.pop_front().kind
		_harden(world.spawn(kind, world.spawn_spot(kind)))


func _harden(e: Enemy) -> void:
	e.max_hp = roundf(e.max_hp * (1.0 + TOUGHER * (wave - 1)))
	e.hp = e.max_hp
	if wave > PAY.size():
		e.no_drop = true
	else:
		e.pearls = int(e.pearls * PAY[wave - 1] + randf())


func bot_goal() -> Vector2:
	return box.position


## A few steps ahead of the box, on the way to the hatch.
func bot_stand() -> Vector2:
	var room := world.room
	var way := room.flood(hatch_at)
	var at := room.nearest_fit(box.position, 6.0)
	for i in 5:
		var d := room.downhill(way, at)
		var next := at + d * 16.0
		if d == Vector2.ZERO or not room.sees(box.position, next):
			break
		at = next
	return at


## Dots from the box to where it has to go.
func _draw() -> void:
	if done:
		return
	var d := hatch_at - box.position
	var n := int(d.length() / 14.0)
	for i in n:
		var k := (i + fmod(_age * 1.6, 1.0)) / n
		var at := box.position + d * k
		if d.length() * k > 18.0 and world.room.value(world.room.cell(at)) == 0:
			draw_rect(Rect2(at.round() - Vector2(1, 1), Vector2(2, 2)), Color(Art.GOLD, 0.45))
