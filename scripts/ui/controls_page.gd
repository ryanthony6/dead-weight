class_name UiControls
extends UiScreen
## What every button does, and the anchor tricks worth knowing.

const ROWS := [
	["Move", "WASD", "Left stick"],
	["Aim", "Mouse, or where you walk", "Right stick"],
	["Throw, then haul back", "Left click or J", "RT"],
	["Roll, or zip to the anchor", "Right click, Space or K", "LT"],
	["Call the whale", "E or middle click", "LB"],
	["Use in the base or shop", "E", "A"],
	["Pause", "Esc", "Start"],
]
const TRICKS := [
	["Heave", "Let it land, haul it, and attack just as it reaches your hand."],
	["Swing", "The anchor hits softly up close. Give it room, and let it land."],
	["Hold fast", "While the anchor is stuck in the floor, nothing can push you."],
	["Hook", "The anchor grabs mines, kegs and strongboxes. Haul to fling them."],
	["Trip", "Run with the chain pulled tight and enemies fall over it."],
	["Waits", "Rolls, zips and the whale need a moment to come back."],
]


func _ready() -> void:
	dim()
	var v := center_box(3)
	v.add_child(UiKit.label("Controls", UiKit.GOLD, 20, HORIZONTAL_ALIGNMENT_CENTER))
	var p := PanelContainer.new()
	v.add_child(p)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 7)
	p.add_child(col)
	var keys := _grid(col, 3, 18)
	for head in ["", "Keyboard and mouse", "Gamepad"]:
		keys.add_child(UiKit.label(head, UiKit.SAND))
	for r: Array in ROWS:
		keys.add_child(UiKit.label(r[0], UiKit.CREAM))
		keys.add_child(UiKit.label(r[1], UiKit.GOLD))
		keys.add_child(UiKit.label(r[2], UiKit.GOLD))
	var tricks := _grid(col, 2, 12)
	for t: Array in TRICKS:
		tricks.add_child(UiKit.label(t[0], UiKit.FOAM))
		tricks.add_child(UiKit.label(t[1], UiKit.BONE))
	first = UiKit.button("Back", back)
	first.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(first)


func _grid(into: Control, columns: int, gap: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", gap)
	g.add_theme_constant_override("v_separation", 3)
	into.add_child(g)
	return g
