class_name Rift
extends Node2D
## Places where space is folded: wrong doors, and the two sides of the room once the Sleeper stands up.
## Whatever goes in one side comes out of the other. The anchor remembers its way through as a list of Folds.

const MOUTH := 11.0  ## how close to the middle of a door counts as going in
const SEAM := 7.0  ## how close to the side walls the room folds over
const TONES := [Color("acd152"), Color("bd86d6")]


## One passage, seen from the diver's end of the chain.
class Fold:
	var enter: Vector2
	var exit: Vector2
	var key: StringName  ## which side was gone into
	var back: StringName  ## which side that is from the other end
	var heading := Vector2.ZERO  ## way it comes out; zero keeps the old one
	var seal := false  ## comes out behind the Sleeper's head

	func reversed() -> Fold:
		var f := Fold.new()
		f.enter = exit
		f.exit = enter
		f.key = back
		f.back = key
		return f


class Gate:
	var at: Vector2  ## middle of the opening
	var twin: Gate
	var key: StringName
	var tone := 0
	var left := 0.0
	var grown := 0.0
	var aims_at := Vector2.INF  ## set on the door behind the head
	var sprite: Sprite2D


var world: World
var gates: Array[Gate] = []
var folded := false  ## the sides of the room meet
var seam := 0.0  ## how far the seams have faded in
var on_neck: Callable  ## hits the seal, returns where the diver comes down

var _age := 0.0
var _count := 0


func _init(w: World) -> void:
	world = w
	material = Art.unlit(true)


# ------------------------------------------------------------------------ doors
## Opens a pair. With `aims_at`, what comes out of `b` flies straight there.
func open(a: Vector2, b: Vector2, tone: int, seconds: float, aims_at := Vector2.INF) -> void:
	_count += 1
	var one := _gate(a, tone, seconds, StringName("%da" % _count))
	var two := _gate(b, tone, seconds, StringName("%db" % _count))
	one.twin = two
	two.twin = one
	two.aims_at = aims_at
	Sfx.play(&"gate")


func _gate(at: Vector2, tone: int, seconds: float, key: StringName) -> Gate:
	var g := Gate.new()
	g.at = at
	g.tone = tone
	g.left = seconds
	g.key = key
	g.sprite = Art.sprite("gate", 8, false, false)
	g.sprite.position = at + Vector2(0, 16)  # sorted by its foot
	g.sprite.offset = Vector2(0, -20)
	world._actors.add_child(g.sprite)
	world.fx.ring(at, 26.0, TONES[tone], 0.4)
	world.fx.burst(at, TONES[tone], 14, 90.0)
	gates.append(g)
	return g


func shut(tone := -1) -> void:
	for g in gates:
		if tone < 0 or g.tone == tone:
			g.left = 0.0


## The open door on the floor that leads to the seal, if there is one.
func seal_gate() -> Gate:
	for g in gates:
		if g.twin.aims_at != Vector2.INF and g.left > 0.0:
			return g
	return null


func tick(dt: float) -> void:
	_age += dt
	seam = move_toward(seam, 1.0 if folded else 0.0, dt * 1.5)
	for i in range(gates.size() - 1, -1, -1):
		var g := gates[i]
		g.left -= dt
		g.grown = move_toward(g.grown, 1.0 if g.left > 0.0 else 0.0, dt * 4.0)
		g.sprite.frame = g.tone * 4 + int(_age * 8.0) % 4
		g.sprite.scale = Vector2(maxf(0.05, g.grown), 0.6 + 0.4 * g.grown)
		if g.left < 1.2:  # flickers before it goes
			g.sprite.modulate.a = 0.55 + 0.45 * signf(sin(_age * 34.0))
		if g.left <= 0.0:
			_spit_out(g)
			if g.grown <= 0.0:
				g.sprite.queue_free()
				gates.remove_at(i)
	queue_redraw()


## A closing door lets go of the chain. The anchor comes home from this side of it.
func _spit_out(g: Gate) -> void:
	var a := world.player.anchor
	for i in a.folds.size():
		if a.folds[i].key == g.key or a.folds[i].back == g.key:
			var at := a.folds[i].enter
			a.folds = a.folds.slice(0, i)
			a.global_position = at
			world.fx.burst(at, TONES[g.tone], 8, 90.0)
			if a.state != Anchor.HELD:
				a.haul()
			return


# --------------------------------------------------------------------- crossing
## The fold that a step from `a` to `b` goes into, or null.
func cross(a: Vector2, b: Vector2) -> Fold:
	for g in gates:
		if g.grown < 0.8 or g.left <= 0.0 or g.aims_at != Vector2.INF:
			continue
		if g.at.distance_to(b) < MOUTH and g.at.distance_to(a) >= g.at.distance_to(b) and a.distance_to(g.at) > 2.0:
			return _through(g, (b - a).normalized())
	if folded:
		var r := world.room.rect
		if b.x < r.position.x + SEAM and b.x < a.x:
			return _over(b, Vector2(r.end.x - SEAM - 1.0, b.y), &"L", &"R")
		if b.x > r.end.x - SEAM and b.x > a.x:
			return _over(b, Vector2(r.position.x + SEAM + 1.0, b.y), &"R", &"L")
	return null


func _through(g: Gate, dir: Vector2) -> Fold:
	var f := Fold.new()
	var out := g.twin
	f.enter = g.at
	f.key = g.key
	f.back = out.key
	if out.aims_at != Vector2.INF:
		f.seal = true
		f.heading = out.at.direction_to(out.aims_at)
		f.exit = out.at
	else:
		f.exit = out.at + dir * (MOUTH + 2.0)
	for spot: Vector2 in [g.at, out.at]:
		world.fx.ring(spot, 18.0, TONES[g.tone], 0.25)
		world.fx.burst(spot, TONES[g.tone], 8, 100.0)
	Sfx.play(&"gate", 0.08, -5.0, 1.3)
	return f


func _over(enter: Vector2, exit: Vector2, key: StringName, back: StringName) -> Fold:
	var f := Fold.new()
	f.enter = enter
	f.exit = exit
	f.key = key
	f.back = back
	world.fx.burst(enter, TONES[1], 6, 70.0)
	world.fx.burst(exit, TONES[1], 6, 70.0)
	return f


# ---------------------------------------------------------------------- drawing
func _draw() -> void:
	var glow := Art.tex("glow")
	for g in gates:
		var r := (26.0 + 3.0 * sin(_age * 5.0)) * g.grown
		draw_texture_rect(glow, Rect2(g.at - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(TONES[g.tone], 0.3))
	if seam > 0.0:
		var room := world.room.rect
		for side in 2:
			var x := room.position.x if side == 0 else room.end.x
			var into := 1.0 if side == 0 else -1.0
			for i in 5:
				var wide := (16.0 - i * 3.0) * seam
				draw_rect(Rect2(x if side == 0 else x - wide, room.position.y, wide, room.size.y), Color(TONES[1], 0.055))
			for i in 26:  # motes drifting into the seam
				var t := fposmod(_age * (0.35 + 0.05 * (i % 5)) + i * 0.37, 1.0)
				var y := room.position.y + fposmod(i * 47.0 + _age * 6.0, room.size.y)
				draw_rect(Rect2(Vector2(x + into * (1.0 - t) * 24.0, y).round(), Vector2(1, 2)), Color(TONES[1].lightened(0.3), t * seam))
