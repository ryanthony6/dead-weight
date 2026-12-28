extends Objective
## A strongbox to drag onto the lit hatch, one haul at a time, with the crew objecting.

var box: Strongbox
var hatch: Sprite2D
var hatch_at: Vector2
var done := false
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
	reinforce(dt, 4 + Game.run.depth, 2.6)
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
