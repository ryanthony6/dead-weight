class_name UiScreen
extends Control
## Base for every full-screen menu. UI keeps the open ones in a stack; only the top one takes input.

signal back_pressed

var ui: UI
var pauses := false  ## freeze the game while this is open
var muffles := true  ## a pause also dulls the music
var hides_hud := false
var first: Control  ## gets focus when the screen opens
var _last_focus: Control


func _init() -> void:
	theme = UiKit.theme()
	visible = false
	UiKit.full_rect(self)


## Called every time the screen comes up.
func opened() -> void:
	pass


## Pause, Escape or B while this screen is on top.
func back() -> void:
	Sfx.play(&"ui_back")
	back_pressed.emit()


## Another screen went over this one, or came off it again.
func covered(on: bool) -> void:
	if on:
		_last_focus = get_viewport().gui_get_focus_owner()
	_hide_content(on)
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if on else Control.FOCUS_BEHAVIOR_INHERITED
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED if on else Control.MOUSE_BEHAVIOR_INHERITED
	if not on:
		UiKit.focus(_last_focus if is_instance_valid(_last_focus) else first)


## Leaves only the backdrop, so two screens never print over each other.
func _hide_content(on: bool) -> void:
	for c in get_children():
		if not c is ColorRect:
			c.visible = not on


func closed() -> void:
	visible = false
	_hide_content(false)
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED


func dim(alpha := 0.72) -> ColorRect:
	var c := ColorRect.new()
	c.color = Color(UiKit.INK, alpha)
	UiKit.full_rect(c)
	add_child(c)
	return c


## A centred column to put content in.
func center_box(gap := 6) -> VBoxContainer:
	var cc := CenterContainer.new()
	UiKit.full_rect(cc)
	add_child(cc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	cc.add_child(v)
	return v


func row(gap := 6) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	return h
