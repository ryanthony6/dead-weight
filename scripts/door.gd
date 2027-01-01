class_name Door
extends Node2D
## Hatch in the north wall. Shows what the next room pays and lets the diver through once open.

const ICONS := [&"charm", &"air", &"pearls", &"elite", &"shop", &"boss", &"bells", &"salvage", &"crossing", &"surface", &"deeper", &"dive", &"lost"]

var world: World
var reward: StringName
var is_open := false
var _age := 0.0
var _opening := 0.0
var _used := false
var _shy := false  ## said no to; waits until the diver has stepped away
var goal: Sprite2D  ## small second icon when the next room has a goal of its own
var hatch: Sprite2D
var icon: Sprite2D
var glow: Sprite2D


func setup(w: World, r: StringName, spot: Vector2) -> void:
	world = w
	reward = r
	position = spot
	hatch = Art.sprite("hatch", 3)
	hatch.position = Vector2(0, -16)
	add_child(hatch)
	glow = Sprite2D.new()
	glow.texture = Art.tex("glow")
	glow.material = Art.unlit(true)
	glow.modulate = Color(Art.GOLD, 0.35)
	glow.position = Vector2(0, -6)
	glow.visible = false
	add_child(glow)
	icon = Art.sprite("rewards", Art.tex("rewards").get_width() / 16, false, false)
	icon.frame = ICONS.find(r)
	icon.visible = false
	add_child(icon)
	var next := Objective.ahead(Game.run)
	if next != &"":
		goal = Art.sprite("rewards", icon.hframes, false, false)
		goal.frame = 6 + Objective.KINDS.find(next)
		goal.visible = false
		add_child(goal)


func open() -> void:
	if not is_open:
		is_open = true
		Sfx.play(&"door")
		world.fx.bubbles(position + Vector2(0, -4), 8)


func turned_down() -> void:
	_shy = true


func tick(dt: float) -> void:
	_age += dt
	if not is_open:
		return
	_opening = minf(1.0, _opening + dt * 3.0)
	hatch.frame = 1 if _opening < 0.6 else 2
	icon.visible = _opening >= 1.0
	glow.visible = icon.visible
	icon.position = Vector2(0, -14 + roundf(sin(_age * 3.0) * 1.5))
	if goal:
		goal.visible = icon.visible
		goal.position = icon.position + Vector2(0, -18)
	var p := world.player.global_position - position
	if _shy and p.length() > 30.0:
		_shy = false
		_used = false
	if _opening >= 1.0 and not _used and not world.over and absf(p.x) < 15.0 and p.y < 13.0 \
			and world.player.state != Player.ZIP:
		_used = true
		world.door_entered.emit(reward)
