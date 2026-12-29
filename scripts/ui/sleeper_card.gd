class_name UiSleeperCard
extends UiShow
## The last boss gets no fanfare. The screen itself is an eyelid, and it opens.

const CELL := Vector2(112, 96)
const FRAME := 3
## How far the lids are apart over time: [seconds, 0..1]. One slow blink before it wakes up properly.
const LIDS := [[0.0, 0.0], [0.55, 0.0], [1.0, 0.3], [1.25, 0.26], [1.45, 0.0], [1.6, 0.0], [1.95, 1.0]]

var _name := ""
var _line := ""
var _weak := {}
var _woke := false


func _ready() -> void:
	leave = 0.32
	can_skip = false


func setup(boss_name: String, line: String) -> void:
	_name = boss_name
	_line = line
	_weak = UiKit.boss_weakness(FRAME)
	length = 5.2 if _weak else 3.65


func opened() -> void:
	super()
	_woke = false


func _process(dt: float) -> void:
	super(dt)
	if _t > 1.65 and not _woke:
		_woke = true
		Sfx.play(&"sleeper_wake", 0.0)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiKit.BLACK)
	var open := _lids()
	var awake := _part(1.6, 0.35)
	if open > 0.0:
		_draw_face(awake)
		_draw_lids(open)
	_draw_words(awake)


func _lids() -> float:
	for i in range(1, LIDS.size()):
		if _t < LIDS[i][0]:
			var from: Array = LIDS[i - 1]
			return lerpf(from[1], LIDS[i][1], smoothstep(from[0], LIDS[i][0], _t))
	return 1.0 - smoothstep(length - 0.3, length - 0.15, _t)


## Close enough that it doesn't fit on the screen, drifting nearer the whole time.
func _draw_face(awake: float) -> void:
	if not UiKit.has_frame("portraits", FRAME, CELL):
		return
	var zoom := ceilf(maxf(size.x / CELL.x, size.y / CELL.y))
	var art := CELL * zoom
	var shake := Vector2(sin(_t * 60.0), cos(_t * 47.0)) * 2.0 * maxf(1.0 - (_t - 1.95) * 2.0, 0.0) * awake
	var at := (size - art) / 2.0 + Vector2(0, _t * 5.0 - 10.0) + shake
	var light := lerpf(0.4, 1.0, awake)
	UiKit.draw_icon(self, "portraits", FRAME, CELL, at, zoom, Color(light, light, light))


## Two curved edges, so what is left between them is the shape of an eye.
func _draw_lids(open: float) -> void:
	var half := size.y * 0.5
	var steps := int(size.x / 4.0) + 1
	for i in steps:
		var x := i * 4.0
		var u := (x + 2.0) / size.x * 2.0 - 1.0
		# at full width the corners are off the screen
		var gap := roundf(half * open * maxf(1.0 + open * 1.2 - u * u * (1.3 - open * 0.3), 0.0))
		if gap >= half:
			continue
		draw_rect(Rect2(x, 0, 4, half - gap), UiKit.BLACK)
		draw_rect(Rect2(x, half + gap, 4, half - gap), UiKit.BLACK)
		if gap > 0.0:  # wet rim along both lids
			draw_rect(Rect2(x, half - gap - 2.0, 4, 2), UiKit.MOSS)
			draw_rect(Rect2(x, half + gap, 4, 2), UiKit.MOSS)


func _draw_words(awake: float) -> void:
	if awake <= 0.0 or _t > length - leave + 0.12:
		return
	var mid := roundf(size.x / 2.0)
	var big := 60 if UiKit.text_width(_name, 60) < size.x - 40.0 else (40 if UiKit.text_width(_name, 40) < size.x - 40.0 else 30)
	var y := size.y - big - (56.0 if _weak else 40.0)
	for i in 5:  # the dark under the words comes in by steps
		draw_rect(Rect2(0, y - 26 + i * 7, size.x, size.y), Color(UiKit.BLACK, 0.17 * awake))
	var x := mid - roundf(UiKit.text_width(_name, big) / 2.0)
	for i in _name.length():
		if _t < 1.95 + i * 0.035:
			break
		var p := Vector2(x + UiKit.text_width(_name.left(i), big), y)
		UiKit.stamp(self, p, _name[i], UiKit.LIME.darkened(0.45), big)
	UiKit.text(self, Vector2(mid, y + big + 10.0), _line, Color(UiKit.MINT, _part(2.5, 0.35)), 10, UiKit.CENTER)
	if _weak:
		var words := "Weakness: %s. %s" % [_weak.name, _weak.text]
		var left := mid - roundf(UiKit.text_width(words) / 2.0)
		var a := _part(2.8, 0.3)
		draw_rect(Rect2(left - 20, y + big + 23, UiKit.text_width(words) + 26, 16), Color(UiKit.BLACK, 0.8 * a))
		UiKit.draw_icon(self, "weaknesses", _weak.frame, Vector2(12, 12), Vector2(left - 16, y + big + 25), 1.0, Color(1, 1, 1, a))
		UiKit.text(self, Vector2(mid, y + big + 27), words, Color(UiKit.CORAL, a), 10, UiKit.CENTER)
