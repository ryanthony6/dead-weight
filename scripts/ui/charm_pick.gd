class_name UiCharmPick
extends UiScreen
## Three cards, take one. Opens with a short guard so a held attack button can't choose for you.

signal chosen(id: StringName)

const GUARD := 0.4

var _cards: Array[UiCard] = []
var _box: HBoxContainer
var _reroll: Button
var _luck := 0.0
var _guard := 0.0
var _done := false


func _ready() -> void:
	pauses = true
	dim()
	var v := center_box(8)
	v.add_child(UiKit.label("Take one", UiKit.GOLD, 20, HORIZONTAL_ALIGNMENT_CENTER))
	_box = row(10)
	_box.custom_minimum_size.y = UiCardFace.SIZE.y
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(_box)
	_reroll = UiKit.button("", _on_reroll, 130)
	_reroll.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(_reroll)


func deal(options: Array[StringName], luck: float) -> void:
	_luck = luck
	_done = false
	_guard = GUARD
	for c in _cards:
		_box.remove_child(c)
		c.queue_free()
	_cards.clear()
	for i in options.size():
		var c := UiCard.new(options[i], i)
		UiKit.wire(c, _choose.bind(c), &"")
		_box.add_child(c)
		_cards.append(c)
		c.deal(0.07 * i)
	first = _cards[0]
	var left: int = Game.run.rerolls if Game.run else 0
	_reroll.visible = left > 0
	_reroll.text = "Reroll (%d left)" % left


func _process(dt: float) -> void:
	if not visible or _guard <= 0.0:
		return
	# the guard only runs out once the attack button is up
	if not (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_action_pressed(&"ui_accept")):
		_guard -= dt
		if _guard <= 0.0:
			_guard = 0.0


func ready_to_pick() -> bool:
	return _guard <= 0.0 and not _done


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not (event is InputEventKey and event.pressed and not event.echo):
		return
	var n: int = event.physical_keycode - KEY_1
	if n < 0 or n > 8:
		n = event.physical_keycode - KEY_KP_1
	if n >= 0 and n < _cards.size():
		get_viewport().set_input_as_handled()
		_choose(_cards[n])
	elif event.physical_keycode == KEY_R and _reroll.visible:
		get_viewport().set_input_as_handled()
		_on_reroll()


func back() -> void:
	pass


func _choose(card: UiCard) -> void:
	if not ready_to_pick():
		return
	_done = true
	Sfx.play(&"ui_ok")
	for c in _cards:
		c.leave(c == card)
	await get_tree().create_timer(0.38, true, false, true).timeout
	chosen.emit(card.id)


func _on_reroll() -> void:
	if not ready_to_pick() or Game.run == null or Game.run.rerolls <= 0:
		return
	Game.run.rerolls -= 1
	Sfx.play(&"chest")
	deal(Charms.roll(Game.run.charms, _cards.size(), _luck), _luck)
	UiKit.focus(first)


class UiCard:
	extends Button

	var id: StringName
	var slot: int
	var _lift := 0.0
	var _slide := 40.0
	var _flash := 0.0

	func _init(charm: StringName, index: int) -> void:
		id = charm
		slot = index
		custom_minimum_size = UiCardFace.SIZE
		modulate.a = 0.0
		for s in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())

	func deal(delay: float) -> void:
		var t := create_tween().set_parallel()
		t.tween_property(self, "modulate:a", 1.0, 0.15).set_delay(delay)
		t.tween_property(self, "_slide", 0.0, 0.3).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func leave(taken: bool) -> void:
		var t := create_tween().set_parallel()
		if taken:
			_flash = 1.0
			t.tween_property(self, "_flash", 0.0, 0.3)
			t.tween_property(self, "_slide", -10.0, 0.3).set_ease(Tween.EASE_OUT)
		else:
			t.tween_property(self, "modulate:a", 0.0, 0.2)
			t.tween_property(self, "_slide", 30.0, 0.25).set_ease(Tween.EASE_IN)

	func _process(dt: float) -> void:
		_lift = move_toward(_lift, 4.0 if has_focus() else 0.0, dt * 40.0)
		queue_redraw()

	func _draw() -> void:
		draw_set_transform(Vector2(0, roundf(_slide - _lift)))
		UiCardFace.paint_charm(self, size, has_focus(), id, str(slot + 1))
		if _flash > 0.0:
			draw_rect(Rect2(Vector2.ONE * 2, size - Vector2.ONE * 4), Color(UiKit.CREAM, _flash))
