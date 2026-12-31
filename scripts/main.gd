extends Node
## Runs the game: title, lobby, rooms, rewards, bosses, endings.

signal room_entered
signal run_over(won: bool)

const BOSS_MUSIC := {&"sleeper": &"sleeper", &"countess": &"countess", &"lantern": &"lantern", &"starfish": &"starfish", &"barreleye": &"barreleye", &"isopod": &"isopod"}  ## the others share one

var world := World.new()
var ui := UI.new()
var choose: Callable  ## dev bot: picks charms instead of the menu
var drop: Drop  ## the way down between two depths
var bargain: Callable  ## dev bot: answers the idol
var _busy := false  ## a room change is under way
var _run_id := 0  ## lets coroutines notice that the run they belong to is over


func _ready() -> void:
	randomize()
	add_child(world)
	add_child(ui)
	ui.to_base.connect(_to_base)
	ui.to_title.connect(_to_title)
	ui.abandon_run.connect(_abandon)
	world.cleared.connect(_on_cleared)
	world.door_entered.connect(_on_door)
	world.player_died.connect(_on_died)
	world.chest_opened.connect(_on_chest)
	world.prompt.connect(ui.tip)
	world.goal_changed.connect(ui.objective)
	world.idol_touched.connect(_on_idol)
	world.lobby_used.connect(_on_lobby_used)
	if Dev.wanted():
		add_child(Dev.new(self))
	else:
		_to_title()


func _to_title() -> void:
	_run_id += 1
	if is_instance_valid(drop):
		drop.queue_free()
	_busy = false
	world.leave()
	ui.show_hud(false)
	ui.boss_bar(null)
	ui.tip("")
	Sfx.music(&"title")
	Sfx.ambience(&"")
	ui.show_title()


## Every run starts in the lobby and leads back to it.
func _to_base() -> void:
	_run_id += 1
	await _go_to_room(func() -> void:
		if is_instance_valid(drop):
			drop.queue_free()
		Game.idle_run())


func _start_run() -> void:
	_run_id += 1
	await _go_to_room(Game.new_run)


## Wipes to the room Game.run points at. `swap` puts another run there once the old room is out of sight.
func _go_to_room(swap := Callable()) -> void:
	var id := _run_id
	_busy = true
	await ui.wipe_out()
	if id != _run_id:
		return
	if swap.is_valid():
		swap.call()
	if Game.run.room == 0 and Game.run.depth > 0 and Game.run.depth != Game.BASE:
		await _sink_to(Game.run.depth)
		if id != _run_id:
			return
	if Game.run.room == 0 and Game.run.depth != Game.BASE:
		await ui.depth_card(Game.run.depth)
		if id != _run_id:
			return
	enter_room()
	await ui.wipe_in()
	if id == _run_id and Game.run.kind() == &"boss":
		if Game.run.depth != Game.CITY:
			Sfx.play(&"roar")
		var who: Dictionary = Game.BOSSES[Game.run.boss_kind()]
		await ui.boss_card(who.card, who.name, who.line)
	if id == _run_id:
		_busy = false


## The bonus stage on the way down. Starts and ends behind a shut wipe.
func _sink_to(depth: int) -> void:
	var id := _run_id
	world.leave()
	ui.tip("")
	ui.boss_bar(null)
	ui.show_hud(true)
	drop = Drop.new()
	add_child(drop)
	if choose.is_valid():  # an automatic run
		drop.brain = drop.autopilot
	ui.wipe_in()
	await drop.play(depth - 1)
	if id != _run_id:
		return
	await ui.wipe_out()
	drop.queue_free()


