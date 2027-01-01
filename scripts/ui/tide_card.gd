class_name UiTideCard
extends UiShow
## Poseidon's entrance. The screen is a wall of falling water until his trident comes down in the middle of it. Then it parts.

const CELL := Vector2(112, 96)
const FRAME := 13
const EYES := 47.0  ## how far down the portrait they are
const STRIKE := 1.0  ## when the trident hits
const PART := Vector2(1.35, 0.75)  ## when the water opens, and how long it takes
const WATER := [Color("061029"), Color("0a2150"), Color("0f3a72"), Color("175c92"), Color("1f86a8")]

var _name := ""
var _line := ""
var _weak := {}
var _heard := 0


func _ready() -> void:
	leave = 0.3
	length = 5.2
	can_skip = false


func setup(boss_name: String, line: String) -> void:
	_name = boss_name
	_line = line
	_weak = UiKit.boss_weakness(FRAME)


func opened() -> void:
	super()
	_heard = 0


func _process(dt: float) -> void:
	super(dt)
	for cue: Array in [[0.05, &"wave_rise"], [STRIKE, &"trident_stick"], [PART.x, &"wave_crash"], [PART.x + 0.45, &"poseidon_roar"]].slice(_heard):
		if _t >= cue[0]:
			_heard += 1
			Sfx.play(cue[1], 0.0)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiKit.BLACK)
	var open := ease(_part(PART.x, PART.y), 0.35) * (1.0 - smoothstep(length - leave, length - 0.05, _t))
	if open > 0.0:
		_draw_face()
	_draw_water(open)
	if open < 1.0 and _t < PART.x + PART.y:
		_draw_trident(1.0 - _part(PART.x + 0.1, 0.3))
	_draw_words()


func _draw_face() -> void:
	if not UiKit.has_frame("portraits", FRAME, CELL):
		return
	var zoom := ceilf(maxf(size.x / CELL.x, size.y / CELL.y))
	var art := CELL * zoom
	var jolt := Vector2(sin(_t * 62.0), cos(_t * 49.0)) * 3.0 * maxf(1.0 - (_t - PART.x - 0.45) * 1.6, 0.0) * float(_t > PART.x + 0.45)
	var at := Vector2((size.x - art.x) / 2.0, size.y * 0.35 - EYES * zoom - _t * 3.0) + jolt  # so the name never covers his eyes
	UiKit.draw_icon(self, "portraits", FRAME, CELL, at, zoom)


## Two curtains. Their edges are foam, and never straight.
func _draw_water(open: float) -> void:
	var mid := size.x / 2.0
	var wide := 6.0
	var columns := int(ceilf(size.x / wide)) + 1
	var gap := open * (mid + 50.0)
	for i in columns:
		var x := i * wide
		var side := -1.0 if x + wide / 2.0 < mid else 1.0
		var shift := side * gap
		var pace := 260.0 + _dice(i) * 300.0
		draw_rect(Rect2(x + shift, 0, wide, size.y), WATER[int(_dice(i, 1) * 3.0)])
		for j in 4:
			var long := 30.0 + _dice(i, 2 + j) * 90.0
			var y := fposmod(_dice(i, 7 + j) * 600.0 + _t * pace, size.y + long) - long
			draw_rect(Rect2(x + shift + (j % 3) * 2.0, roundf(y), 2, long), WATER[2 + j % 3])
	if open <= 0.0:
		return
	for k in int(size.y / 4.0) + 1:
		for side: float in [-1.0, 1.0]:
			var x := mid + side * (gap + sin(k * 0.5 + _t * 9.0) * 5.0 + sin(k * 0.17 - _t * 6.0) * 7.0)
			draw_rect(Rect2(roundf(x) - 5.0, k * 4, 10, 4), UiKit.CREAM)
			draw_rect(Rect2(roundf(x) - 5.0 + side * 9.0, k * 4, 8, 4), UiKit.FOAM)


func _draw_trident(a: float) -> void:
	var fall := _part(STRIKE - 0.22, 0.22)
	if fall <= 0.0 or a <= 0.0:
		return
	var foot := lerpf(-40.0, size.y * 0.72, fall * fall)
	var hit := _t - STRIKE
	var hum := sin(_t * 90.0) * 2.0 * maxf(1.0 - hit * 3.0, 0.0) if hit > 0.0 else 0.0
	draw_set_transform(Vector2(size.x / 2.0 + hum, foot), PI / 2.0, Vector2(2, 2))
	draw_texture(UiKit.tex("poseidon_trident"), Vector2(-112, -13), Color(1, 1, 1, a))
	draw_set_transform(Vector2.ZERO)
	if hit > 0.0 and hit < 0.4:
		for r: float in [20.0, 60.0]:
			draw_arc(Vector2(size.x / 2.0, foot), r + hit * 500.0, 0.0, TAU, 48, Color(UiKit.CREAM, 1.0 - hit * 2.5), 3.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color(UiKit.CREAM, 0.6 * maxf(0.0, 1.0 - hit * 6.0)))


func _draw_words() -> void:
	var from := PART.x + 0.45
	var into := _part(from, 0.3)
	if into <= 0.0 or _t > length - leave + 0.05:
		return
	var mid := roundf(size.x / 2.0)
	var big := 60 if UiKit.text_width(_name, 60) < size.x - 40.0 else 40
	var y := size.y - big - (56.0 if _weak else 40.0)
	for i in 6:  # the dark under the words comes in by steps
		draw_rect(Rect2(0, y - 24 + i * 7, size.x, size.y), Color(UiKit.BLACK, 0.18 * into))
	var rattle := maxf(1.0 - (_t - from) * 3.0, 0.0)
	var at := Vector2(mid, y - (1.0 - into) * 50.0) + Vector2(sin(_t * 95.0), cos(_t * 80.0)) * 4.0 * rattle
	UiKit.stamp(self, at.round(), _name, Color("8a521f"), big, UiKit.CENTER)
	UiKit.text(self, Vector2(mid, y + big + 10.0), _line, Color(UiKit.GOLD, _part(from + 0.5, 0.35)), 10, UiKit.CENTER)
	if _weak:
		var words := "Weakness: %s. %s" % [_weak.name, _weak.text]
		var left := mid - roundf(UiKit.text_width(words) / 2.0)
		var a := _part(from + 0.8, 0.3)
		draw_rect(Rect2(left - 20, y + big + 23, UiKit.text_width(words) + 26, 16), Color(UiKit.BLACK, 0.8 * a))
		UiKit.draw_icon(self, "weaknesses", _weak.frame, Vector2(12, 12), Vector2(left - 16, y + big + 25), 1.0, Color(1, 1, 1, a))
		UiKit.text(self, Vector2(mid, y + big + 27), words, Color(UiKit.CORAL, a), 10, UiKit.CENTER)
