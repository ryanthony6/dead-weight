class_name UiPause
extends UiScreen
## Pause menu on the left, everything you are carrying on the right. In the lobby there is nothing to
## carry or give up, only the way back to the title.

signal abandon
signal leave
signal keep

var _list: VBoxContainer
var _head: Label
var _where: Label
var _keep: Button
var _abandon: Button
var _bag: Control
var _sure := false


func _ready() -> void:
	pauses = true
	hides_hud = true
	dim()
	var h := row(10)
	var cc := CenterContainer.new()
	UiKit.full_rect(cc)
	add_child(cc)
	cc.add_child(h)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 4)
	h.add_child(left)
	left.add_child(UiKit.label("Paused", UiKit.GOLD, 20))
	_where = UiKit.label("", UiKit.BONE)
	left.add_child(_where)
	first = UiKit.button("Resume", back, 124)
	left.add_child(first)
	left.add_child(UiKit.button("Settings", func() -> void: ui.open_settings(), 124))
	left.add_child(UiKit.button("Controls", func() -> void: ui.open_controls(), 124))
	_keep = UiKit.button("Save and exit", func() -> void: keep.emit(), 124)
	left.add_child(_keep)
	_abandon = UiKit.button("Abandon run", _on_abandon, 124)
	_abandon.focus_exited.connect(_unsure)
	left.add_child(_abandon)

	_bag = PanelContainer.new()
	h.add_child(_bag)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 4)
	_bag.add_child(right)
	_head = UiKit.label("", UiKit.SAND)
	right.add_child(_head)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(280, 188)  # seven whole rows
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	right.add_child(sc)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 1)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_list)


func opened() -> void:
	_unsure()
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	var run: Game.Run = Game.run
	_bag.visible = not _at_base()
	_keep.visible = not _at_base() and ui.can_save.call()
	if _at_base():
		_where.text = "Back at base"
		return
	_where.text = "%s\nTime %s\nKills %d" % [UiKit.place(run.depth, run.room).replace(", r", "\nR"),
		UiKit.clock(run.time), run.kills]
	if run.curse:
		_list.add_child(UiCharmRow.new(run.curse, run.curse_rooms))
	_head.text = "Charms" if not run.charms.is_empty() else "No charms yet. Clear a room to find one."
	for id: StringName in run.charms:
		_list.add_child(UiCharmRow.new(id, run.charms[id]))


func _at_base() -> bool:
	return Game.run.depth == Game.BASE


func _on_abandon() -> void:
	if _at_base():
		leave.emit()
		return
	if not _sure:
		_sure = true
		_abandon.text = "Sure? Press again"
		return
	abandon.emit()


func _unsure() -> void:
	_sure = false
	_abandon.text = "Back to title" if _at_base() else "Abandon run"


class UiCharmRow:
	extends Control

	var id: StringName
	var count: int

	func _init(charm: StringName, n: int) -> void:
		id = charm
		count = n
		custom_minimum_size = Vector2(268, 26)
		UiKit.hover_focus(self)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _draw() -> void:
		if has_focus():
			draw_rect(Rect2(Vector2.ZERO, size), UiKit.NAVY)
		if UiKit.CURSES.has(id):  # for a curse the count is the rooms left
			var curse: Dictionary = UiKit.CURSES[id]
			UiKit.draw_icon(self, "curses", UiKit.CURSES.keys().find(id), Vector2(12, 12), Vector2(7, 7))
			UiKit.text(self, Vector2(28, 2), "%s, %s" % [curse.name, UiHud.rooms_left(count)], UiKit.CORAL)
			UiKit.text(self, Vector2(28, 13), curse.text, UiKit.CREAM)
			return
		var info: Dictionary = Charms.LIST[id]
		UiKit.draw_icon(self, "charms", Charms.index(id), Vector2(20, 20), Vector2(3, 3))
		var label: String = info.name + (" x%d" % count if count > 1 else "")
		UiKit.text(self, Vector2(28, 2), label, UiKit.TIERS[info.tier])
		UiKit.text(self, Vector2(28, 13), info.text, UiKit.CREAM)
