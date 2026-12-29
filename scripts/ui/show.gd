class_name UiShow
extends UiScreen
## A short full-screen moment that plays by itself. Attack, accept or pause skips to the end of it, unless it is a boss walking in.

signal over

var length := 1.8
var can_skip := true
var leave := 0.22  ## how much of the length is the way out
var _t := 0.0


func _init() -> void:
	super()
	pauses = true
	muffles = false
	hides_hud = true
	set_process(false)


func opened() -> void:
	_t = 0.0
	set_process(true)


func back() -> void:
	if can_skip and _t > 0.15:
		_t = maxf(_t, length - leave)


func _process(dt: float) -> void:
	_t += dt
	queue_redraw()
	if _t >= length:
		set_process(false)
		over.emit()


func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed(&"attack") or event.is_action_pressed(&"ui_accept")):
		get_viewport().set_input_as_handled()
		back()


## 0..1 over `time` seconds starting at `from`.
func _part(from: float, time: float) -> float:
	return clampf((_t - from) / time, 0.0, 1.0)


## Same, but shoots a little past 1 and settles.
func _snap(from: float, time: float) -> float:
	var x := _part(from, time) - 1.0
	return 1.0 + 2.7 * x * x * x + 1.7 * x * x


## 0 until the way out starts, then 0..1, speeding up.
func _leaving() -> float:
	var x := _part(length - leave, leave)
	return x * x


## The same number every frame for the same `i`, 0..1.
func _dice(i: int, salt := 0) -> float:
	return fposmod(sin(i * 127.1 + salt * 311.7) * 43758.5453, 1.0)
