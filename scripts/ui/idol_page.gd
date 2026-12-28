class_name UiIdol
extends UiScreen
## The sunken idol's offer: a good charm, and a curse that comes with it.

signal answered(took: bool)

var _charm := &""
var _curse := &""
var _done := false
var _t := 0.0
var _cards: Array[Control] = []
var _idol: Control


func _ready() -> void:
	pauses = true
	dim(0.8)
	var v := center_box(5)
	var head := row(8)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(head)
	_idol = Control.new()
	_idol.custom_minimum_size = Vector2(24, 30)
	_idol.draw.connect(_draw_idol)
	head.add_child(_idol)
	head.add_child(UiKit.label("The idol offers", UiKit.GOLD, 20))
	var pair := row(26)
	pair.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(pair)
	for i in 2:
		var c := Control.new()
		c.custom_minimum_size = UiCardFace.SIZE
		c.draw.connect(_draw_card.bind(i))
		pair.add_child(c)
		_cards.append(c)
	var foot := row(8)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(foot)
	first = UiKit.button("Take both", _answer.bind(true), 110)
	foot.add_child(first)
	foot.add_child(UiKit.button("Leave it", _answer.bind(false), 110))


func offer(charm: StringName, curse: StringName) -> void:
	_charm = charm
	_curse = curse
	_done = false
	_t = 0.0


func back() -> void:
	_answer(false)


func _answer(took: bool) -> void:
	if _done:
		return
	_done = true
	Sfx.play(&"curse" if took else &"ui_back", 0.0)
	answered.emit(took)


func _process(dt: float) -> void:
	if visible:
		_t += dt
		_idol.queue_redraw()
		for c in _cards:
			c.queue_redraw()


func _draw_idol() -> void:
	var pulse := 0.5 + 0.5 * sin(_t * 3.0)
	for r: float in [22.0, 17.0]:
		_idol.draw_circle(Vector2(12, 16), r + pulse * 2.0, Color(UiKit.CORAL, 0.07 + 0.06 * pulse))
	UiKit.draw_icon(_idol, "idol", 0, Vector2(24, 30), Vector2.ZERO)


func _draw_card(i: int) -> void:
	var c := _cards[i]
	var slide := 1.0 - ease(clampf((_t - 0.08 * i) / 0.3, 0.0, 1.0), 0.3)
	c.draw_set_transform(Vector2(0, roundf(slide * 40.0)))
	c.modulate.a = clampf((_t - 0.08 * i) / 0.15, 0.0, 1.0)
	if i == 0:
		UiCardFace.paint_charm(c, UiCardFace.SIZE, false, _charm)
		return
	var info: Dictionary = UiKit.CURSES[_curse]
	UiCardFace.paint(c, UiCardFace.SIZE, false, "Curse", UiKit.CORAL,
		["curses", UiKit.CURSES.keys().find(_curse), Vector2(12, 12), 3.0], info.name,
		info.text + " Lasts two rooms.")
	UiKit.text(c, Vector2(-13, 70), "and", UiKit.SAND, 10, UiKit.CENTER)
