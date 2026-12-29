class_name UiReticle
extends Node2D
## The aiming mark. Shows whether the anchor is in hand and when the Heave window is open.
## A Node2D because Control has an enum called Anchor that hides the Anchor class.

const CELL := Vector2(17, 17)
const REACH := 58.0  ## distance from the player when there is no mouse to follow

var player: Node2D
var ui: UI
var _kick := 0.0
var _fumble := 0.0


## What the dodge button does right now: {name, wait, gap}, in seconds. It rolls unless there is an anchor to zip to.
static func dodge_move(player: Player) -> Dictionary:
	var anchor := player.anchor
	if anchor != null and anchor.state in [Anchor.FLYING, Anchor.STUCK]:
		return {name = &"zip", wait = player.zip_wait(), gap = player.zip_gap()}
	return {name = &"roll", wait = player.roll_wait(), gap = player.roll_gap()}


func track(p: Node2D) -> void:
	player = p
	if p and p.has_signal("heaved") and not p.is_connected("heaved", _on_heaved):
		p.connect("heaved", _on_heaved)
		p.connect("fumbled", func() -> void: _fumble = 0.3)


func _on_heaved(_streak: int) -> void:
	_kick = 1.0


func _process(dt: float) -> void:
	_kick = maxf(_kick - dt * 4.0, 0.0)
	_fumble = maxf(_fumble - dt, 0.0)
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(player):
		return
	var at: Vector2
	if ui.device == &"mouse":
		at = get_local_mouse_position()
	else:
		at = player.get_global_transform_with_canvas().origin + player.aim * REACH
	at = at.round()
	var held: bool = player.anchor == null or player.anchor.state == Anchor.HELD
	if _fumble > 0.0:
		at.x += roundf(sin(_fumble * 70.0) * 2.0)
	if ui.denied() > 0.0:
		at.x += roundf(sin(ui.denied() * 60.0) * 2.0)
	UiKit.draw_icon(self, "crosshair", 0 if held else 1, CELL, at - Vector2(8, 8), 1.0,
		UiKit.CORAL if _fumble > 0.0 else Color.WHITE)
	var dodge := dodge_move(player)
	if dodge.wait > 0.0:  # fills clockwise until the dodge button works again
		var part := clampf(1.0 - dodge.wait / dodge.gap, 0.0, 1.0)
		var mid := at + Vector2(0.5, 0.5)
		draw_arc(mid, 11.0, 0.0, TAU, 28, Color(UiKit.INK, 0.6), 3.0)
		draw_arc(mid, 11.0, -PI / 2.0, -PI / 2.0 + TAU * part, 28, UiKit.CORAL if ui.denied() > 0.0 else UiKit.FOAM, 1.0)
	var left: float = player.heave_left()
	if left > 0.0:  # a ring closing in: press before it reaches the mark
		draw_arc(at + Vector2(0.5, 0.5), 8.0 + 11.0 * left, 0.0, TAU, 28, UiKit.INK, 3.0)
		draw_arc(at + Vector2(0.5, 0.5), 8.0 + 11.0 * left, 0.0, TAU, 28, UiKit.GOLD, 1.0)
	if _kick > 0.0:
		draw_arc(at + Vector2(0.5, 0.5), 8.0 + 16.0 * (1.0 - _kick), 0.0, TAU, 28, Color(UiKit.CREAM, _kick), 2.0)
	var streak: int = Game.run.streak if Game.run else 0
	for i in mini(streak, 5):
		var r := Rect2(at + Vector2(-mini(streak, 5) * 2 + i * 4 + 1, 12), Vector2(3, 3))
		draw_rect(r.grow(1), UiKit.INK)
		draw_rect(r, UiKit.GOLD)