func enter_room() -> void:
	var run := Game.run
	ui.tip("")
	ui.boss_bar(null)
	world.start_room(run)
	ui.bind(world)
	ui.show_hud(true)
	room_entered.emit()
	var theme := StringName(Game.THEMES[run.depth])
	Sfx.ambience(theme if run.depth != Game.BASE else &"wreck")
	Sfx.intensity(run.depth != Game.CITY)  # the Sleeper turns it up itself, when it wakes
	if run.kind() == &"boss":
		Sfx.music(BOSS_MUSIC.get(run.boss_kind(), &"boss"))
		ui.boss_bar(world.boss)
	elif run.kind() in [&"rest", &"lobby"]:
		Sfx.music(&"shop")
	else:
		Sfx.music(theme)
	if run.level() == 0 and not Game.meta.tutorial_done:
		var t := Tutorial.new()
		world.player.add_child(t)
		t.tip.connect(ui.tip)
		t.finished.connect(func() -> void:
			Game.meta.tutorial_done = true
			Game.save())
		t.start(world)


func _on_cleared() -> void:
	var run := Game.run
	Sfx.intensity(false)
	if run.reward == &"elite":
		run.brass += 2
	if run.kind() != &"boss":
		world.later(0.5, world.pay_reward.bind(run.reward))
		return
	ui.boss_bar(null)
	Sfx.stop_music(1.5)
	if Game.locker_level(&"medic"):
		world.drop(&"air", world.player.global_position, 2)
	if run.depth == Game.CITY:
		run.brass += 60
		Game.meta.sleeper_wins += 1
		if not Game.owns_anchor(&"star"):
			Game.meta.anchors.append("star")
		Game.bank()
		world.over = true
		world.later(3.4, _win.bind(&"won"))
	elif run.boss_kind() == &"undertow":  # the run is won; what happens after this is up to them
		run.won_at = run.time
		Game.bank()
		world.later(2.6, func() -> void:
			world.open_doors()
			ui.banner("The way up is open", "So is the way down"))
	else:
		world.later(1.4, world.pay_reward.bind(&"boss"))


func _on_chest(luck: float) -> void:
	var id := _run_id
	var options := Charms.roll(Game.run.charms, 3, luck)
	if not options.is_empty():
		var pick: StringName = choose.call(options) if choose.is_valid() else await ui.pick_charm(options, luck)
		if id != _run_id:
			return
		if pick != &"":
			Game.add_charm(pick)
			Sfx.play(&"charm")
			var p := world.player.global_position
			world.fx.text(p + Vector2(0, -24), Charms.LIST[pick].name, Art.GOLD, 10, 1.4)
			world.fx.ring(p, 34.0, Art.GOLD, 0.4)
	world.open_doors()


## A free charm now, a curse on the next two rooms.
func _on_idol(idol: Idol) -> void:
	var id := _run_id
	var took: bool = bargain.call() if bargain.is_valid() else await ui.offer_idol(idol.charm, idol.curse)
	if id != _run_id or not is_instance_valid(idol):
		return
	idol.answer(took)


func _on_lobby_used(what: StringName) -> void:
	if _busy:
		return
	Sfx.play(&"chest" if what == &"locker" else &"ui_ok")
	if what == &"locker":
		ui.open_locker()
	else:
		ui.open_book()


func _on_door(reward: StringName) -> void:
	if _busy:
		return
	if reward == Lobby.HATCH:
		_start_run()
		return
	var run := Game.run
	if reward == &"surface":
		world.over = true
		world.later(0.3, _win)
		return
	if reward == &"deeper":
		Game.bank()  # quitting further down doesn't undo any of it
		run.hp = run.max_hp
		run.curse = &""
	run.room += 1
	if run.room >= Game.ROOMS[run.depth]:
		run.room = 0
		run.depth += 1
	run.reward = reward
	_go_to_room()


func _on_died() -> void:
	ui.boss_bar(null)
	Sfx.music(&"defeat")
	var won := Game.run.won_at > 0.0  # losing further down doesn't undo the Undertow
	ui.show_end(won, Game.end_run(won), &"lost" if won else &"")
	run_over.emit(won)


func _win(deep := &"") -> void:
	Sfx.music(&"victory")
	ui.show_end(true, Game.end_run(true), deep)
	run_over.emit(true)


func _abandon() -> void:
	if Game.run and (is_instance_valid(drop) or world.player):  # leaving mid-drop keeps the brass too
		Game.end_run(Game.run.won_at > 0.0)
	world.over = true  # nothing more happens to it while the wipe shuts
	_to_base()
