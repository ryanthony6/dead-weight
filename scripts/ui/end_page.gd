class_name UiEnd
extends UiScreen
## How the run went. There are five ways it can end; WORDS has the lettering for each. A picture of how it
## ended, the numbers, and the charms that came along.

signal home

const PICTURE := Vector2(112, 96)
const COUNT_TIME := 0.7  ## numbers roll up over this long
## A word in the killer's name -> its portrait.
const FACES := {"bosun": 0, "pearl": 1, "undertow": 2, "sleeper": 3, "countess": 4, "lantern": 5, "stargazer": 7, "undertaker": 8, "shipworm": 9, "morning": 6, "???": 10, "king": 11, "atlas": 12, "poseidon": 13}
const SUNK := &"sunk"  # died before the end
const OUT := &"out"  # beat the Undertow and surfaced
const KEPT := &"lost"  # beat the Undertow, went on, and didn't come back
const DEEP := &"won"  # beat the Sleeper
const TIDE := &"tide"  # beat Poseidon
const PAINTINGS := {DEEP: "ending_deep", TIDE: "ending_tide"}
## [title, colour, line under it, line for a record, line without one]
const WORDS := {
	SUNK: ["You sank", UiKit.CORAL, "", "Deepest you've been.", ""],
	OUT: ["You got out", UiKit.GOLD, "The Undertow is dead and the crew can rest.", "Fastest dive yet.", ""],
	KEPT: ["It kept you", UiKit.LILAC, "You beat the Undertow. Then you went to look.", "Fastest dive yet, all the same.", "The Undertow is still dead. It counts."],
	DEEP: ["Back to sleep", UiKit.LIME, "You put a god to bed with an anchor.", "Fastest dive yet.", "Nobody up there will believe you."],
	TIDE: ["The sea lets go", UiKit.GOLD, "Every drop of it was his. Not any more.", "Fastest dive yet.", "She swims you up herself."],
}

var _title: Label
var _line: Label
var _grid: GridContainer
var _best: Label
var _picture: Control
var _charms: UiCharmStrip
var _going := false
var _how := SUNK
var _behind: Control
var _face := -1
var _t := 0.0
var _counts := []  # [label, final value, formatter]


func _ready() -> void:
	dim(0.8)
	_behind = Control.new()  # the painting for the two true endings
	_behind.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_behind.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	_behind.draw.connect(_draw_painting)
	UiKit.full_rect(_behind)
	add_child(_behind)
	var v := center_box(4)
	_title = UiKit.label("", UiKit.CORAL, 30, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_title)
	_line = UiKit.label("", UiKit.BONE, 10, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_line)
	var mid := row(6)
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(mid)
	_picture = Control.new()
	_picture.custom_minimum_size = PICTURE + Vector2(6, 6)
	_picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_picture.clip_contents = true
	_picture.draw.connect(_draw_picture)
	mid.add_child(_picture)
	var p := PanelContainer.new()
	mid.add_child(p)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.custom_minimum_size.x = 200
	_grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_grid.add_theme_constant_override("h_separation", 20)
	_grid.add_theme_constant_override("v_separation", 3)
	p.add_child(_grid)
	_charms = UiCharmStrip.new()
	v.add_child(_charms)
	_best = UiKit.label("", UiKit.GOLD, 10, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_best)
	first = UiKit.button("Back to base", _on_home, 110)
	first.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(first)


func fill(won: bool, new_best: bool, deep: StringName) -> void:
	_going = false
	_how = SUNK if not won else (deep if deep in [KEPT, DEEP, TIDE] else OUT)
	_face = -1
	_t = 0.0
	var run: Game.Run = Game.run
	var words: Array = WORDS[_how]
	_title.text = words[0]
	_title.add_theme_color_override("font_color", words[1])
	_line.text = words[2]
	if _how == SUNK:
		_line.text = "Killed by %s." % run.killer if run.killer else "The sea keeps this one."
	if _how in [SUNK, KEPT]:
		for word: String in FACES:
			if run.killer.to_lower().contains(word):
				_face = FACES[word]
	if _face >= 0 and not UiKit.has_frame("portraits", _face, PICTURE):
		_face = -1
	_behind.visible = PAINTINGS.has(_how) and UiKit.has_tex(PAINTINGS[_how])
	_picture.visible = not _behind.visible  # the painting is picture enough
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	_counts.clear()
	if _how in [SUNK, KEPT]:
		_stat("Got to").text = UiKit.place(run.depth, run.room)
	_count("Time", run.time, UiKit.clock)
	_count("Kills", run.kills)
	_count("Best Heave streak", run.best_streak)
	_count("Pearls left", run.pearls)
	_count("Brass earned", run.brass)
	_charms.show_run(run)
	_best.text = words[3] if new_best else words[4]
	if _how == DEEP and Game.meta.get("sleeper_wins", 0) == 1:
		_best.text = "Star Iron is waiting in the Locker."
	elif _how == TIDE and Game.meta.get("tide_wins", 0) == 1:
		_best.text = "The Trident is waiting in the Locker."
	_best.visible = not _best.text.is_empty()


func back() -> void:
	pass


func _on_home() -> void:
	if not _going:
		_going = true
		home.emit()


func _stat(what: String) -> Label:
	var a := UiKit.label(what, UiKit.BONE)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_child(a)
	var b := UiKit.label("", UiKit.CREAM, 10, HORIZONTAL_ALIGNMENT_RIGHT)
	_grid.add_child(b)
	return b


