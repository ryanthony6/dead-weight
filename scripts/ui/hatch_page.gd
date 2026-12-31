class_name UiHatch
extends UiScreen
## At the hatch, when a dive was put aside: go on with it, or give it up for a new one.

signal answered(what: StringName)

const CONTINUE := &"continue"
const NEW := &"new"

var _where: Label
var _more: Label
var _new: Button
var _sure := false
var _done := false


func _ready() -> void:
	pauses = true
	muffles = false
	dim(0.8)
	var v := center_box(5)
	v.add_child(UiKit.label("Your last dive", UiKit.GOLD, 20, HORIZONTAL_ALIGNMENT_CENTER))
	_where = UiKit.label("", UiKit.CREAM, 10, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_where)
	_more = UiKit.label("", UiKit.SAND, 10, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_more)
	first = UiKit.button("Continue", _answer.bind(CONTINUE), 150)
	_new = UiKit.button("", _on_new, 150)
	_new.focus_exited.connect(_unsure)
	for b: Button in [first, _new, UiKit.button("Not yet", back, 150)]:
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(b)


func show_dive(run: Game.Run) -> void:
	_done = false
	_unsure()
	_where.text = UiKit.place(run.depth, run.room)
	var charms := 0
	for n: int in run.charms.values():
		charms += n
	_more.text = "Air %d of %d, %d charm%s, %s" % [run.hp, run.max_hp, charms, "" if charms == 1 else "s", UiKit.clock(run.time)]


func back() -> void:
	Sfx.play(&"ui_back")
	_answer(&"")


func _on_new() -> void:
	if not _sure:
		_sure = true
		_new.text = "End that dive? Press again"
		return
	_answer(NEW)


func _unsure() -> void:
	_sure = false
	_new.text = "New game"


func _answer(what: StringName) -> void:
	if not _done:
		_done = true
		answered.emit(what)
