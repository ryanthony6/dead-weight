class_name UiBook
extends UiScreen
## The book in the lobby: every charm and curse, blacked out until the diver has had it once.

const COLUMNS := 8

var _tabs: Array[Button] = []
var _chapters: Array[ScrollContainer] = []
var _entries := [[], []]  # per chapter
var _open := 0
var _shown: UiBookEntry
var _card: Control


func _ready() -> void:
	pauses = true
	muffles = false
	hides_hud = true
	dim(0.8)
	var v := center_box(6)
	var head := row(6)
	v.add_child(head)
	var title := UiKit.label("Book", UiKit.GOLD, 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var cols := row(8)
	v.add_child(cols)
	var p := PanelContainer.new()
	cols.add_child(p)
	for i in 2:
		var b := UiKit.button("", _turn_to.bind(i), 134)
		head.add_child(b)
		_tabs.append(b)
		var sc := ScrollContainer.new()  # only needed once a chapter outgrows five rows
		sc.custom_minimum_size = Vector2(COLUMNS * 28 + 4, UiCardFace.SIZE.y - 20)
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.follow_focus = true
		p.add_child(sc)
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation", 3)
		sc.add_child(page)
		_chapters.append(sc)
	_add_entries(0, "", Charms.LIST.keys())
	_add_entries(1, "From the idol", UiKit.CURSES.keys())
	_add_entries(1, "From bosses", Game.WEAKNESSES.keys())
	_card = Control.new()
	_card.custom_minimum_size = UiCardFace.SIZE
	_card.draw.connect(_draw_card)
	cols.add_child(_card)
	var done := UiKit.button("Back", back)
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(done)


func _add_entries(chapter: int, heading: String, ids: Array) -> void:
	var page := _chapters[chapter].get_child(0)
	if heading:
		page.add_child(UiKit.label(heading, UiKit.SAND))
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 2)
	grid.add_theme_constant_override("v_separation", 2)
	page.add_child(grid)
	for id: StringName in ids:
		var e := UiBookEntry.new(id)
		e.focus_entered.connect(_show.bind(e))
		grid.add_child(e)
		_entries[chapter].append(e)


func opened() -> void:
	_turn_to(0)


func _turn_to(chapter: int) -> void:
	_open = chapter
	for i in 2:
		_chapters[i].visible = i == chapter
		_chapters[i].scroll_vertical = 0
		var entries: Array = _entries[i]
		var known := entries.filter(func(e: UiBookEntry) -> bool: return e.known()).size()
		_tabs[i].text = "%s: %d of %d" % [["Charms", "Curses"][i], known, entries.size()]
		_tabs[i].modulate = Color.WHITE if i == chapter else Color(0.65, 0.65, 0.7)
	first = _entries[chapter][0]
	_show(first)


## Puts an entry on the card. That counts as having looked at it.
func _show(e: UiBookEntry) -> void:
	_shown = e
	Game.meta.fresh.erase(String(e.id))
	_card.queue_redraw()


func back() -> void:
	Game.save()  # what has been looked at
	super()


func _draw_card() -> void:
	var info := _shown.info
	if not _shown.known():
		UiCardFace.paint(_card, UiCardFace.SIZE, false, "???", UiKit.STEEL, _shown.art, "???", "Not met yet.", "", "", UiBookEntry.SHADE)
	elif info.has("tier"):
		UiCardFace.paint(_card, UiCardFace.SIZE, false, Charms.TIER_NAMES[info.tier], UiKit.TIERS[info.tier], _shown.art, info.name, info.text,
			"Stacks up to %d" % info.max if info.max > 1 else "Doesn't stack")
	else:
		UiCardFace.paint(_card, UiCardFace.SIZE, false, "Curse" if UiKit.CURSES.has(_shown.id) else "Weakness", UiKit.CORAL, _shown.art, info.name, info.text)


## One picture in the book.
class UiBookEntry:
	extends Control

	const SHADE := Color(0, 0, 0, 0.75)

	var id: StringName
	var info: Dictionary
	var art: Array  ## as UiCardFace wants it: [sheet, frame, cell size, scale]

	func _init(entry: StringName) -> void:
		id = entry
		custom_minimum_size = Vector2(26, 26)
		if Charms.LIST.has(id):
			info = Charms.LIST[id]
			art = ["charms", Charms.index(id), Vector2(20, 20), 2.0]
		elif UiKit.CURSES.has(id):
			info = UiKit.CURSES[id]
			art = ["curses", UiKit.CURSES.keys().find(id), Vector2(12, 12), 3.0]
		else:
			info = Game.WEAKNESSES[id]
			art = ["weaknesses", Game.WEAKNESSES.keys().find(id), Vector2(12, 12), 3.0]
		UiKit.hover_focus(self)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
		visibility_changed.connect(queue_redraw)

	func known() -> bool:
		return String(id) in Game.meta.found

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), UiKit.GOLD if has_focus() else UiKit.INK)
		draw_rect(Rect2(Vector2.ONE, size - Vector2(2, 2)), UiKit.NAVY if has_focus() or known() else UiKit.DEEP)
		var scale_by: float = 1.0 if art[2].x > 12 else 2.0
		UiKit.draw_icon(self, art[0], art[1], art[2], (size - art[2] * scale_by) / 2.0, scale_by, Color.WHITE if known() else SHADE)
		if String(id) in Game.meta.fresh and not has_focus():
			draw_circle(Vector2(size.x - 4, 4), 3.0, UiKit.INK)
			draw_circle(Vector2(size.x - 4, 4), 2.0, UiKit.CORAL)