func _count(what: String, value: float, format := func(x: float) -> String: return str(roundi(x))) -> void:
	_counts.append([_stat(what), value, format])


func _process(dt: float) -> void:
	if not visible:
		return
	_t += dt
	var part := ease(clampf((_t - 0.15) / COUNT_TIME, 0.0, 1.0), 0.4)
	for c: Array in _counts:
		c[0].text = c[2].call(c[1] * part)
	_picture.queue_redraw()


## At its own size and centred, so the pixels stay square.
func _draw_painting() -> void:
	var art := UiKit.tex(PAINTINGS[_how])
	_behind.draw_texture_rect_region(art, Rect2(Vector2.ZERO, size), Rect2(((art.get_size() - size) / 2.0).round(), size))


func _draw_picture() -> void:
	var at := Vector2(3, 3)
	var c := _picture
	if _face >= 0:
		UiKit.draw_icon(c, "portraits", _face, PICTURE, at)
	else:
		_draw_water(c, at)
	c.draw_rect(Rect2(Vector2(0.5, 0.5), c.size - Vector2.ONE), UiKit.INK, false, 1.0)
	c.draw_rect(Rect2(Vector2(1.5, 1.5), c.size - Vector2.ONE * 3), WORDS[_how][1] if _how != SUNK else UiKit.SAND, false, 1.0)
	c.draw_rect(Rect2(Vector2(2.5, 2.5), c.size - Vector2.ONE * 5), UiKit.INK, false, 1.0)


## The diver going down, or coming up into the light.
func _draw_water(c: Control, at: Vector2) -> void:
	var rising := _how in [OUT, DEEP, TIDE]
	var bands := [UiKit.FOAM, Color("2b8a83"), Color("1d5563"), UiKit.NAVY] if rising else [UiKit.NAVY, UiKit.DEEP, UiKit.INK, UiKit.INK]
	var tall := PICTURE.y / bands.size()
	for i in bands.size():
		c.draw_rect(Rect2(at + Vector2(0, i * tall), Vector2(PICTURE.x, tall)), bands[i])
		if i > 0:  # thin the edge out so the bands blend
			for step in 3:
				for x in range(step % 2 * 2, int(PICTURE.x), 2 << step):
					c.draw_rect(Rect2(at + Vector2(x, i * tall - step - 1), Vector2.ONE), bands[i])
	for i in 4:
		var x := 18.0 + i * 24.0 + sin(_t * 0.6 + i) * 4.0
		var beam := PackedVector2Array([at + Vector2(x, 0), at + Vector2(x + 10, 0), at + Vector2(x - 8, PICTURE.y), at + Vector2(x - 30, PICTURE.y)])
		c.draw_colored_polygon(beam, Color(UiKit.CREAM, 0.12 if rising else 0.03))
	var dir := -1.0 if rising else 1.0
	for i in 9:
		var p := Vector2(fposmod(i * 37.0, PICTURE.x - 6.0) + 3.0, fposmod(i * 53.0 - _t * (14.0 + i * 3.0), PICTURE.y - 4.0))
		c.draw_rect(Rect2((at + p).round(), Vector2.ONE * (1 + i % 3)), Color(UiKit.FOAM, 0.5))
	var y := PICTURE.y / 2.0 - 26.0 + dir * minf(_t * 5.0, 14.0) + sin(_t * 1.6) * 2.0
	if rising:
		UiKit.draw_icon(c, "diver_down", 0, Vector2(26, 26), at + Vector2(PICTURE.x / 2.0 - 26.0, y), 2.0)
	else:
		UiKit.draw_icon(c, "diver_down", 2, Vector2(26, 26), at + Vector2(PICTURE.x / 2.0 - 26.0, y), 2.0, Color(0.72, 0.8, 0.95))


## The charms from the run, in one row or two even ones.
class UiCharmStrip:
	extends Control

	const WIDEST := 14

	var _run: Game.Run
	var _per_row := WIDEST

	func show_run(run: Game.Run) -> void:
		_run = run
		visible = not run.charms.is_empty()
		var rows := ceili(run.charms.size() / float(WIDEST))
		_per_row = ceili(run.charms.size() / maxf(rows, 1.0))
		custom_minimum_size = Vector2(0, rows * 23)
		queue_redraw()

	func _draw() -> void:
		var ids: Array = _run.charms.keys()
		for i in ids.size():
			var in_row := mini(ids.size() - i / _per_row * _per_row, _per_row)
			var x := (size.x - in_row * 24.0) / 2.0 + i % _per_row * 24.0
			var p := Vector2(roundf(x) + 1, i / _per_row * 23.0)
			var info: Dictionary = Charms.LIST[ids[i]]
			draw_rect(Rect2(p, Vector2(22, 22)), UiKit.INK)
			draw_rect(Rect2(p + Vector2(0, 21), Vector2(22, 1)), UiKit.TIERS[info.tier])
			UiKit.draw_icon(self, "charms", Charms.index(ids[i]), Vector2(20, 20), p + Vector2(1, 0))
			var n: int = _run.charms[ids[i]]
			if n > 1:
				UiKit.text(self, p + Vector2(23, 11), str(n), UiKit.CREAM, 10, UiKit.RIGHT)
