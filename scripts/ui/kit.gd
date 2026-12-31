class_name UiKit
## Colours, theme, text drawing and small widget helpers shared by every screen.

const INK := Color("0d0f1c")
const BLACK := Color("06070f")
const DEEP := Color("161d36")
const NAVY := Color("22365c")
const BLUE := Color("33598a")
const BLOOD := Color("7d1d3a")
const MOSS := Color("2f5a3c")
const LIME := Color("acd152")
const MINT := Color("c8f2d4")
const SKY := Color("5b93c4")
const FOAM := Color("79d3b2")
const CREAM := Color("f6edd2")
const BONE := Color("d8c6a2")
const SAND := Color("ad8c63")
const GOLD := Color("f8c450")
const RED := Color("c92f45")
const CORAL := Color("f2686b")
const LILAC := Color("bd86d6")
const STEEL := Color("62738f")
const SILVER := Color("9db0c4")

## Indexed by Charms tier.
const TIERS := [SILVER, LILAC, GOLD]

## In frame order of curses.png.
const CURSES := {
	&"murk": {name = "Murk", text = "You can barely see past your own helmet."},
	&"crew": {name = "Full Crew", text = "Half again as many of them."},
	&"thin": {name = "Thin Air", text = "Nothing gives you air back."},
	&"frenzy": {name = "Frenzy", text = "The crew and every shot are 20% faster."},
	&"vengeful": {name = "Restless Dead", text = "The dead burst where they fell."},
	&"eye": {name = "The Eye", text = "Something strikes where you stand."},
	&"tithe": {name = "Tithe", text = "Every hit also costs you 5 pearls."},
	&"famine": {name = "Famine", text = "Nothing you kill drops pearls."},
	&"calm": {name = "Becalmed", text = "The whale can't hear you."},
}

enum { LEFT, CENTER, RIGHT }

static var _textures := {}
static var _theme: Theme
static var _quiet_until := 0
static var mouse_moved := -1000  ## when the mouse last really moved, in msec


# ------------------------------------------------------------------ assets
static func tex(sheet: String) -> Texture2D:
	if not _textures.has(sheet):
		var path := "res://assets/sprites/%s.png" % sheet
		if ResourceLoader.exists(path):
			_textures[sheet] = load(path)
		else:  # visible stand-in, so a missing sheet is obvious but harmless
			push_warning("UI sprite missing: " + path)
			var im := Image.create(64, 64, false, Image.FORMAT_RGBA8)
			im.fill(Color(1, 0, 1, 0.4))
			_textures[sheet] = ImageTexture.create_from_image(im)
	return _textures[sheet]


static func has_tex(sheet: String) -> bool:
	return ResourceLoader.exists("res://assets/sprites/%s.png" % sheet)


## Whether a sheet exists and is wide enough to hold this frame.
static func has_frame(sheet: String, frame: int, cell: Vector2) -> bool:
	return has_tex(sheet) and tex(sheet).get_width() >= cell.x * (frame + 1)


static func icon(sheet: String, frame: int, size: Vector2) -> AtlasTexture:
	var at := AtlasTexture.new()
	at.atlas = tex(sheet)
	at.region = Rect2(Vector2(size.x * frame, 0), size)
	return at


static func draw_icon(ci: CanvasItem, sheet: String, frame: int, size: Vector2, pos: Vector2,
		scale := 1.0, tint := Color.WHITE) -> void:
	ci.draw_texture_rect_region(tex(sheet), Rect2(pos.round(), size * scale),
		Rect2(Vector2(size.x * frame, 0), size), tint)


static func font() -> Font:
	return theme().default_font


# ------------------------------------------------------------------ places
static func depth_name(depth: int) -> String:
	return Game.DEPTH_NAMES[depth] if depth < Game.DEPTH_NAMES.size() else ""


static func rooms_in(depth: int) -> int:
	return Game.ROOMS[depth]


## Which of a depth's rooms this is, from 0. The city counts as 0 and 1 even if its rooms are numbered 4 and 5.
static func room_in(depth: int, room: int) -> int:
	return room - 4 if depth == Game.CITY and room >= 4 else room


static func has_boss(depth: int, room: int) -> bool:
	return Game.BOSS_ROOMS[depth].has(room)


## "The Reef, room 3 of 6"
static func place(depth: int, room: int) -> String:
	return "%s, room %d of %d" % [depth_name(depth), room_in(depth, room) + 1, rooms_in(depth)]


# ------------------------------------------------------------------ weaknesses
## {name, text, frame} for a weakness, or empty when there is none.
static func weakness(id: StringName) -> Dictionary:
	var all: Dictionary = Game.WEAKNESSES
	return {name = all[id].name, text = all[id].text, frame = all.keys().find(id)} if all.has(id) else {}


## What the boss with this card lays on the diver.
static func boss_weakness(card: int) -> Dictionary:
	for b: Dictionary in Game.BOSSES.values():
		if b.card == card:
			return weakness(b.weakness)
	return {}


# ------------------------------------------------------------------ text
static func text_width(s: String, size := 10) -> float:
	return font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## Draws one line with a dark edge. `pos` is the top of the line; align picks what pos.x means.
