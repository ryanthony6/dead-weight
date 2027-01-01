class_name Ambience
extends Node2D
## Everything in a room that is only there to look alive: water light, plants, fish, drifting specks,
## dark shapes in front, the vignette and the ripple on big hits. Nothing here touches the fight.
## World makes one per room and calls setup(); it puts its own parts into the room's node order.

const PLANT_COUNT := [22, 34, 26, 24, 20, 0, 24, 16]
const FISH_COUNT := [6, 13, 7, 4, 0, 0, 10, 8]  ## nothing swims in the city, or indoors
const PLANKTON := 15
const PAD := 8  ## empty columns added beside each plant frame, so it can lean without being cut off
const CORNER := 96.0  ## size of the foreground shapes
const HUD_LEFT := Vector2(132, 52)
const HUD_RIGHT := Vector2(82, 36)
const RIPPLE_TIME := 0.55
const SILL := 9.0  ## how far up the wall the portholes sit

## What the vignette fades to and how strong it is, per depth.
const EDGE := [Color("0d0a18"), Color("140a24"), Color("04050f"), Color("02040c"), Color("020a0b"), Color("140b10"), Color("0b1830"), Color("050d26")]
const EDGE_POWER := [0.5, 0.42, 0.62, 0.72, 0.7, 0.45, 0.4, 0.6]
const BREATH := 6.5  ## seconds for the city to breathe in and out
const EYES := 9


class Plant:
	var item: Sprite2D
	var root: Vector2
	var stiff: float
	var bend := 0.0
	var speed := 0.0
	var lean := 0.0  ## where the things around it push it
	var shown := 0.0
	var glows := false


class Fish:
	var pos: Vector2
	var vel: Vector2
	var kind: int
	var school: int
	var panic := 0.0
	var beat := 0.0


class Spark:  ## one glowing speck of plankton
	var home: Vector2
	var pos: Vector2
	var tone: Color
	var phase: float
	var heat := 0.0


class Shade:  ## a dark shape close to the camera
	var side: Vector2  ## the edge it belongs to: x -1 left, 1 right; y -1 top, 1 bottom, in between for the middle
	var frame: int
	var flip: bool
	var alpha := 0.0


class Eyes:  ## a pair in the dark that shuts when you look its way
	var at: Vector2
	var gap: int
	var tone: Color
	var open := 0.0
	var wait: float


class Bubble:
	var pos: Vector2
	var age := 0.0
	var life: float
	var size: int
	var phase: float


static var live: Ambience  ## the current room's, for code that has no World at hand
static var _web: Texture2D
static var _plant_sheets := {}

var world: World
var depth := 0
var theme := "wreck"

var _plants: Array[Plant] = []
var _fish: Array[Fish] = []
var _goals: Array[Vector2] = []
var _sparks: Array[Spark] = []
var _shades: Array[Shade] = []
var _bubbles: Array[Bubble] = []
var _eyes: Array[Eyes] = []
var _rings: Array[Vector4] = []  ## world x, world y, age, strength
var _crowd: Array[Vector2] = []  ## where actors are this frame
var _beams: PackedVector4Array = []
var _turn := 0
var _time := 0.0
var _next_bubble := 0.6

var _fish_layer: Node2D
var _glow_layer: Node2D
var _front: Node2D
var _screen: CanvasLayer
var _motes: ColorRect
var _seams: ColorRect
var _ripple: ColorRect


func _ready() -> void:
	set_process(false)  # until setup() is through


