class_name UI
extends CanvasLayer
## The HUD and every menu. Main calls the functions here and listens to the signals.

signal to_base
signal to_title
signal abandon_run
signal save_run

const WIPE_TIME := 0.38
const GUARD_MSEC := 500  ## screens that interrupt a fight ignore input this long

## What the player last touched: &"mouse", &"keys" or &"pad".
var device := &"mouse"
var can_save: Callable  ## set by Main: whether the run can be put aside right now

var _world: World
var _stack: Array[UiScreen] = []
var _in_run := false
var _wiping := false
var _deaf_until := 0

var _hud := UiHud.new()
var _reticle := UiReticle.new()
var _notices := UiNotices.new()
var _title := UiTitle.new()
var _locker := UiLocker.new()
var _settings := UiSettings.new()
var _controls := UiControls.new()
var _book := UiBook.new()
var _pick := UiCharmPick.new()
var _pause := UiPause.new()
var _end := UiEnd.new()
var _idol := UiIdol.new()
var _hatch := UiHatch.new()
var _boss_card := UiBossCard.new()
var _depth_card := UiDepthCard.new()
var _sleeper_card := UiSleeperCard.new()
var _tide_card := UiTideCard.new()
var _countess_card := UiCountessCard.new()
var _lantern_card := UiLanternCard.new()
var _city_card := UiCityCard.new()
var _wipe := ColorRect.new()


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_add_pad_button(&"ui_accept", JOY_BUTTON_A)
	_add_pad_button(&"ui_cancel", JOY_BUTTON_B)
	_hud.ui = self
	_reticle.ui = self
	_notices.ui = self
	for c: CanvasItem in [_hud, _reticle, _notices]:
		c.visible = false
		add_child(c)
	for s: UiScreen in [_title, _pick, _idol, _hatch, _end, _pause, _locker, _book, _settings, _controls]:
		s.ui = self
		add_child(s)
	for s: UiScreen in [_locker, _book, _settings, _controls, _pause]:
		s.back_pressed.connect(_pop.bind(s))
	_title.dive.connect(func() -> void: to_base.emit())
	_end.home.connect(func() -> void: to_base.emit())
	_pause.leave.connect(func() -> void: to_title.emit())
	_pause.keep.connect(func() -> void: save_run.emit())
	_pause.abandon.connect(func() -> void:
		_pop(_pause)
		abandon_run.emit())

	UiKit.full_rect(_wipe)
	_wipe.visible = false
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/ui/wipe.gdshader")
	_wipe.material = m
	add_child(_wipe)
	for s: UiShow in [_boss_card, _countess_card, _lantern_card, _sleeper_card, _tide_card, _depth_card, _city_card]:  # above the wipe, so they can play while it is shut
		s.ui = self
		add_child(s)


# ------------------------------------------------------------------ API used by Main
func show_title() -> void:
	show_hud(false)
	_close_all()
	_push(_title)


## Turning the HUD on also puts away the title and end screens.
func show_hud(on: bool) -> void:
	_in_run = on
	if on:
		_close_all()
		_hud.snap()
	else:
		_notices.clear()
		boss_bar(null)
		objective("")
		_sync()


func bind(world: World) -> void:
	_world = world


## Shows the cards and returns the one taken. The tree is paused meanwhile.
func pick_charm(options: Array[StringName], luck := 0.0) -> StringName:
	if options.is_empty():
		return &""
	_pick.deal(options, luck)
	_push(_pick)
	var id: StringName = await _pick.chosen
	_pop(_pick)
	return id


func boss_bar(boss: Enemy) -> void:
	_hud.set_boss(boss)


## What the room wants, under the depth name. `progress` 0..1 draws a bar; empty text hides it.
func objective(text: String, progress := -1.0) -> void:
	_hud.set_objective(text, progress)


