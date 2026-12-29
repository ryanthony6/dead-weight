class_name LightShafts
extends Feature
## Columns of cold light the Stargazer calls down from the water above. Each one marks the floor first.

signal retraced(at: Vector2)  ## one that fell on the diver's own trail

const TALL := 260.0
const GLOW := Color("79d3b2")


class Shaft:
	var at := Vector2.ZERO
	var r := 26.0
	var wait := 0.0  ## before the mark shows
	var guide := 0.8
	var glare := 0.0  ## seconds the light still shows after striking
	var mark: Fx.Mark
	var trail := false


var source := ""
var list: Array[Shaft] = []
var _light := Node2D.new()


static func install(w: World, title: String) -> LightShafts:
	var s := LightShafts.new()
	s.world = w
	s.land = w.terrain
	s.source = title
	w.terrain.add_child(s)
	w.terrain.parts.append(s)
	s._light.material = Art.unlit(true)
	s._light.z_index = 1
	s._light.draw.connect(s._draw_light)
	w._actors.add_child(s._light)
	return s


## `guide` seconds of warning, starting `wait` seconds from now.
func drop(at: Vector2, r: float, guide: float, wait := 0.0, trail := false) -> void:
	if world.room.wall_at(at) or not world.room.rect.has_point(at):
		return
	var s := Shaft.new()
	s.at = at
	s.r = r
	s.guide = guide
	s.wait = wait
	s.trail = trail
	list.append(s)


func clear() -> void:
	for s in list:
		if s.mark:
			world.fx.cancel(s.mark)
	list.clear()
	_light.queue_redraw()


func remove() -> void:
	clear()
	world.terrain.parts.erase(self)
	_light.queue_free()
	queue_free()


func tick(dt: float) -> void:
	for s: Shaft in list.duplicate():
		if s.glare > 0.0:
			s.glare -= dt
			if s.glare <= 0.0:
				list.erase(s)
			continue
		if s.wait > 0.0:
			s.wait -= dt
			continue
		if s.mark == null:
			s.mark = world.fx.warn_circle(s.at, s.r, s.guide)
		s.guide -= dt
		if s.guide <= 0.0:
			_strike(s)
	_light.queue_redraw()


func _strike(s: Shaft) -> void:
	s.glare = 0.34
	world.fx.ring(s.at, s.r + 5.0, Art.MINT, 0.25, 3.0)
	world.fx.burst(s.at, Art.MINT, 10, 130.0, {rise = 60.0})
	world.smash_props(s.at, s.r)
	world.shake(1.6)
	Sfx.play(&"shaft", 0.08, -4.0)
	world.hurt_player_circle(s.at, s.r - 3.0, source)
	if s.trail:
		retraced.emit(s.at)


func _draw_light() -> void:
	for s in list:
		if s.wait > 0.0:
			continue
		var top := s.at - Vector2(0, TALL)
		if s.glare <= 0.0:  # a thread of light, so the mark can be read in the dark
			var near := clampf(1.0 - s.guide / 0.8, 0.0, 1.0)
			_light.draw_line(top, s.at, Color(GLOW, 0.1 + 0.25 * near), 1.0 + 3.0 * near)
			_light.draw_arc(s.at, s.r, 0.0, TAU, 28, Color(GLOW, 0.35 + 0.4 * near), 1.0)
			continue
		var k := s.glare / 0.34
		for w: Array in [[2.0, 0.3], [1.3, 0.45], [0.55, 0.9]]:
			var half: float = s.r * w[0] * 0.5 * (0.35 + 0.65 * k)
			var c := Color.WHITE if w[0] < 1.0 else GLOW
			_light.draw_polygon(PackedVector2Array([top + Vector2(-half, 0), top + Vector2(half, 0), s.at + Vector2(half, 0), s.at + Vector2(-half, 0)]),
				PackedColorArray([Color(c, 0.0), Color(c, 0.0), Color(c, w[1] * k), Color(c, w[1] * k)]))
		_light.draw_set_transform(s.at, 0.0, Vector2(1.0, 0.45))
		_light.draw_circle(Vector2.ZERO, s.r * (0.5 + 0.5 * k), Color(GLOW, 0.6 * k))
		_light.draw_set_transform(Vector2.ZERO)
