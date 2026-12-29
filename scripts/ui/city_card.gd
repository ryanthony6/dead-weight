class_name UiCityCard
extends UiDepthCard
## The way down to the Sunless Throne. Slow, dark and quiet, until something looks back.

const LINE := "Nobody built this for people."
const EYE := Vector2(560, 220)
## When the eye does what: [seconds, frame of title_eye]. -1 is nothing there yet.
const LOOK_BACK := [[0.0, -1], [2.3, 0], [2.75, 1], [2.9, 2], [3.95, 1], [4.02, 2]]

var _heard := 0
var _eye := Rect2()  # where the open eye is on its sheet


func _ready() -> void:
	super()
	length = 4.9
	leave = 0.4


func opened() -> void:
	super()
	_heard = 0
	_landed = true  # nothing lands here
	if _eye.size == Vector2.ZERO and UiKit.has_frame("city_eye", 2, EYE):
		_eye = UiKit.tex("city_eye").get_image().get_region(Rect2i(Vector2i(int(EYE.x) * 2, 0), EYE)).get_used_rect()


func _process(dt: float) -> void:
	super(dt)
	modulate.a = 1.0
	for cue: Array in [[0.1, &"whisper"], [2.8, &"sleeper_breath"]].slice(_heard):
		if _t >= cue[0]:
			_heard += 1
			Sfx.play(cue[1], 0.0)


func _draw() -> void:
	if _t > length - leave:  # not a fade: the light just goes
		draw_rect(Rect2(Vector2.ZERO, size), UiKit.BLACK)
		return
	_draw_shaft(_t * 46.0, UiKit.MOSS, 0.4)
	draw_rect(Rect2(Vector2.ZERO, size), Color(UiKit.BLACK, 0.35 + 0.45 * _part(0.0, 2.4)))
	_draw_eye()
	var mid := roundf(size.x / 2.0)
	var y := roundf(lerpf(-20.0, size.y * 0.3, ease(_part(0.0, 2.6), 0.4)) + sin(_t * 1.4) * 2.0)
	_draw_chain(mid, y)
	_draw_city_name(mid, roundf(size.y * 0.3) + 12.0)


## It lies below, bigger than the screen has room for, and we are sinking toward it.
func _draw_eye() -> void:
	var frame := -1
	for step: Array in LOOK_BACK:
		if _t >= step[0]:
			frame = step[1]
	if frame < 0 or _eye.size == Vector2.ZERO:
		return
	var zoom := maxf(1.0, ceilf(size.x / EYE.x - 0.2))
	var at := Vector2((size.x - _eye.size.x * zoom) / 2.0, size.y * 0.60 - _part(2.3, 2.2) * 8.0)
	at.y -= ease(_part(3.1, 0.5), -2.0) * 6.0  # once open it finds you: a small, slow turn upward
	if _t > 2.9:
		at.x += roundf(sin(_t * 70.0)) * (1.0 - _part(2.9, 0.5))
	var from := Rect2(_eye.position + Vector2(EYE.x * frame, 0), _eye.size)
	draw_texture_rect_region(UiKit.tex("city_eye"), Rect2(at.round(), _eye.size * zoom), from, Color(1, 1, 1, 0.35 + 0.65 * _part(2.3, 0.6)))


## The letters come up one at a time and never quite line up.
func _draw_city_name(mid: float, y: float) -> void:
	var title := UiKit.depth_name(_depth)
	var big := 30
	var x := mid - roundf(UiKit.text_width(title, big) / 2.0)
	for i in title.length():
		var a := _part(1.1 + i * 0.06, 0.5)
		if a <= 0.0:
			break
		var p := Vector2(x + UiKit.text_width(title.left(i), big), y + roundf(sin(_t * 0.9 + i * 2.3) * 3.0))
		UiKit.text(self, p + Vector2(5, 5), title[i], Color(UiKit.MOSS, a), big, UiKit.LEFT, false)
		UiKit.text(self, p, title[i], Color(UiKit.MINT, a), big)
	UiKit.text(self, Vector2(mid, y + 46.0), LINE, Color(UiKit.BONE, _part(2.2, 0.5)), 10, UiKit.CENTER)