## The boss's entrance, 3 to 5 s so its weakness can be read. The tree is paused meanwhile, and nothing skips it.
func boss_card(index: int, boss_name: String, line: String) -> void:
	if index in [3, 13]:  # the last ones have the whole screen
		var page: UiShow = _sleeper_card if index == 3 else _tide_card
		page.call(&"setup", boss_name, line)
		await _play(page)
		return
	var card: UiBossCard = {4: _countess_card, 5: _lantern_card}.get(index, _boss_card)
	card.setup(index, boss_name, line)
	await _play(card)


## Arriving at a new depth, about 2.7 s, or 4.9 s for the Sunless Throne. Works over a shut wipe and leaves it shut. Attack skips it.
func depth_card(depth: int) -> void:
	var card := _city_card if depth == Game.CITY else _depth_card
	card.setup(depth)
	await _play(card)


## Shows the idol's charm and curse. True if the player takes them; applying both is up to the caller.
func offer_idol(charm: StringName, curse: StringName) -> bool:
	_idol.offer(charm, curse)
	_push(_idol)
	var took: bool = await _idol.answered
	_pop(_idol)
	return took


## At the hatch with a dive put aside. Returns UiHatch.CONTINUE, UiHatch.NEW, or nothing to stay in the lobby.
func ask_dive(run: Game.Run) -> StringName:
	_hatch.show_dive(run)
	_push(_hatch)
	var what: StringName = await _hatch.answered
	_pop(_hatch)
	return what


func _play(show: UiShow) -> void:
	_push(show)
	await show.over
	_pop(show)


func banner(title: String, subtitle := "") -> void:
	_notices.banner(title, subtitle)


func toast(text: String) -> void:
	_notices.toast(text)


func tip(text: String) -> void:
	_notices.tip(text)


## `deep` is for runs that went on: &"lost" if something down there won, &"won" if the Sleeper is beaten, &"tide" if Poseidon is. All are wins.
func show_end(won: bool, new_best: bool, deep := &"") -> void:
	show_hud(false)
	_close_all()
	_end.fill(won, new_best, deep)
	_push(_end)


func wipe_out() -> void:
	await _iris(false)


func wipe_in() -> void:
	await _iris(true)


func player() -> Player:
	return _world.player if _in_run and is_instance_valid(_world) and is_instance_valid(_world.player) else null


## Where the player is drawn, or the middle of the screen when nobody is playing.
func player_on_screen() -> Vector2:
	if _in_run and is_instance_valid(_world) and is_instance_valid(_world.player):
		return _world.player.get_global_transform_with_canvas().origin
	return _wipe.get_viewport_rect().size / 2.0


## True while a screen or a wipe has the player's attention.
func busy() -> bool:
	return _wiping or not _stack.is_empty()


## Seconds left on a dodge pressed too early, for the shake.
func denied() -> float:
	return _hud.denied


## The free band between what the HUD draws at the top and at the bottom of the screen.
func hud_bottom() -> float:
	return _hud.bottom()


func hud_floor() -> float:
	return _hud.floor_line()


# ------------------------------------------------------------------ screens
func open_locker() -> void:
	_push(_locker)


func open_book() -> void:
	_push(_book)


func open_settings() -> void:
	_push(_settings)


func open_controls() -> void:
	_push(_controls)


func _push(s: UiScreen) -> void:
	if s in _stack:
		return
	if not _stack.is_empty():
		_stack[-1].covered(true)
	_stack.append(s)
	if s == _pick or s == _end or s == _idol or s == _hatch:
		_deaf_until = Time.get_ticks_msec() + GUARD_MSEC
	s.visible = true
	if not s is UiShow:  # those bring their own way in
		s.modulate.a = 0.0
		create_tween().tween_property(s, "modulate:a", 1.0, 0.12)
	s.opened()
	_sync()
	UiKit.focus(s.first)


func _pop(s: UiScreen) -> void:
	if s not in _stack:
		return
	var was_top := _stack[-1] == s
	_stack.erase(s)
	s.closed()
	if was_top and not _stack.is_empty():
		_stack[-1].covered(false)
	_sync()


func _close_all() -> void:
	for s in _stack:
		s.closed()
	_stack.clear()
	_sync()


