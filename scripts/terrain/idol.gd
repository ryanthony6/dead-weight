class_name Idol
extends Node2D
## Offers a good charm for a curse that lasts two rooms. Asleep until the fight is over.

const ROOMS := 2

var world: World
var charm: StringName
var curse: StringName
var spent := false
var _asked := false
var _age := 0.0
var _woke := false
var sprite: Sprite2D
var glow: Sprite2D


func setup(w: World, c: Vector2i) -> void:
	world = w
	position = w.room.centre(c) + Vector2(0, 7)
	sprite = Art.sprite("idol", 2)
	sprite.offset = Vector2(0, -14)
	add_child(sprite)
	glow = Sprite2D.new()
	glow.texture = Art.tex("glow")
	glow.material = Art.unlit(true)
	glow.position = Vector2(0, -12)
	glow.modulate = Color(Art.RED, 0.0)
	add_child(glow)
	var options := Charms.roll(Game.run.charms, 12, 1.0).filter(
		func(id: StringName) -> bool: return Charms.LIST[id].tier != Charms.COMMON)
	charm = options[0] if not options.is_empty() else &"lung"
	var run := Game.run
	var curses := UiKit.CURSES.keys()
	curses.erase(run.last_curse)
	if run.room == 4 and Game.BOSS_ROOMS[run.depth].has(5):  # two bosses next, and hardly anyone else to curse
		curses.erase(&"crew")
		curses.erase(&"vengeful")
	curse = curses.pick_random()
	run.last_curse = curse


func tick(dt: float) -> void:
	_age += dt
	if spent:
		return
	var awake := world.is_clear and Game.run.curse == &""
	if awake and not _woke:
		_woke = true
		Sfx.play(&"idol")
		world.fx.text(position + Vector2(0, -34), "It's looking at you", Art.CORAL, 10, 1.8)
	glow.modulate.a = move_toward(glow.modulate.a, 0.45 + 0.15 * sin(_age * 3.0) if awake else 0.08, dt)
	var gap := position.distance_to(world.player.global_position)
	if gap > 34.0:
		_asked = false
	elif awake and gap < 20.0 and not _asked and world.player.state == Player.NORMAL:
		_asked = true
		world.idol_touched.emit(self)


func spend() -> void:
	spent = true
	sprite.frame = 1
	glow.visible = false


func answer(took: bool) -> void:
	if not took:
		return
	spend()
	var run := Game.run
	Game.add_charm(charm)
	Game.discover(curse)
	run.curse = curse
	run.curse_rooms = ROOMS
	run.curse_live = false
	world.shake(2.5)
	world.fx.ring(position, 60.0, Art.LILAC, 0.6, 3.0)
	world.fx.burst(position + Vector2(0, -14), Art.LILAC, 24, 150.0)
	world.fx.text(world.player.global_position + Vector2(0, -24), Charms.LIST[charm].name, Art.GOLD, 10, 1.4)