func setup(w: World) -> void:
	world = w
	depth = Game.run.depth
	theme = Game.THEMES[depth]
	var stage := world.room.get_parent()
	stage.add_child(self)
	stage.move_child(self, world.room.get_index() + 1)
	if DisplayServer.get_name() == "headless":
		return
	live = self
	if depth == 0:
		_add_beams(stage)
	elif depth == 1:
		_add_caustics()
	elif depth == Game.ATLANTIS:  # the sun falls through the dome. Fainter than elsewhere, the floor is pale already
		_add_caustics().set_shader_parameter("power", 0.09)
		var sun := _add_beams(stage)
		sun.set_shader_parameter("tint", Color("fde39a"))
		sun.set_shader_parameter("power", 0.09)
	elif depth == Game.TIDE:  # the moon does here, colder and lower
		_add_caustics().set_shader_parameter("power", 0.06)
		var moon := _add_beams(stage)
		moon.set_shader_parameter("tint", Color("a9d6ff"))
		moon.set_shader_parameter("power", 0.1)
	elif depth == Game.CITY:
		_add_seams()
		_add_eyes()
	if _have("plants_"):
		_plant_edges()

	_fish_layer = Node2D.new()
	_fish_layer.draw.connect(_draw_fish)
	stage.add_child(_fish_layer)
	stage.move_child(_fish_layer, world.player.get_parent().get_index() + 1)
	for i in FISH_COUNT[depth]:
		_add_fish(i)
	_glow_layer = Node2D.new()
	_glow_layer.material = Art.unlit(true)
	_glow_layer.draw.connect(_draw_glow)
	stage.add_child(_glow_layer)
	stage.move_child(_glow_layer, _fish_layer.get_index() + 1)
	if depth in [2, Game.MIDNIGHT]:
		for i in PLANKTON:
			_add_spark(i)
	_front = Node2D.new()
	_front.material = Art.unlit()
	_front.draw.connect(_draw_front)
	stage.add_child(_front)
	if _have("foreground_"):
		_add_shades()

	_screen = CanvasLayer.new()
	add_child(_screen)
	_screen.layer = 1
	if depth in [2, Game.MIDNIGHT, Game.CITY, Game.ATLANTIS]:
		_motes = _full_rect("motes")
	if depth == Game.CITY:  # here it drifts up, slowly, and it is green
		_motes.material.set_shader_parameter("fall", -5.0)
		_motes.material.set_shader_parameter("tint", Color("acd152"))
		_motes.material.set_shader_parameter("amount", 0.42)
	elif depth == Game.ATLANTIS:  # gold dust, almost standing still
		_motes.material.set_shader_parameter("fall", 2.0)
		_motes.material.set_shader_parameter("tint", Color("fdeea0"))
	var edge := _full_rect("vignette")
	edge.material.set_shader_parameter("tint", EDGE[depth])
	edge.material.set_shader_parameter("amount", EDGE_POWER[depth])
	_ripple = _full_rect("ripple")
	_ripple.visible = false
	set_process(true)


func _exit_tree() -> void:
	if live == self:
		live = null


# ------------------------------------------------------------------ outside events
## Pushes plants and fish away from `pos` and wakes the plankton. `force` 1 is a normal slam.
func disturb(pos: Vector2, radius: float, force: float) -> void:
	for p in _plants:
		var d := p.root + Vector2(0, -10) - pos
		if d.length() < radius:
			p.speed += signf(d.x if d.x != 0.0 else 1.0) * 130.0 * force * (1.0 - d.length() / radius)
	for f in _fish:
		var d := f.pos - pos
		if d.length() < radius * 1.3:
			f.panic = 1.2
			f.vel += d.normalized() * 150.0 * force
	for s in _sparks:
		if s.pos.distance_to(pos) < radius * 1.4:
			s.heat = 1.0


## Bends the picture outward from `pos`. Strength 1 suits a slam, 3 the whale.
func ripple(pos: Vector2, strength: float) -> void:
	if _ripple == null:
		return
	if _rings.size() >= 3:
		_rings.pop_front()
	_rings.append(Vector4(pos.x, pos.y, 0.0, strength * 4.0 * float(Game.settings.shake)))
	_ripple.visible = true