## Pausing, the mouse pointer and the muffled sound all follow from what is open.
func _sync() -> void:
	var pause := _stack.any(func(s: UiScreen) -> bool: return s.pauses)
	if pause != get_tree().paused:
		get_tree().paused = pause
		# the World muffles the music at 1 air, so unpausing must not undo that
		var dull := _stack.any(func(s: UiScreen) -> bool: return s.pauses and s.muffles)
		Sfx.muffle(dull or (Game.run != null and Game.run.hp <= 1))
	var playing := _stack.is_empty() and _in_run
	_reticle.visible = playing
	_notices.visible = playing
	_hud.visible = _in_run and not _stack.any(func(s: UiScreen) -> bool: return s.hides_hud)
	if not playing:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:  # don't let the pointer wander to another monitor mid-fight
		Input.mouse_mode = Input.MOUSE_MODE_CONFINED_HIDDEN if Game.settings.fullscreen else Input.MOUSE_MODE_HIDDEN


func _process(_dt: float) -> void:
	if is_instance_valid(_world) and is_instance_valid(_world.player):
		_reticle.track(_world.player)


# ------------------------------------------------------------------ input
func _input(event: InputEvent) -> void:
	_note_device(event)
	if _wiping or Time.get_ticks_msec() < _deaf_until:
		if not _stack.is_empty() and not event is InputEventMouseMotion:
			get_viewport().set_input_as_handled()
		return
	var esc := event.is_action_pressed(&"pause")
	if _stack.is_empty():
		if esc and _in_run and Game.run and Game.run.hp > 0:
			get_viewport().set_input_as_handled()
			Sfx.play(&"ui_ok")
			_push(_pause)
		return
	if esc or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_stack[-1].back()
		return
	# let WASD and E work in menus like the arrows and Enter do
	for pair: Array in [[&"move_left", &"ui_left"], [&"move_right", &"ui_right"], [&"move_up", &"ui_up"],
			[&"move_down", &"ui_down"], [&"interact", &"ui_accept"]]:
		if event is InputEventKey and event.is_action(pair[0]) and not event.is_action(pair[1]):
			get_viewport().set_input_as_handled()
			if event.pressed or pair[1] == &"ui_accept":
				var e := InputEventAction.new()
				e.action = pair[1]
				e.pressed = event.pressed
				if not event.is_echo() or pair[1] != &"ui_accept":
					get_viewport().push_input(e)
			return


## Godot's menu actions come without A and B on a gamepad.
func _add_pad_button(action: StringName, button: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.device = -1
	if not InputMap.action_has_event(action, e):
		InputMap.action_add_event(action, e)


func _note_device(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.relative != Vector2.ZERO:
		UiKit.mouse_moved = Time.get_ticks_msec()
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		device = &"pad"
	elif event is InputEventMouseButton or (event is InputEventMouseMotion and event.relative.length() > 2.0):
		device = &"mouse"
	elif event is InputEventKey and (device == &"pad" or event.physical_keycode in [KEY_J, KEY_K]):
		device = &"keys"


## Pause when the player tabs away mid-fight. Skipped for automated runs, which have no focus.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and OS.get_cmdline_user_args().is_empty():
		if is_node_ready() and _stack.is_empty() and _in_run and not _wiping and Game.run and Game.run.hp > 0:
			_push(_pause)


# ------------------------------------------------------------------ wipe
func _iris(opening: bool) -> void:
	var view := _wipe.get_viewport_rect().size
	var at := player_on_screen().clamp(Vector2.ZERO, view)
	var far := maxf(at.x, view.x - at.x)
	far = Vector2(far, maxf(at.y, view.y - at.y)).length() + 6.0
	var m: ShaderMaterial = _wipe.material
	m.set_shader_parameter("center", at)
	m.set_shader_parameter("size", view)
	_wiping = true
	_wipe.visible = true
	var from := 0.0 if opening else far
	m.set_shader_parameter("radius", from)
	var t := create_tween()
	t.tween_method(func(r: float) -> void: m.set_shader_parameter("radius", r), from, far - from, WIPE_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN if opening else Tween.EASE_OUT)
	await t.finished
	_wiping = false
	_wipe.visible = not opening
