class_name UiSettings
extends UiScreen
## Sound, shake and fullscreen. Every change applies at once and is saved on the way out.

var _full: Button


func _ready() -> void:
	dim()
	var v := center_box(6)
	v.add_child(UiKit.label("Settings", UiKit.GOLD, 20, HORIZONTAL_ALIGNMENT_CENTER))
	var p := PanelContainer.new()
	v.add_child(p)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	p.add_child(list)
	for entry: Array in [["Music", "music"], ["Sound", "sfx"], ["Screen shake", "shake"]]:
		var s := UiSlider.new(entry[0], Game.settings[entry[1]])
		s.changed.connect(func(x: float) -> void:
			Game.settings[entry[1]] = x
			Game.apply_settings())
		list.add_child(s)
		if first == null:
			first = s
	_full = UiKit.button("", _toggle_full, 236)
	list.add_child(_full)
	var done := UiKit.button("Back", back, 110)
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(done)


func opened() -> void:
	_show_full()


func _toggle_full() -> void:
	Game.settings.fullscreen = not Game.settings.fullscreen
	Game.apply_settings()
	_show_full()


func _show_full() -> void:
	_full.text = "Fullscreen: %s" % ("on" if Game.settings.fullscreen else "off")


func back() -> void:
	Game.save()
	super()