# -------------------------------------------------------------------------- setup
func _have(sheet: String) -> bool:
	return ResourceLoader.exists(Art.DIR + sheet + theme + ".png")


func _shader(name: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/fx/%s.gdshader" % name)
	return m


func _full_rect(shader: String) -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.material = _shader(shader)
	_screen.add_child(r)
	return r


## A quad over the playable floor.
func _floor_quad(shader: String) -> ColorRect:
	var r := ColorRect.new()
	r.position = world.room.rect.position
	r.size = world.room.rect.size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.material = _shader(shader)
	r.material.set_shader_parameter("size", r.size)
	return r


func _add_caustics() -> ShaderMaterial:
	var r := _floor_quad("caustics")
	r.material.set_shader_parameter("open_floor", _open_floor())
	r.material.set_shader_parameter("web", _caustic_web())
	add_child(r)
	return r.material


## One pixel per tile of the playable area: white where there is floor.
func _open_floor() -> Texture2D:
	var cells := Vector2i(world.room.rect.size / Room.T)
	var open := Image.create_empty(cells.x, cells.y, false, Image.FORMAT_L8)
	for y in cells.y:
		for x in cells.x:
			var v := world.room.value(Vector2i(x + 1, y + 2))
			if v == 0 or v == Room.PROP:
				open.set_pixel(x, y, Color.WHITE)
	return ImageTexture.create_from_image(open)


## A tiling web of soft lines: the borders between cells of warped cellular noise.
static func _caustic_web() -> Texture2D:
	if _web == null:
		var n := FastNoiseLite.new()
		n.seed = 7
		n.noise_type = FastNoiseLite.TYPE_CELLULAR
		n.frequency = 0.045
		n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		n.domain_warp_enabled = true
		n.domain_warp_amplitude = 10.0
		n.domain_warp_frequency = 0.03
		n.fractal_type = FastNoiseLite.FRACTAL_NONE
		_web = ImageTexture.create_from_image(n.get_seamless_image(128, 128, true))
	return _web


func _add_seams() -> void:
	var picture: Sprite2D
	for n in world.room.get_children():
		if n is Sprite2D:
			picture = n
			break
	if picture == null:
		return
	_seams = _floor_quad("seams")
	_seams.material.set_shader_parameter("floor_picture", picture.texture)
	_seams.material.set_shader_parameter("picture_offset", _seams.position - picture.position)
	_seams.material.set_shader_parameter("open_floor", _open_floor())
	_seams.material.set_shader_parameter("dark", _seam_tone())
	add_child(_seams)


## Brightness below which a pixel of the plain floor tiles is one of the darkest few.
func _seam_tone() -> float:
	var img := Art.tex("tiles_" + theme if _have("tiles_") else "tiles_" + world.room.theme).get_image()
	if img.is_compressed():
		img.decompress()
	var tones: Array[float] = []
	for y in 16:
		for x in 64:
			var c := img.get_pixel(x, y)
			tones.append(c.r * 0.35 + c.g * 0.5 + c.b * 0.15)
	tones.sort()
	return tones[tones.size() / 14] + 0.002


## In walls, in pits, and just outside the room.
func _add_eyes() -> void:
	var room := world.room
	var spots: Array[Vector2] = []
	for y in range(0, room.size.y):
		for x in range(0, room.size.x):
			var c := Vector2i(x, y)
			var v := room.value(c)
			if (v == Room.WALL and room.value(c + Vector2i.DOWN) == Room.WALL) or v == 3:
				spots.append(room.centre(c))
	spots.shuffle()
	for p in spots:
		if _eyes.size() >= EYES:
			break
		if _eyes.any(func(e: Eyes) -> bool: return e.at.distance_to(p) < 70.0):
			continue
		var e := Eyes.new()
		e.at = p.round()
		e.gap = randi_range(3, 5)
		e.tone = [Art.GOLD, Color("acd152"), Color("acd152")].pick_random()
		e.wait = randf_range(1.0, 9.0)
		_eyes.append(e)


func _add_beams(stage: Node) -> ShaderMaterial:
	var r := world.room.rect
	var tries := 0
	while _beams.size() < 4 and tries < 40:
		tries += 1
		var slot := _beams.size()
		var x := r.size.x * (slot + randf_range(0.1, 0.9)) / 4.6
		var here := r.position.x + x
		if world.doors.any(func(d: Door) -> bool: return absf(d.position.x - here) < 30.0) and tries < 30:
			continue
		_beams.append(Vector4(x, randf_range(20, 34), r.size.y * randf_range(0.62, 0.92), randf() * TAU))
	var q := _floor_quad("beams")
	q.position.y -= SILL  # they start at the portholes, on the wall
	q.size.y += SILL
	q.material.set_shader_parameter("size", q.size)
	q.material.set_shader_parameter("beams", _beams)
	q.material.set_shader_parameter("count", _beams.size())
	stage.add_child(q)
	stage.move_child(q, world.player.get_parent().get_index() + 1)
	return q.material


## Copies the four plants onto a sheet with room to lean either way.
static func _plant_sheet(name: String) -> Texture2D:
	if not _plant_sheets.has(name):
		var src := Art.tex("plants_" + name).get_image()
		if src.is_compressed():
			src.decompress()
		src.convert(Image.FORMAT_RGBA8)
		var w := src.get_width() / 4
		var out := Image.create_empty((w + PAD * 2) * 4, src.get_height(), false, Image.FORMAT_RGBA8)
		for i in 4:
			out.blit_rect(src, Rect2i(i * w, 0, w, src.get_height()), Vector2i(i * (w + PAD * 2) + PAD, 0))
		_plant_sheets[name] = ImageTexture.create_from_image(out)
	return _plant_sheets[name]


## Clumps along the walls, clear of doors, the way in and anything standing on the floor.
func _plant_edges() -> void:
	var room := world.room
	var spots: Array[Vector2] = []
	for y in range(2, room.size.y - 1):
		for x in range(1, room.size.x - 1):
			var c := Vector2i(x, y)
			if room.value(c) != 0 or room.marks.has(c) or world.terrain.crowded(room.centre(c)):
				continue
			var at := Vector2(c * Room.T)
			if room.value(c + Vector2i.UP) == Room.WALL:
				spots.append(at + Vector2(randf_range(3, 13), randf_range(3, 6)))
			elif room.value(c + Vector2i.DOWN) == Room.WALL:
				spots.append(at + Vector2(randf_range(3, 13), 16.0))
			elif room.value(c + Vector2i.LEFT) == Room.WALL:
				spots.append(at + Vector2(randf_range(2, 5), randf_range(6, 15)))
			elif room.value(c + Vector2i.RIGHT) == Room.WALL:
				spots.append(at + Vector2(randf_range(11, 14), randf_range(6, 15)))
	spots = spots.filter(func(p: Vector2) -> bool:
		if p.distance_to(room.start) < 44.0:
			return false
		return not room.door_spots.any(func(d: Vector2) -> bool: return p.distance_to(d) < 34.0))
	var shared := _shader("sway")
	shared.set_shader_parameter("reach", [1.6, 2.2, 1.3, 1.0, 1.8, 0.0, 1.8, 2.0][depth])
	while _plants.size() < PLANT_COUNT[depth] and not spots.is_empty():
		var heart: Vector2 = spots.pick_random()
		var kind := randi() % 4
		var near := spots.filter(func(p: Vector2) -> bool: return p.distance_to(heart) < 26.0)
		near.shuffle()
		var clump: Array[Vector2] = []
		for p: Vector2 in near:
			if clump.size() < 3 and clump.all(func(q: Vector2) -> bool: return p.distance_to(q) > 11.0):
				clump.append(p)
				_add_plant(p, kind if randf() < 0.4 else randi() % 4, shared)
		# keep bare stretches between the clumps
		spots = spots.filter(func(p: Vector2) -> bool: return p.distance_to(heart) > 30.0)


func _add_plant(root: Vector2, kind: int, shared: ShaderMaterial) -> void:
	var p := Plant.new()
	p.root = root.round()
	p.stiff = [[1.0, 0.7, 0.0, 0.35], [1.0, 0.8, 0.35, 0.15], [1.0, 0.6, 0.9, 0.3], [0.3, 0.5, 0.2, 0.6], [0.9, 0.7, 0.5, 0.3], [], [0.8, 0.7, 0.5, 0.4], [0.5, 0.9, 0.3, 0.6]][depth][kind]
	p.glows = depth == 2 and kind == 0
	var s := Sprite2D.new()
	s.texture = _plant_sheet(theme)
	s.hframes = 4
	s.frame = kind
	s.offset = Vector2(0, -12)
	s.position = p.root
	s.flip_h = randf() < 0.5
	s.material = shared
	s.self_modulate = Color.WHITE.darkened(randf_range(0.0, 0.16))
	s.set_instance_shader_parameter("phase", randf() * TAU + root.x * 0.03)
	p.item = s
	world.player.get_parent().add_child(s)
	_plants.append(p)


func _add_fish(i: int) -> void:
	var f := Fish.new()
	f.school = i / 5
	f.kind = f.school % 3 if depth not in [2, Game.MIDNIGHT] else 2 - f.school % 2
	if f.school >= _goals.size():
		_goals.append(_fish_goal())
	f.pos = _goals[f.school] + Vector2(randf_range(-26, 26), randf_range(-18, 18))
	f.beat = randf() * 10.0
	_fish.append(f)


func _fish_goal() -> Vector2:
	var r := world.room.rect.grow(-26.0)
	return Vector2(randf_range(r.position.x, r.end.x), randf_range(r.position.y, r.end.y))


func _add_spark(i: int) -> void:
	var s := Spark.new()
	s.home = _fish_goal() if i % 3 == 0 or _sparks.is_empty() else _sparks[-1].home + Vector2(randf_range(-24, 24), randf_range(-18, 18))
	s.pos = s.home
	s.phase = randf() * TAU
	s.tone = [Art.FOAM, Art.FOAM, Art.LILAC][i % 3]
	_sparks.append(s)


func _add_shades() -> void:
	var spots := [
		[Vector2(-1, 1), 0, false],
		[Vector2(1, 1), 0, true],
		[Vector2(1, randf_range(-0.1, 0.3)), 2, true],
		[Vector2(-1, randf_range(0.0, 0.3)), 2, false],
	]
	spots.remove_at(randi() % 4)
	for a: Array in spots:
		var s := Shade.new()
		s.side = a[0]
		s.frame = a[1]
		s.flip = a[2]
		_shades.append(s)


# ------------------------------------------------------------------------ running
func _process(dt: float) -> void:
	if world.player == null:
		return
	_time += dt
	_turn += 1
	_crowd.clear()
	_crowd.append(world.player.global_position)
	if world.player.anchor.state != Anchor.HELD:
		_crowd.append(world.player.anchor.global_position)
	for e in world.enemies:
		if not e.gone:
			_crowd.append(e.global_position)
	_tick_plants(dt)
	_tick_fish(dt)
	_tick_sparks(dt)
	_tick_bubbles(dt)
	_tick_eyes(dt)
	_tick_shades(dt)
	_tick_ripple(dt)
	if _motes:
		_motes.material.set_shader_parameter("camera", _view().position)
	if _seams:
		_seams.material.set_shader_parameter("breath", breath())
	_fish_layer.queue_redraw()
	_glow_layer.queue_redraw()
	_front.queue_redraw()


## 0 breathed out, 1 breathed in. In slowly, a short hold, out faster.
func breath() -> float:
	var k := fmod(_time, BREATH) / BREATH
	return smoothstep(0.0, 0.5, k) * (1.0 - smoothstep(0.62, 0.95, k))


## The part of the world on screen.
func _view() -> Rect2:
	var t := get_viewport().get_canvas_transform()
	return Rect2(-t.origin / t.get_scale(), get_viewport_rect().size / t.get_scale())


func _tick_plants(dt: float) -> void:
	for i in _plants.size():
		var p := _plants[i]
		if (i + _turn) % 3 == 0:
			p.lean = 0.0
			for at in _crowd:
				var dx := p.root.x - at.x
				if absf(dx) < 17.0 and absf(p.root.y - 5.0 - at.y) < 17.0:
					p.lean += (7.5 if dx >= 0.0 else -7.5) * (1.0 - absf(dx) / 17.0)
		p.speed += ((clampf(p.lean, -8.0, 8.0) - p.bend) * 95.0 - p.speed * 7.0) * dt
		p.bend = clampf(p.bend + p.speed * dt, -9.0, 9.0)
		var want := p.bend * p.stiff
		if absf(want - p.shown) > 0.15:
			p.shown = want
			p.item.set_instance_shader_parameter("bend", want)


func _tick_fish(dt: float) -> void:
	for g in _goals.size():
		if randf() < dt * 0.22:
			_goals[g] = _fish_goal()
	var r := world.room.rect.grow(-8.0)
	for i in _fish.size():
		var f := _fish[i]
		var goal := _goals[f.school] + Vector2.from_angle(i * 2.4) * 20.0
		var pull := (goal - f.pos).limit_length(40.0) * 0.9
		for at in _crowd:
			var d := f.pos - at
			if d.length_squared() < 1700.0:
				f.panic = maxf(f.panic, 0.5)
				pull += d.normalized() * 420.0
		f.panic = maxf(0.0, f.panic - dt)
		var top := 26.0 if f.panic <= 0.0 else 120.0
		f.vel = (f.vel + pull * dt * 2.0).limit_length(maxf(top, f.vel.length() - 260.0 * dt))
		f.pos += f.vel * dt + Vector2(0, sin(_time * 1.7 + i) * 3.0 * dt)
		if not r.has_point(f.pos):
			f.pos = f.pos.clamp(r.position, r.end)
			f.vel = f.vel.bounce((r.get_center() - f.pos).normalized()) * 0.6
		f.beat += dt * (4.0 + f.vel.length() * 0.14)


func _tick_sparks(dt: float) -> void:
	for s in _sparks:
		s.heat = maxf(0.0, s.heat - dt * 0.6)
		s.pos = s.home + Vector2(sin(_time * 0.4 + s.phase) * 9.0, cos(_time * 0.31 + s.phase * 2.0) * 6.0)
		for at in _crowd:
			var d := s.pos - at
			if d.length_squared() < 900.0:
				s.heat = minf(1.0, s.heat + dt * 5.0)
				s.home += d.normalized() * 14.0 * dt


## Little rings of air from the helmet, on top of the plain specks the diver already makes.
func _tick_bubbles(dt: float) -> void:
	_next_bubble -= dt * (2.2 if world.player.velocity.length() > 120.0 else 1.0)
	if _next_bubble <= 0.0 and Game.run.hp > 0:
		_next_bubble = randf_range(0.5, 1.3)
		var b := Bubble.new()
		b.pos = world.player.global_position + Vector2(randf_range(-5, 5), -18)
		b.life = randf_range(0.9, 1.6)
		b.size = randi_range(1, 2)
		b.phase = randf() * TAU
		_bubbles.append(b)
	for i in range(_bubbles.size() - 1, -1, -1):
		var b := _bubbles[i]
		b.age += dt
		b.pos += Vector2(sin(b.age * 6.0 + b.phase) * 9.0, -20.0 - 14.0 * b.age) * dt
		if b.age > b.life:
			_bubbles.remove_at(i)


func _tick_eyes(dt: float) -> void:
	var me := world.player.global_position
	for e in _eyes:
		var d := e.at - me
		var seen := d.length() < 58.0 or (d.length() < 260.0 and absf(world.player.aim.angle_to(d)) < 0.24)
		e.wait -= dt
		if seen:  # shut, and it takes them a while to dare again
			e.open = move_toward(e.open, 0.0, dt * 9.0)
			e.wait = maxf(e.wait, randf_range(1.2, 4.0))
		elif e.wait > 0.0:
			e.open = move_toward(e.open, 0.0, dt * 5.0)
		else:
			e.open = move_toward(e.open, 1.0, dt * 1.1)
			if e.wait < -7.0:
				e.wait = randf_range(0.12, 3.5)  # a blink, or gone for a bit


func _tick_shades(dt: float) -> void:
	var view := _view()
	for s in _shades:
		var box := _shade_box(s, view)
		var seen := box.grow_individual(-14, -8, -14, -2)
		var hidden := _crowd.any(func(at: Vector2) -> bool: return seen.has_point(at + Vector2(0, -6)))
		var on_hud := box.intersects(Rect2(view.position, HUD_LEFT)) \
				or box.intersects(Rect2(view.end.x - HUD_RIGHT.x, view.position.y, HUD_RIGHT.x, HUD_RIGHT.y))
		var want := 0.0 if on_hud else (0.12 if hidden else 0.82)
		s.alpha = move_toward(s.alpha, want, dt * (4.0 if want < s.alpha else 1.4))


## Sits at the screen edge when the camera is as far that way as it goes, and slides off a third
## faster than the floor when it moves back.
func _shade_box(s: Shade, view: Rect2) -> Rect2:
	var c := view.get_center()
	var half := view.size / 2.0
	var middle := Vector2(world.room.size) * Room.T / 2.0
	var travel := (middle - half + Vector2(6, 6)).max(Vector2.ZERO)
	var at := (c + (middle + travel * s.side - c) * 1.32 + half * s.side).round()
	var x := at.x - (CORNER if s.flip else 0.0)
	var y := at.y - (CORNER if s.frame == 0 else CORNER / 2.0)
	return Rect2(x, y, CORNER, CORNER)


func _tick_ripple(dt: float) -> void:
	if _rings.is_empty():
		return
	for i in range(_rings.size() - 1, -1, -1):
		_rings[i].z += dt
		if _rings[i].z >= RIPPLE_TIME:
			_rings.remove_at(i)
	_ripple.visible = not _rings.is_empty()
	var sent := PackedVector4Array()
	var to_screen := get_viewport().get_canvas_transform()
	for i in 3:
		if i < _rings.size():
			var r := _rings[i]
			var k := r.z / RIPPLE_TIME
			var at := to_screen * Vector2(r.x, r.y)
			sent.append(Vector4(at.x, at.y, 10.0 + 40.0 * sqrt(r.w) * (1.0 - pow(1.0 - k, 2.0)) * 1.2, r.w * (1.0 - k)))
		else:
			sent.append(Vector4.ZERO)
	_ripple.material.set_shader_parameter("rings", sent)


# ------------------------------------------------------------------------ drawing
## Portholes the beams come through, on the wall behind everything.
func _draw() -> void:
	for b in _beams if depth == 0 else []:
		var c := (world.room.rect.position + Vector2(b.x, -SILL)).round()
		draw_circle(c, 6.0, Color("2f2131"))
		draw_circle(c, 5.0, Color("a8432e"))
		draw_circle(c, 4.0, Color("2f2131"))
		draw_circle(c, 3.4, Color("79d3b2"))
		draw_rect(Rect2(c + Vector2(-2, -2), Vector2(2, 1)), Color("c8f2d4"))
		draw_rect(Rect2(c + Vector2(-4, -4), Vector2(1, 1)), Color("f8c450"))


func _draw_fish() -> void:
	var t := Art.tex("fish")
	for f in _fish:
		_fish_layer.draw_rect(Rect2((f.pos + Vector2(-2, 9)).round(), Vector2(5, 1)), Color(Art.INK, 0.25))
	for f in _fish:
		var box := Art.cell(t, f.kind * 2 + int(f.beat) % 2, 6)
		var wide := -10.0 if f.vel.x < 0.0 else 10.0
		_fish_layer.draw_texture_rect_region(t, Rect2((f.pos - Vector2(5, 4)).round(), Vector2(wide, 8)), box, Color(0.86, 0.9, 0.95, 0.9))
	for b in _bubbles:
		var c := b.pos.round()
		var a := 0.75 if b.age < b.life - 0.12 else 1.0
		var r := b.size if b.age < b.life - 0.12 else b.size + 1
		var tone := Color(Art.MINT, a)
		_fish_layer.draw_rect(Rect2(c + Vector2(-r + 1, -r), Vector2(r * 2 - 1, 1)), tone)
		_fish_layer.draw_rect(Rect2(c + Vector2(-r + 1, r), Vector2(r * 2 - 1, 1)), tone)
		_fish_layer.draw_rect(Rect2(c + Vector2(-r, -r + 1), Vector2(1, r * 2 - 1)), tone)
		_fish_layer.draw_rect(Rect2(c + Vector2(r, -r + 1), Vector2(1, r * 2 - 1)), tone)
		if r == 2:
			_fish_layer.draw_rect(Rect2(c + Vector2(-1, -1), Vector2.ONE), Color.WHITE)


func _draw_glow() -> void:
	var t := Art.tex("glow")
	for s in _sparks:
		var dim := 0.16 + 0.10 * sin(_time * 1.1 + s.phase) + 0.55 * s.heat
		var r := 9.0 + 9.0 * s.heat
		_glow_layer.draw_texture_rect(t, Rect2(s.pos - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(s.tone, dim * 0.55))
		_glow_layer.draw_rect(Rect2(s.pos.round(), Vector2(1, 1) if s.heat < 0.4 else Vector2(2, 2)), Color(s.tone, 0.45 + dim))
	for e in _eyes:
		if e.open > 0.05:
			var tall := 1.0 if e.open < 0.4 else (2.0 if e.open < 0.8 else 3.0)
			var look := (world.player.global_position - e.at).normalized().round()
			_glow_layer.draw_texture_rect(t, Rect2(e.at - Vector2(16, 12), Vector2(32, 24)), false, Color(e.tone, 0.13 * e.open))
			for side: float in [-1.0, 1.0]:
				var c := e.at + Vector2(side * e.gap - 1.0, -floorf(tall / 2.0))
				_glow_layer.draw_rect(Rect2(c, Vector2(3, tall)), Color(e.tone, 0.75 * e.open))
				if tall > 2.0:  # what little light there is catches one side
					_glow_layer.draw_rect(Rect2(c + Vector2(1, 1) + look, Vector2.ONE), Color(1, 1, 1, 0.8))
	for p in _plants:
		if p.glows:
			var at := p.root + Vector2(p.shown * 0.7, -18)
			_glow_layer.draw_texture_rect(t, Rect2(at - Vector2(15, 15), Vector2(30, 30)), false, Color(Art.GOLD, 0.16 + 0.03 * sin(_time * 2.0 + p.root.x)))


func _draw_front() -> void:
	if _shades.is_empty():
		return
	var t := Art.tex("foreground_" + theme)
	var view := _view()
	for s in _shades:
		if s.alpha > 0.01:
			var box := _shade_box(s, view)
			if s.flip:
				box.size.x = -box.size.x
			_front.draw_texture_rect_region(t, box, Art.cell(t, s.frame, 3), Color(1, 1, 1, s.alpha))
