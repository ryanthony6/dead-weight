class_name UiNotices
extends Control
## Room banners, short toasts and the tutorial tip line.
##
## Tips can name buttons with {move}, {aim}, {attack}, {dodge}, {special}, {interact}
## and {pause}.
## They turn into the right key for whatever the player last touched.

const KEYS := {
	&"mouse": {move = "WASD", aim = "Mouse", attack = "Left click", dodge = "Right click", interact = "E", pause = "Esc", special = "Q"},
	&"keys": {move = "WASD", aim = "WASD", attack = "J", dodge = "K", interact = "E", pause = "Esc", special = "Q"},
	&"pad": {move = "Left stick", aim = "Right stick", attack = "RT", dodge = "LT", interact = "A", pause = "Start", special = "LB"},
}
const BANNER_TIME := 2.4
const TOAST_TIME := 2.2

var ui: UI
var _title := ""
var _sub := ""
var _banner_t := 99.0
var _toasts: Array[String] = []
var _toast_t := 0.0
var _tip := ""
var _tip_in := 0.0
var _top := false  ## tips and toasts sit at the top, because the player is at the bottom
var _area := Rect2()  ## what the last frame's plates covered


func _ready() -> void:
	UiKit.full_rect(self)
	mouse_filter = MOUSE_FILTER_IGNORE


func banner(title: String, subtitle: String) -> void:
	_title = title
	_sub = subtitle
	_banner_t = 0.0


func toast(s: String) -> void:
	if _toasts.is_empty():
		_toast_t = 0.0
	if s not in _toasts:
		_toasts.append(s)


func tip(s: String) -> void:
	if s != _tip:
		_tip_in = 0.0
		if _tip.is_empty():
			_top = ui.player_on_screen().y > size.y * 0.5
			_area = Rect2()
	_tip = s


func clear() -> void:
	_banner_t = 99.0
	_toasts.clear()
	_tip = ""


func _process(dt: float) -> void:
	if get_tree().paused:
		return
	_banner_t += dt
	_tip_in = minf(_tip_in + dt * 5.0, 1.0)
	if _area.has_area() and _area.grow(12.0).has_point(ui.player_on_screen()):
		_top = not _top  # never cover the player
		_tip_in = 0.0
		_area = Rect2()
	if not _toasts.is_empty():
		_toast_t += dt
		if _toast_t > TOAST_TIME:
			_toast_t = 0.0
			_toasts.pop_front()
	queue_redraw()


func _draw() -> void:
	if _banner_t < BANNER_TIME:
		_draw_banner()
	_area = Rect2()
	var y := ui.hud_bottom() if _top else ui.hud_floor()
	var away := 1.0 if _top else -1.0
	if not _tip.is_empty():
		y += (_plate(_tip, y - (1.0 - _tip_in) * 5.0 * away, _tip_in) + 5.0) * away
	if not _toasts.is_empty():
		var a := clampf(minf(_toast_t / 0.12, (TOAST_TIME - _toast_t) / 0.3), 0.0, 1.0)
		_plate(_toasts[0], y - (1.0 - a) * 5.0 * away, a)


func _draw_banner() -> void:
	var a := clampf(minf(_banner_t / 0.25, (BANNER_TIME - _banner_t) / 0.45), 0.0, 1.0)
	var open := ease(clampf(_banner_t / 0.45, 0.0, 1.0), 0.3)
	var mid := Vector2(size.x / 2.0, roundf(size.y * 0.31))
	var tall := 40.0 if _sub else 28.0
	var w := size.x * open
	draw_rect(Rect2(mid.x - w / 2.0, mid.y - 6, w, tall), Color(UiKit.INK, 0.62 * a))
	for y in [mid.y - 6, mid.y - 7 + tall]:
		draw_rect(Rect2(mid.x - w / 2.0, y, w, 1), Color(UiKit.GOLD, a))
	UiKit.text(self, mid, _title, Color(UiKit.CREAM, a), 20, UiKit.CENTER)
	if _sub:
		UiKit.text(self, mid + Vector2(0, 21), _sub, Color(UiKit.GOLD, a), 10, UiKit.CENTER)


## Centred lines on a dark plate, with key names picked out. `y` is its near edge: the top when tips
## are at the top of the screen, else the bottom. Returns its height.
func _plate(s: String, y: float, a: float) -> float:
	var words := _words(s)
	var lines: Array[Array] = [[]]
	var widths: Array[float] = [0.0]
	var limit := minf(size.x - 60.0, 340.0)
	var gap := UiKit.text_width(" ")
	var total: float = words.reduce(func(sum: float, w: Dictionary) -> float: return sum + w.width + gap, 0.0)
	if total > limit:  # even lines, so no word is left alone on the last one
		limit = minf(total / ceilf(total / limit) + 24.0, limit)
	for word in words:
		var w: float = word.width + gap
		if widths[-1] + w > limit and widths[-1] > 0.0:
			lines.append([])
			widths.append(0.0)
		lines[-1].append(word)
		widths[-1] += w
	var wide: float = widths.max()
	var tall := lines.size() * 13 + 7
	var box := Rect2(roundf((size.x - wide) / 2.0) - 8, roundf(y) - (0 if _top else tall), wide + 14, tall)
	_area = _area.merge(box) if _area.has_area() else box
	draw_rect(box, Color(UiKit.INK, 0.78 * a))
	for i in lines.size():
		var x := roundf((size.x - widths[i]) / 2.0)
		for word: Dictionary in lines[i]:
			var p := Vector2(x, box.position.y + 5 + i * 13)
			if word.key:
				draw_rect(Rect2(p + Vector2(-1, -1), Vector2(word.key_width, 12)), Color(UiKit.NAVY, a))
				draw_rect(Rect2(p + Vector2(-1, 11), Vector2(word.key_width, 1)), Color(UiKit.GOLD, a))
			UiKit.text(self, p + Vector2(2 if word.key else 0, 0), word.text, Color(UiKit.GOLD if word.key else UiKit.CREAM, a), 10, UiKit.LEFT, false)
			x += word.width + gap
	return box.size.y


func _words(s: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var names: Dictionary = KEYS[ui.device]
	for raw in s.split(" ", false):
		var close := raw.find("}")
		if raw.begins_with("{") and close > 0 and names.has(StringName(raw.substr(1, close - 1))):
			var key: String = names[StringName(raw.substr(1, close - 1))]
			var tail := raw.substr(close + 1)
			var w := UiKit.text_width(key) + 5
			out.append({text = key, key = true, key_width = w, width = w - (UiKit.text_width(" ") if tail else 0.0)})
			if tail:
				out.append({text = tail, key = false, width = UiKit.text_width(tail)})
		else:
			out.append({text = raw, key = false, width = UiKit.text_width(raw)})
	return out
