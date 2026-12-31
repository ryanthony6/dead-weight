class_name Shop
extends Node2D
## The octopus at the rest stop. A breath of air, three charms and a fresh look at the shelves, paid in pearls.

const PRICE := [68, 102, 145]  ## by tier
const DEEPER := 0.6  ## charms cost this much more with every depth
const AIR_PRICE := 25
const RESTOCK_PRICE := 25  ## and as much again each time
const LINES := ["Mind the damp.", "No refunds. No surface.", "Everything's slightly wet.", "You look heavy."]


class Good:
	var id: StringName  ## a charm, &"air" or &"restock"
	var price: int
	var pos: Vector2
	var sold := false


var world: World
var goods: Array[Good] = []
var near: Good
var _age := 0.0
var _greeted := false
var merchant: Sprite2D


func setup(w: World) -> void:
	world = w
	position = Vector2(w.room.rect.get_center().x, w.room.rect.position.y + 86)
	merchant = Art.sprite("merchant", 4)
	merchant.position = Vector2(0, -14)
	add_child(merchant)
	for i in 5:
		var g := Good.new()
		g.pos = Vector2((i - 2) * 48.0, 38.0)
		goods.append(g)
	goods[0].id = &"air"
	goods[0].price = AIR_PRICE
	goods[0].sold = Game.run.curse == &"thin"
	goods[4].id = &"restock"
	goods[4].price = _deep_price(RESTOCK_PRICE)
	_stock()
	if Game.run.curse != &"":
		Game.run.curse_rooms += 1  # a curse is worth two fights, and this isn't one


## Two charms of any kind, and one that is never common.
func _stock() -> void:
	var ids := Charms.roll(Game.run.charms, 2, 0.35)
	var fine := Charms.roll(Game.run.charms, Charms.LIST.size(), 0.6).filter(
		func(id: StringName) -> bool: return id not in ids and Charms.LIST[id].tier != Charms.COMMON)
	if not fine.is_empty():
		ids.append(fine[0])
	goods[4].sold = ids.is_empty()  # nothing left to bring out
	for i in 3:
		var g := goods[i + 1]
		g.sold = i >= ids.size()
		if not g.sold:
			g.id = ids[i]
			g.price = _deep_price(PRICE[Charms.LIST[g.id].tier])


func _deep_price(base: int) -> int:
	return roundi(base * (1.0 + DEEPER * mini(Game.run.tier(), 2)) / 5.0) * 5


## What it really costs, with a Haggler along.
func cost(g: Good) -> int:
	return roundi(g.price * (1.0 - 0.15 * Game.run.stacks(&"haggle")))


func tick(dt: float) -> void:
	_age += dt
	merchant.frame = int(_age * 5.0) % 4
	var here := world.player.global_position - position
	if not _greeted and here.length() < 90.0:
		_greeted = true
		world.fx.text(position + Vector2(0, -40), LINES.pick_random(), Art.CREAM, 10, 2.4)
	var was := near
	near = null
	for g in goods:
		if not g.sold and here.distance_to(g.pos) < 19.0:
			near = g
	if near != was:
		world.prompt.emit(_describe(near) if near else "")
	queue_redraw()


func _describe(g: Good) -> String:
	var key := "A" if world.player.device == &"pad" else "E"
	if g.id == &"air":
		return "Fresh Air: get 1 air back. %d pearls [%s]" % [cost(g), key]
	if g.id == &"restock":
		return "Fresh stock: three other charms. %d pearls [%s]" % [cost(g), key]
	return "%s: %s %d pearls [%s]" % [Charms.LIST[g.id].name, Charms.LIST[g.id].text, cost(g), key]


func buy() -> bool:
	if near == null:
		return false
	var run := Game.run
	var full := near.id == &"air" and run.hp >= run.max_hp
	if run.pearls < cost(near) or full:
		Sfx.play(&"deny")
		world.fx.text(world.player.global_position + Vector2(0, -22), "Air is full" if full else "Not enough pearls", Art.CORAL)
		return false
	run.pearls -= cost(near)
	if near.id == &"air":
		run.hp += 1
		near.price += 17  # refills get dearer
		world.prompt.emit(_describe(near))
		Sfx.play(&"air")
	elif near.id == &"restock":
		near.price += _deep_price(RESTOCK_PRICE)
		_stock()
		world.prompt.emit(_describe(near))
		for g in goods.slice(1, 4):
			world.fx.bubbles(position + g.pos + Vector2(0, -8), 6)
	else:
		Game.add_charm(near.id)
		near.sold = true
		Sfx.play(&"charm")
		world.prompt.emit("")
	Sfx.play(&"buy")
	world.fx.burst(position + near.pos, Art.GOLD, 14, 100.0, {rise = 50.0})
	return true


func _draw() -> void:
	var font := world.fx.font
	var charms := Art.tex("charms")
	var air := Art.tex("air")
	for g in goods:
		var at := g.pos
		draw_set_transform(at + Vector2(0, 3), 0.0, Vector2(1.0, 0.4))
		draw_circle(Vector2.ZERO, 14.0, Color(Art.INK, 0.45))
		if g == near:
			draw_arc(Vector2.ZERO, 16.0, 0, TAU, 32, Art.GOLD, 1.5)
		draw_set_transform(Vector2.ZERO)
		if g.sold:
			continue
		var bob := Vector2(0, roundf(sin(_age * 2.5 + at.x) * 1.5) - 10.0)
		if g.id == &"air":
			draw_texture_rect_region(air, Rect2(at + bob - Vector2(7, 7), Vector2(14, 14)), Art.cell(air, 0, 4))
		elif g.id == &"restock":
			_draw_die(at + bob)
		else:
			draw_texture_rect_region(charms, Rect2(at + bob - Vector2(10, 10), Vector2(20, 20)),
				Art.cell(charms, Charms.index(g.id), Charms.LIST.size()))
		var label := str(cost(g))
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(font, (at + Vector2(-w / 2.0, 17)).round(), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10,
			Art.CREAM if Game.run.pearls >= cost(g) else Art.CORAL)


func _draw_die(at: Vector2) -> void:
	draw_rect(Rect2(at - Vector2(8, 7), Vector2(16, 14)), Art.INK)
	draw_rect(Rect2(at - Vector2(7, 8), Vector2(14, 16)), Art.INK)
	draw_rect(Rect2(at - Vector2(7, 7), Vector2(14, 14)), Art.CREAM)
	draw_rect(Rect2(at + Vector2(-7, 5), Vector2(14, 2)), Color("d8c6a2"))
	for pip: Vector2 in [Vector2(-5, -5), Vector2(3, -5), Vector2(-1, -1), Vector2(-5, 2), Vector2(3, 2)]:
		draw_rect(Rect2(at + pip, Vector2(2, 2)), Art.RED)
