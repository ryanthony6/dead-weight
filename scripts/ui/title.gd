class_name UiTitle
extends UiScreen
## Title screen: a living backdrop, the logo dropping in on its chain, and the main menu.

signal dive

const LOGO_Y := 14.0
const DROP_TIME := 0.55
const FISH := Vector2(10, 8)
const EYE := Vector2(640, 400)
const EYE_REST := Vector2(9.0, 20.0)  ## how long it stays shut between looks

var _menu: VBoxContainer
var _diving := false
var _record := ""
var _logo: TextureRect
var _landed := false
var _t := 0.0
var _lean := Vector2.ZERO
var _eye_open := 0.0  # 0 shut, 1 half, 2 open; moves slowly between them
var _eye_wait := 4.0
var _eye_awake := false
var _bubbles: Array[Vector4] = []  # x and y as fractions of the screen, rise speed, size
var _schools: Array[Dictionary] = []


func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR  # covers windows wider than the picture
	for i in 26:
		_bubbles.append(Vector4(randf(), randf(), randf_range(0.03, 0.1), randi_range(1, 4)))
	for i in 4:
		_schools.append(_new_school(randf()))
	_logo = TextureRect.new()
	_logo.texture = UiKit.tex("logo")
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_logo.texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
	add_child(_logo)
	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override("separation", 3)
	_menu.texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
	add_child(_menu)
	first = UiKit.button("Dive", _on_dive, 120)
	_menu.add_child(first)
	_menu.add_child(UiKit.button("Settings", func() -> void: ui.open_settings(), 120))
	_menu.add_child(UiKit.button("Controls", func() -> void: ui.open_controls(), 120))
	_menu.add_child(UiKit.button("Quit", func() -> void: get_tree().quit(), 120))
	resized.connect(_layout)


func opened() -> void:
	_diving = false
	_landed = false
	_t = 0.0
	var m: Dictionary = Game.meta
	if m.wins > 0 and m.best_time > 0.0:
		_record = "Best time %s" % UiKit.clock(m.best_time)
	elif m.runs > 0:
		_record = "Deepest so far: " + UiKit.place(m.best_level / Game.ROOMS_PER_DEPTH,
			m.best_level % Game.ROOMS_PER_DEPTH).get_slice(" of", 0)
	else:
		_record = ""
	_layout()
	for i in _menu.get_child_count():  # one after the other, once the logo is down
		var b: Control = _menu.get_child(i)
		b.modulate.a = 0.0
		create_tween().tween_property(b, "modulate:a", 1.0, 0.15).set_delay(DROP_TIME * 0.6 + i * 0.06)


func back() -> void:
	pass


func _on_dive() -> void:
	if not _diving:  # once per visit, however often it is pressed
		_diving = true
		dive.emit()


func _layout() -> void:
	_logo.size = _logo.texture.get_size()
	_menu.reset_size()
	_menu.position = Vector2((size.x - _menu.size.x) / 2.0, 126.0 + _spare() * 0.6).floor()
	_place_logo()


## Height beyond the 270 px everything is laid out for.
func _spare() -> float:
	return maxf(size.y - 270.0, 0.0)


func _place_logo() -> void:
	var rest := LOGO_Y + _spare() * 0.35
	var y := rest + sin((_t - DROP_TIME) * 1.1) * 2.0
	if _t < DROP_TIME:
		var fall := _t / DROP_TIME
		y = lerpf(-110.0, rest, fall * fall)
	elif _t < DROP_TIME + 0.4:
		var after := (_t - DROP_TIME) / 0.4
		y -= absf(sin(after * PI * 2.0)) * 6.0 * (1.0 - after)
	_logo.position = Vector2((size.x - _logo.size.x) / 2.0, y).floor()


func _new_school(x: float) -> Dictionary:
	var right := randf() < 0.5
	return {x = x if x >= 0.0 else (-0.15 if right else 1.15), y = randf_range(0.12, 0.72),
		speed = randf_range(0.02, 0.055) * (1 if right else -1), kind = randi() % 3, count = randi_range(3, 7),
		far = randf_range(0.25, 0.75)}


func _process(dt: float) -> void:
	if not visible:
		return
	_t += dt
	if _t >= DROP_TIME and not _landed:
		_landed = true
		if _logo.visible:
			Sfx.play(&"thunk", 0.0, -4.0, 0.8)
	_place_logo()
	var want := Vector2.ZERO
	if ui.device == &"mouse":
		want = (get_local_mouse_position() / size - Vector2(0.5, 0.5)).clampf(-0.5, 0.5)
	_lean = _lean.lerp(want, minf(dt * 4.0, 1.0))
	if _has_eye():
		_eye_wait -= dt
		if _eye_wait <= 0.0:
			_eye_awake = not _eye_awake
			_eye_wait = randf_range(3.5, 6.0) if _eye_awake else randf_range(EYE_REST.x, EYE_REST.y)
		_eye_open = move_toward(_eye_open, 2.0 if _eye_awake else 0.0, dt * 1.6)
	for i in _bubbles.size():
		_bubbles[i].y -= _bubbles[i].z * dt
		if _bubbles[i].y < -0.05:
			_bubbles[i] = Vector4(randf(), 1.05, randf_range(0.03, 0.1), randi_range(1, 4))
	for i in _schools.size():
		_schools[i].x += _schools[i].speed * dt
		if _schools[i].x < -0.2 or _schools[i].x > 1.2:
			_schools[i] = _new_school(-1.0)
	queue_redraw()


