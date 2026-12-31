class_name UiCardFace
## Paints one card: charms to pick, idol offers and their curses all share this look.

const SIZE := Vector2(132, 158)


## `art` is [sheet, frame, cell size, scale]. `foot` is the line at the bottom left, `corner` bottom right,
## `shade` colours the picture.
static func paint(ci: CanvasItem, size: Vector2, hot: bool, tag: String, tint: Color, art: Array,
		title: String, body: String, foot := "", corner := "", shade := Color.WHITE) -> void:
	var mid := size.x / 2.0
	ci.draw_style_box(UiKit.panel_style(hot), Rect2(Vector2.ZERO, size))
	UiKit.text(ci, Vector2(mid, 9), tag, tint, 10, UiKit.CENTER)
	var plate := Rect2(mid - 25, 24, 50, 46)
	ci.draw_rect(plate, UiKit.INK)
	ci.draw_rect(plate.grow(-1), tint, false, 1.0)
	var cell: Vector2 = art[2]
	UiKit.draw_icon(ci, art[0], art[1], cell, plate.get_center() - cell * art[3] / 2.0, art[3], shade)
	UiKit.text(ci, Vector2(mid, 75), title, UiKit.GOLD if hot else UiKit.CREAM, 10, UiKit.CENTER)
	var y := 90.0
	for line in UiKit.wrap(body, size.x - 22.0):
		UiKit.text(ci, Vector2(mid, y), line, UiKit.BONE, 10, UiKit.CENTER, false)
		y += 11.0
	if foot:
		UiKit.text(ci, Vector2(10, size.y - 20), foot, UiKit.FOAM, 10, UiKit.LEFT, false)
	if corner:
		UiKit.text(ci, Vector2(size.x - 11, size.y - 20), corner, tint, 10, UiKit.RIGHT)


static func paint_charm(ci: CanvasItem, size: Vector2, hot: bool, id: StringName, corner := "") -> void:
	var info: Dictionary = Charms.LIST[id]
	var have: int = Game.run.stacks(id) if Game.run else 0
	paint(ci, size, hot, Charms.TIER_NAMES[info.tier], UiKit.TIERS[info.tier],
		["charms", Charms.index(id), Vector2(20, 20), 2.0], info.name, info.text,
		"Have %d of %d" % [have, info.max] if have > 0 else "", corner)