static func text(ci: CanvasItem, pos: Vector2, s: String, color := CREAM, size := 10,
		align := LEFT, edge := true) -> void:
	var f := font()
	var w := text_width(s, size)
	var p := pos
	if align == CENTER:
		p.x -= w / 2.0
	elif align == RIGHT:
		p.x -= w
	p = p.floor()
	p.y += roundf(f.get_ascent(size))
	if edge:
		var u := size / 10
		var dark := Color(INK, color.a)
		for o: Vector2 in [Vector2(u, 0), Vector2(-u, 0), Vector2(0, u), Vector2(0, -u), Vector2(u, u)]:
			ci.draw_string(f, p + o, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, dark)
	ci.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


## Heavy lettering for the big moments: a coloured copy behind, peeking out past the dark edge.
static func stamp(ci: CanvasItem, pos: Vector2, s: String, behind: Color, size := 30, align := LEFT) -> void:
	var u := size / 10 + 2.0
	text(ci, pos + Vector2(u, u), s, behind, size, align, false)
	text(ci, pos + Vector2(u, u) - Vector2.ONE, s, behind, size, align, false)
	text(ci, pos, s, CREAM, size, align)


static func wrap(s: String, width: float, size := 10) -> PackedStringArray:
	var lines := PackedStringArray()
	var line := ""
	for word in s.split(" ", false):
		var next := word if line.is_empty() else line + " " + word
		if text_width(next, size) > width and not line.is_empty():
			lines.append(line)
			line = word
		else:
			line = next
	if not line.is_empty():
		lines.append(line)
	return lines


static func clock(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]


# ------------------------------------------------------------------ theme
static func _patch(sheet: String, fill: Color, border: Color, pad: Vector2) -> StyleBox:
	var sb: StyleBox
	if has_tex(sheet):
		var t := StyleBoxTexture.new()
		t.texture = tex(sheet)
		t.set_texture_margin_all(8)
		sb = t
	else:
		var f := StyleBoxFlat.new()
		f.bg_color = fill
		f.border_color = border
		f.set_border_width_all(1)
		sb = f
	sb.content_margin_left = pad.x
	sb.content_margin_right = pad.x
	sb.content_margin_top = pad.y
	sb.content_margin_bottom = pad.y
	return sb


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	_theme = t
	var path := "res://assets/fonts/dw.fnt"
	t.default_font = load(path) if ResourceLoader.exists(path) else ThemeDB.fallback_font
	t.default_font_size = 10
	var pad := Vector2(10, 5)
	t.set_stylebox("normal", "Button", _patch("button", DEEP, BLUE, pad))
	t.set_stylebox("disabled", "Button", _patch("button", DEEP, NAVY, pad))
	for s in ["hover", "pressed", "focus", "hover_pressed"]:
		t.set_stylebox(s, "Button", _patch("button_hot", NAVY, GOLD, pad))
	t.set_color("font_color", "Button", BONE)
	t.set_color("font_disabled_color", "Button", STEEL)
	for s in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(s, "Button", INK)  # the hot button is bright orange
	t.set_stylebox("panel", "PanelContainer", _patch("panel", DEEP, BLUE, Vector2(10, 10)))
	t.set_color("font_color", "Label", CREAM)
	t.set_color("font_shadow_color", "Label", INK)
	t.set_constant("shadow_offset_x", "Label", 0)
	t.set_constant("shadow_offset_y", "Label", 1)
	t.set_constant("line_spacing", "Label", 1)
	for bar in ["VScrollBar"]:
		var track := StyleBoxFlat.new()
		track.bg_color = INK
		track.content_margin_left = 2
		track.content_margin_right = 2
		var grab := StyleBoxFlat.new()
		grab.bg_color = SAND
		t.set_stylebox("scroll", bar, track)
		for s in ["grabber", "grabber_highlight", "grabber_pressed"]:
			t.set_stylebox(s, bar, grab)
	return t


static func panel_style(hot := false) -> StyleBox:
	return _patch("panel_hot" if hot else "panel", NAVY if hot else DEEP, GOLD if hot else BLUE, Vector2(10, 10))


# ------------------------------------------------------------------ widgets
static func label(s: String, color := CREAM, size := 10, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = s
	l.horizontal_alignment = align
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", size)
	if size >= 20:
		l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func button(s: String, on_press: Callable, width := 110) -> Button:
	var b := Button.new()
	b.text = s
	b.custom_minimum_size = Vector2(width, 20)
	return wire(b, on_press)


## Hover takes focus, so there is only ever one highlighted item, plus the menu sounds.
## Only a moving mouse counts: a menu opening under a resting pointer must not grab focus from the keys.
static func wire(b: Button, on_press: Callable, ok_sound := &"ui_ok") -> Button:
	hover_focus(b)
	b.pressed.connect(func() -> void:
		if ok_sound != &"":
			Sfx.play(ok_sound)
		on_press.call())
	return b


static func hover_focus(c: Control) -> void:
	c.focus_mode = Control.FOCUS_ALL
	c.mouse_entered.connect(func() -> void:
		if Time.get_ticks_msec() - mouse_moved < 120 and not c.has_focus():
			c.grab_focus())
	c.focus_entered.connect(func() -> void:
		if Time.get_ticks_msec() > _quiet_until:
			Sfx.play(&"ui_move"))


## Moves focus without the tick sound; for opening and closing screens.
static func focus(c: Control) -> void:
	if c and c.is_visible_in_tree():
		_quiet_until = Time.get_ticks_msec() + 30
		c.grab_focus()


static func full_rect(c: Control) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c