func _draw() -> void:
	var bg := UiKit.tex("title_bg")
	var drift := Vector2(sin(_t * 0.17) * 10.0, sin(_t * 0.23) * 4.0)
	var from := (bg.get_size() - size) / 2.0 + drift + _lean * Vector2(14, 8)
	draw_texture_rect_region(bg, Rect2(Vector2.ZERO, size), Rect2(from.round(), size))
	if _has_eye():
		_draw_eye(from)
	if Game.meta.get("tide_wins", 0) > 0:
		_draw_trident(from)
	_draw_rays()
	_draw_fish()
	_draw_bubbles()
	_draw_edges(drift)
	if _menu.visible:
		UiKit.text(self, Vector2(size.x / 2.0, size.y - 16.0), _record, UiKit.BONE, 10, UiKit.CENTER)


func _has_eye() -> bool:
	return Game.meta.get("sleeper_wins", 0) > 0 and UiKit.has_frame("title_eye", 2, EYE)


## What you left asleep down there. It opens now and then, and turns a little toward the pointer.
func _draw_eye(from: Vector2) -> void:
	var look := (_lean * Vector2(10, 7) * clampf(_eye_open - 1.0, 0.0, 1.0)).round()
	UiKit.draw_icon(self, "title_eye", clampi(roundi(_eye_open), 0, 2), EYE, look - from.round())


## What you brought back from below Atlantis, standing in the sand beside you. It catches the light now and then.
func _draw_trident(from: Vector2) -> void:
	draw_set_transform(Vector2(126, 262) - from.round(), 1.42)
	draw_texture(UiKit.tex("poseidon_trident"), Vector2(-56, -13), Color(0.72, 0.78, 0.86))
	var k := fposmod(_t, 7.0) / 0.7
	if k < 1.0:
		draw_rect(Rect2(-56.0 + roundf(k * 104.0), -1, 7, 3), Color(1, 1, 1, sin(k * PI) * 0.8))
	draw_set_transform(Vector2.ZERO)


## Light from the surface, swelling and fading out of step.
func _draw_rays() -> void:
	for i in 5:
		var x := size.x * (0.1 + 0.2 * i) + sin(_t * 0.13 + i * 2.0) * 18.0
		var w := 16.0 + 8.0 * sin(i * 3.7)
		var glow := 0.05 * (0.5 + 0.5 * sin(_t * 0.5 + i * 1.9))
		draw_colored_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + w, 0),
			Vector2(x + w * 2.4 - size.y * 0.5, size.y * 0.85), Vector2(x - size.y * 0.5, size.y * 0.85)]), Color(UiKit.FOAM, glow))


func _draw_fish() -> void:
	for s in _schools:
		var tint := Color(0.45, 0.75, 0.85).lerp(Color.WHITE, s.far)
		tint.a = 0.35 + 0.5 * s.far
		var flip := -1.0 if s.speed < 0.0 else 1.0
		for i: int in s.count:
			var p := Vector2(s.x * size.x - flip * i * 11.0, s.y * size.y + sin(i * 2.4) * 9.0 + sin(_t * 1.4 + i) * 2.0)
			var frame: int = s.kind * 2 + int(_t * 6.0 + i) % 2
			draw_set_transform(p.round(), 0.0, Vector2(flip, 1.0))
			UiKit.draw_icon(self, "fish", frame, FISH, -FISH / 2.0, 1.0, tint)
	draw_set_transform(Vector2.ZERO)


func _draw_bubbles() -> void:
	for b in _bubbles:
		var p := Vector2(b.x * size.x + sin(_t * 1.5 + b.x * 40.0) * 3.0, b.y * size.y).round()
		var tint := Color(UiKit.FOAM, 0.2 + b.w * 0.12)
		if b.w < 3:
			draw_rect(Rect2(p, Vector2(b.w, b.w)), tint)
		else:  # a little hollow bubble with a highlight
			var n := b.w + 1
			for r in [Rect2(1, 0, n - 2, 1), Rect2(1, n - 1, n - 2, 1), Rect2(0, 1, 1, n - 2), Rect2(n - 1, 1, 1, n - 2)]:
				draw_rect(Rect2(p + r.position, r.size), tint)
			draw_rect(Rect2(p + Vector2(1, 1), Vector2.ONE), Color(UiKit.CREAM, 0.7))


## Dark wreckage close to the eye, moving more than the rest when you move the mouse.
func _draw_edges(drift: Vector2) -> void:
	var near := -drift * 1.5 - _lean * Vector2(40, 20)
	var cell := Vector2(96, 96)
	UiKit.draw_icon(self, "foreground_wreck", 1, cell, Vector2(-26, -16) + near, 1.0)
	draw_set_transform(Vector2(size.x, 0), 0.0, Vector2(-1, 1))
	UiKit.draw_icon(self, "foreground_wreck", 2, cell, Vector2(-20, 6) + near * Vector2(-1, 1), 1.0)
	UiKit.draw_icon(self, "foreground_reef", 0, cell, Vector2(-26, size.y - 74.0) + near * Vector2(-1, 1), 1.0)
	draw_set_transform(Vector2.ZERO)
