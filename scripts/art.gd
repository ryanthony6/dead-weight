class_name Art
## Loads sprite sheets and hands out sprites with the shared hit-flash shader.

const DIR := "res://assets/sprites/"

const INK := Color("0d0f1c")
const CREAM := Color("f6edd2")
const FOAM := Color("79d3b2")
const MINT := Color("c8f2d4")
const SKY := Color("5b93c4")
const GOLD := Color("f8c450")
const ORANGE := Color("ea7f38")
const RED := Color("c92f45")
const CORAL := Color("f2686b")
const LILAC := Color("bd86d6")
const SILVER := Color("9db0c4")
const WOOD := Color("7b4d3a")

static var _cache := {}
static var _shader: Shader


static func tex(name: String) -> Texture2D:
	if not _cache.has(name):
		_cache[name] = load(DIR + name + ".png")
	return _cache[name]


## A sprite cut into `frames` columns. `lit` false keeps it bright in dark rooms.
static func sprite(name: String, frames := 1, flash := false, lit := true) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex(name)
	s.hframes = frames
	if flash:
		if _shader == null:
			_shader = load("res://scripts/actor.gdshader")
		var m := ShaderMaterial.new()
		m.shader = _shader
		s.material = m
	elif not lit:
		s.material = unlit()
	return s


static func unlit(add := false) -> CanvasItemMaterial:
	var key := "_add" if add else "_unlit"
	if not _cache.has(key):
		var m := CanvasItemMaterial.new()
		m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		if add:
			m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_cache[key] = m
	return _cache[key]


## Source rectangle of a frame in a one-row strip.
static func cell(t: Texture2D, frame: int, frames: int) -> Rect2:
	var w := t.get_width() / float(frames)
	return Rect2(w * frame, 0, w, t.get_height())
