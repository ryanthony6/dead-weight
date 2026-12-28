class_name UiSlider
extends Control
## A labelled 0..100% bar in ten steps. Left and right change it, or click and drag.

signal changed(value: float)

const BAR_X := 104.0
const STEP := 9.0

var text := ""
var value := 0.0


func _init(label_text: String, start: float) -> void:
	text = label_text
	value = start
	custom_minimum_size = Vector2(236, 18)
	UiKit.hover_focus(self)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_left", true):
		_set_to(value - 0.1)
		accept_event()
	elif event.is_action_pressed(&"ui_right", true):
		_set_to(value + 0.1)
		accept_event()
	elif event is InputEventMouse and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_set_to(ceilf((event.position.x - BAR_X) / STEP) / 10.0)
		accept_event()


func _set_to(v: float) -> void:
	v = clampf(snappedf(v, 0.1), 0.0, 1.0)
	if is_equal_approx(v, value):
		return
	value = v
	changed.emit(value)
	Sfx.play(&"ui_move")
	queue_redraw()


func _draw() -> void:
	var hot := has_focus()
	UiKit.text(self, Vector2(8, 4), text, UiKit.GOLD if hot else UiKit.BONE)
	for i in 10:
		var r := Rect2(BAR_X + i * STEP, 5, STEP - 2, 8)
		draw_rect(r.grow(1), UiKit.INK)
		var on := i < roundi(value * 10)
		draw_rect(r, (UiKit.GOLD if hot else UiKit.SAND) if on else UiKit.NAVY)
	UiKit.text(self, Vector2(size.x - 6, 4), "%d%%" % roundi(value * 100), UiKit.GOLD if hot else UiKit.BONE, 10, UiKit.RIGHT)
	if hot:
		draw_rect(Rect2(0, 5, 2, 8), UiKit.GOLD)
