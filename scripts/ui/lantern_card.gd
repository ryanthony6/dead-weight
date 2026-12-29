class_name UiLanternCard
extends UiBossCard
## Nothing to see at first. A light swings across the dark, finds the teeth behind it, and stays.

const SWING_AT := 0.15
const SWING := 0.95
const REVEAL_AT := 1.15
const LURE := Vector2(20, 20)

var _dark := ColorRect.new()
var _lure := Control.new()


func _ready() -> void:
	weak_at = 1.5
	line_at = 1.2
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/ui/dark.gdshader")
	_dark.material = m
	for c: Control in [_dark, _lure]:
		c.mouse_filter = MOUSE_FILTER_IGNORE
		UiKit.full_rect(c)
		add_child(c)
	_lure.draw.connect(_draw_lure)


func _light() -> Vector2:
	var swing := ease(_part(SWING_AT, SWING), -1.7)
	var from := Vector2(-50.0, size.y * 0.3)
	var to := Vector2(size.x * 0.76, size.y * 0.42)
	return (from.lerp(to, swing) + Vector2(sin(_t * 2.0) * 3.0, sin(swing * PI) * size.y * 0.24)).round()


func _process(dt: float) -> void:
	super(dt)
	var shown := _part(REVEAL_AT, 0.35)
	_dark.visible = shown < 1.0
	_dark.material.set_shader_parameter("size", size)
	_dark.material.set_shader_parameter("center", _light())
	_dark.material.set_shader_parameter("radius", 54.0 + shown * shown * size.length())
	_lure.modulate.a = 1.0 - _part(REVEAL_AT + 0.15, 0.3)
	_lure.queue_redraw()


func _draw_lure() -> void:
	var at := _light()
	for r: float in [26.0, 18.0]:
		_lure.draw_circle(at, r, Color(UiKit.GOLD, 0.14))
	if UiKit.has_frame("lantern_lure", 0, LURE):
		UiKit.draw_icon(_lure, "lantern_lure", 0, LURE, at - LURE, 2.0)
	else:
		_lure.draw_circle(at, 7.0, UiKit.GOLD)
