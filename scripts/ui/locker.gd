class_name UiLocker
extends UiScreen
## Where brass goes: permanent upgrades on the left, anchors on the right.

var _rows: Array[UiLockerRow] = []
var _note: Label
var _total: UiBrassTotal


func _ready() -> void:
	pauses = true
	muffles = false
	hides_hud = true
	dim(0.8)
	var v := center_box(6)
	var head := row()
	v.add_child(head)
	var name_label := UiKit.label("Locker", UiKit.GOLD, 20)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_label)
	_total = UiBrassTotal.new()
	head.add_child(_total)

	var cols := row(8)
	v.add_child(cols)
	for side in 2:
		var p := PanelContainer.new()
		cols.add_child(p)
		var list := VBoxContainer.new()
		list.add_theme_constant_override("separation", 2 if side == 0 else 3)
		p.add_child(list)
		for id: StringName in (Game.LOCKER if side == 0 else Game.ANCHORS):
			var r := UiLockerRow.new(id, side == 1)
			UiKit.wire(r, _pick.bind(r), &"")
			r.focus_entered.connect(_describe.bind(r))
			list.add_child(r)
			_rows.append(r)
	first = _rows[0]

	var strip := PanelContainer.new()
	v.add_child(strip)
	_note = UiKit.label("", UiKit.CREAM, 10, HORIZONTAL_ALIGNMENT_CENTER)
	strip.add_child(_note)
	var done := UiKit.button("Back", back)
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(done)
	done.focus_entered.connect(func() -> void: _note.text = "Brass stays with you when you die.")


func opened() -> void:
	_total.snap()
	_refresh()
	_describe(_rows[0])


func _pick(r: UiLockerRow) -> void:
	if r.locked():
		Sfx.play(&"deny")
		return
	var before: int = Game.meta.brass
	var already: bool = r.is_anchor and String(r.id) == Game.meta.anchor
	var ok: bool = already or (Game.choose_anchor(r.id) if r.is_anchor else Game.buy_locker(r.id))
	if not ok:
		Sfx.play(&"deny")
		if r.is_anchor or Game.locker_cost(r.id) >= 0:
			_total.refuse()
	elif Game.meta.brass < before:
		Sfx.play(&"buy")
		r.flash()
	else:
		Sfx.play(&"ui_ok")
	_refresh()
	_describe(r)


func _describe(r: UiLockerRow) -> void:
	_note.text = "Beat what sleeps below." if r.locked() else r.info.text


func _refresh() -> void:
	for r in _rows:
		r.queue_redraw()


## One line of the locker: name, level pips or status, and the price.
class UiLockerRow:
	extends Button

	var id: StringName
	var is_anchor: bool
	var info: Dictionary
	var _glow := 0.0

	func _init(row_id: StringName, anchor: bool) -> void:
		id = row_id
		is_anchor = anchor
		info = Game.ANCHORS[id] if anchor else Game.LOCKER[id]
		custom_minimum_size = Vector2(190, 30) if anchor else Vector2(210, 20)

	## Star Iron has no price; it can only be earned.
	func locked() -> bool:
		return is_anchor and not Game.owns_anchor(id) and (id == &"star" or info.get("cost", -1) < 0)

	func flash() -> void:
		_glow = 1.0
		create_tween().tween_method(func(x: float) -> void:
			_glow = x
			queue_redraw(), 1.0, 0.0, 0.5)

	func _draw() -> void:
		if is_anchor:
			_draw_anchor()
		else:
			_draw_upgrade()
		if _glow > 0.0:
			draw_rect(Rect2(Vector2(2, 2), size - Vector2(4, 4)), Color(UiKit.GOLD, _glow * 0.5))

	## Dark and plain on the bright focused row, coloured with an edge everywhere else.
	func _say(at: Vector2, s: String, color: Color, align := UiKit.LEFT) -> void:
		var hot := has_focus()
		UiKit.text(self, at, s, UiKit.INK if hot else color, 10, align, not hot)

	func _draw_upgrade() -> void:
		_say(Vector2(9, 5), info.name, UiKit.CREAM)
		var lvl: int = Game.locker_level(id)
		for i: int in info.costs.size():
			var r := Rect2(112 + i * 9, 7, 6, 6)
			draw_rect(r.grow(1), UiKit.INK)
			draw_rect(r, UiKit.GOLD if i < lvl else UiKit.NAVY)
		_draw_price(Game.locker_cost(id), Vector2(size.x - 9, 5), "Full")

	func _draw_anchor() -> void:
		var shut := locked()
		UiKit.draw_icon(self, "anchor", Game.ANCHORS.keys().find(id), Vector2(24, 24), Vector2(9, 3), 1.0,
			Color(0, 0, 0, 0.75) if shut else Color.WHITE)
		_say(Vector2(40, 5), info.name, UiKit.STEEL if shut else UiKit.CREAM)
		if String(id) == Game.meta.anchor:
			_say(Vector2(40, 16), "In hand", UiKit.FOAM)
		elif Game.owns_anchor(id):
			_say(Vector2(40, 16), "Yours", UiKit.SILVER)
		elif shut:
			_say(Vector2(40, 16), "Locked", UiKit.STEEL)
		else:
			_draw_price(info.cost, Vector2(size.x - 9, 16), "")
			_say(Vector2(40, 16), "For sale", UiKit.STEEL)

	func _draw_price(cost: int, right: Vector2, done: String) -> void:
		if cost < 0:
			_say(right, done, UiKit.FOAM, UiKit.RIGHT)
			return
		var can: bool = Game.meta.brass >= cost
		_say(right, str(cost), UiKit.CREAM if can else UiKit.CORAL, UiKit.RIGHT)
		UiKit.draw_icon(self, "brass", 0, Vector2(10, 10), right - Vector2(UiKit.text_width(str(cost)) + 13, 0))


## Brass count that rolls to its new value, and shakes when you can't afford something.
class UiBrassTotal:
	extends Control

	var _shown := 0.0
	var _shake := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(80, 20)

	func snap() -> void:
		_shown = Game.meta.brass

	func refuse() -> void:
		_shake = 0.3

	func _process(dt: float) -> void:
		if is_visible_in_tree():
			_shown = move_toward(_shown, Game.meta.brass, dt * maxf(60.0, absf(_shown - Game.meta.brass) * 5.0))
			_shake = maxf(_shake - dt, 0.0)
			queue_redraw()

	func _draw() -> void:
		var x := size.x - 2.0 + (roundf(sin(_shake * 60.0) * 2.0) if _shake > 0.0 else 0.0)
		var s := str(roundi(_shown))
		UiKit.text(self, Vector2(x, 6), s, UiKit.CORAL if _shake > 0.0 else UiKit.CREAM, 10, UiKit.RIGHT)
		UiKit.draw_icon(self, "brass", 0, Vector2(10, 10), Vector2(x - UiKit.text_width(s) - 13, 6))
