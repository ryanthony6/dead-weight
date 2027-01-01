class_name UiBossCard
extends UiShow
## A boss walks in: bars slam shut, the portrait cuts across the screen, the name lands.

const CELL := Vector2(112, 96)
## Per boss: band, streaks, edge line.
const LOOKS := [
	[Color("22365c"), Color("ea7f38"), Color("f8c450")],
	[Color("7d1d3a"), Color("f2686b"), Color("f9aaa2")],
	[Color("492650"), Color("bd86d6"), Color("f8c450")],
	[Color("1d5563"), Color("5c9440"), Color("acd152")],
	[Color("4e0f2a"), Color("5b93c4"), Color("c92f45")],
	[Color("161d36"), Color("33598a"), Color("f8c450")],
	[Color("6b2a1e"), Color("ea7f38"), Color("fdeea0")],
	[Color("0d2b2e"), Color("3e8f6c"), Color("a6f0b4")],
	[Color("38332f"), Color("a8432e"), Color("e6dcc4")],
	[Color("3a2528"), Color("bb8443"), Color("fbe7ac")],
	[Color("1b8285"), Color("f6edd2"), Color("f8c450")],
	[Color("0f5264"), Color("82e8d4"), Color("f0b43c")],
	[Color("17707e"), Color("d29a3a"), Color("fdeabd")],
]

var _index := 0
var _lead := ""  # "The", "Mother-of-" or nothing
var _tail := ""
var _line := ""
var _weak := {}
var line_at := 0.5  ## when the words come up
var weak_at := 0.8


func setup(index: int, boss_name: String, line: String) -> void:
	can_skip = false
	_index = clampi(index, 0, LOOKS.size() - 1)
	var cut := maxi(boss_name.rfind(" "), boss_name.rfind("-")) + 1
	_lead = boss_name.left(cut).strip_edges()
	_tail = boss_name.substr(cut)
	_line = line
	_weak = UiKit.boss_weakness(index)
	length = weak_at + 2.4 if _weak else 1.8  # time to read it


func _draw() -> void:
	var look: Array = LOOKS[_index]
	var bye := _leaving()
	var tall := size.y
	var zoom := maxf(floorf(tall * 0.82 / CELL.y), 1.0)
	var art := CELL * zoom
	var top := roundf((tall - art.y) / 2.0)
	var open := ease(_part(0.0, 0.16), 0.4) * (1.0 - bye)

	draw_rect(Rect2(Vector2.ZERO, size), Color(UiKit.INK, 0.75 * open))
	# the band opens from its middle line, with streaks racing through it
	var half := art.y / 2.0 * open
	var band := Rect2(0, roundf(tall / 2.0 - half), size.x, roundf(half * 2.0))
	draw_rect(band, look[0])
	for i in 26:
		var wide := 40.0 + _dice(i) * 130.0
		var y := top + _dice(i, 1) * (art.y - 3.0)
		if absf(y - tall / 2.0) > half - 3.0:
			continue
		var x := size.x - fposmod(_dice(i, 2) * 900.0 + _t * (500.0 + _dice(i, 3) * 700.0), size.x + wide)
		draw_rect(Rect2(roundf(x), roundf(y), wide, 1.0 + roundf(_dice(i, 4) * 2.0)), Color(look[1], 0.18 + 0.3 * _dice(i, 5)))
	for y in [band.position.y - 2.0, band.end.y]:
		draw_rect(Rect2(0, y, size.x, 2), Color(look[2], open))

	if UiKit.has_frame("portraits", _index, CELL):
		_draw_portrait(look, zoom, art, top + roundf(_dip()), bye)
	_draw_bars(top, bye)
	_draw_name(look, art, bye)
	if _t < 0.42:
		draw_rect(Rect2(Vector2.ZERO, size), Color(UiKit.CREAM, 0.85 * (1.0 - _part(0.26, 0.16)) * float(_t > 0.26)))


## How far the portrait bows, in pixels.
func _dip() -> float:
	return 0.0


## A slanted cut of the portrait, sliding in from the right and never quite stopping.
func _draw_portrait(look: Array, zoom: float, art: Vector2, top: float, bye: float) -> void:
	var slant := 26.0 * zoom / 2.0
	var x := size.x - art.x - 6.0 + slant * 0.5
	x += (1.0 - _snap(0.06, 0.26)) * (art.x + 60.0) - _t * 5.0 + bye * (art.x + 80.0)
	x = roundf(x)
	var at := Vector2(x, top)
	var pts := PackedVector2Array([at + Vector2(slant, 0), at + Vector2(art.x, 0),
		at + Vector2(art.x - slant, art.y), at + Vector2(0, art.y)])
	for side: float in [-1.0, 1.0]:  # coloured slivers trailing the cut
		var from := pts[0] if side < 0.0 else pts[1]
		var to := pts[3] if side < 0.0 else pts[2]
		var w := Vector2(4.0 * side, 0)
		draw_colored_polygon(PackedVector2Array([from, from + w, to + w, to]), look[2])
		draw_colored_polygon(PackedVector2Array([from + w * 2.5, from + w * 3.5, to + w * 3.5, to + w * 2.5]), look[1])
	var uv := PackedVector2Array()
	for p in pts:
		uv.append(Vector2(((p.x - x) / zoom + _index * CELL.x) / UiKit.tex("portraits").get_width(), (p.y - top) / art.y))
	draw_polygon(pts, PackedColorArray([Color.WHITE]), uv, UiKit.tex("portraits"))


func _draw_bars(top: float, bye: float) -> void:
	var h := roundf((top - 2.0) * _snap(0.0, 0.18) * (1.0 - bye))
	draw_rect(Rect2(0, 0, size.x, h), UiKit.INK)
	draw_rect(Rect2(0, size.y - h, size.x, h), UiKit.INK)


## The name in the biggest type that fits beside the portrait, broken over two lines if it has more than one word.
func _draw_name(look: Array, art: Vector2, bye: float) -> void:
	if _t < 0.2:
		return
	var room := size.x - art.x - 34.0
	var big := 30
	while big < 80 and UiKit.text_width(_tail, big + 10) <= room and (_lead == "The" or UiKit.text_width(_lead, big + 10) <= room):
		big += 10
	var small := 20 if _lead == "The" else big
	var gap := 0.0 if _lead == "" else small + (2.0 if small == big else 0.0)  # a name of one word has no line above it
	var words := UiKit.wrap(_weak.text, room) if _weak else PackedStringArray()
	var tall := gap + big + 26.0 + (20.0 + words.size() * 11.0 if _weak else 0.0)
	var at := Vector2(18.0 - (1.0 - _snap(0.2, 0.2)) * 340.0 - bye * 440.0 + _t * 4.0, (size.y - tall) / 2.0)
	var rattle := 1.0 - _part(0.4, 0.25)
	if _t > 0.4 and rattle > 0.0:
		at += Vector2(sin(_t * 95.0), cos(_t * 80.0)) * 4.0 * rattle
	at = at.round()
	var low := at + Vector2(0, gap)
	UiKit.stamp(self, at, _lead, look[1], small)
	UiKit.stamp(self, low, _tail, look[1], big)
	var under := low + Vector2(0, big + 5.0)
	draw_rect(Rect2(under, Vector2(room * _part(0.38, 0.22), 3)), look[2])
	var typed := _line.left(int(maxf(_t - line_at, 0.0) * 90.0))
	if typed:
		var p := under + Vector2(0, 9)
		draw_rect(Rect2(p - Vector2(3, 2), Vector2(UiKit.text_width(typed) + 6, 13)), Color(UiKit.INK, 0.8))
		UiKit.text(self, p, typed, UiKit.CREAM, 10, UiKit.LEFT, false)
	if _weak and _t > weak_at:
		_draw_weakness(under + Vector2(0, 27), words, room)


func _draw_weakness(at: Vector2, words: PackedStringArray, room: float) -> void:
	at.x -= roundf((1.0 - _snap(weak_at, 0.2)) * 60.0)
	draw_rect(Rect2(at - Vector2(3, 2), Vector2(room + 4, 17 + words.size() * 11)), Color(UiKit.INK, 0.85))
	draw_rect(Rect2(at - Vector2(3, 2), Vector2(2, 17 + words.size() * 11)), UiKit.CORAL)
	UiKit.draw_icon(self, "weaknesses", _weak.frame, Vector2(12, 12), at + Vector2(2, -1))
	UiKit.text(self, at + Vector2(17, 1), "Weakness: %s." % _weak.name, UiKit.CORAL)
	for i in words.size():
		UiKit.text(self, at + Vector2(3, 14 + i * 11), words[i], UiKit.CREAM, 10, UiKit.LEFT, false)
