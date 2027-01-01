class_name UiHud
extends Control
## In-run display. Polls Game.run every frame, so nothing has to tell it about changes.

const AIR := Vector2(12, 12)
const COIN := Vector2(10, 10)
const CHARM := Vector2(20, 20)
const WHALE := Vector2(20, 14)
const PHASES := {&"sleeper": [0.65, 0.3], &"countess": [0.6, 0.25], &"lantern": [0.65, 0.3], &"starfish": [0.6, 0.28], &"barreleye": [0.62, 0.3], &"isopod": [0.64, 0.3], &"shipworm": [0.64, 0.32], &"merman": [0.6, 0.25], &"kings": [0.62, 0.28], &"atlas": [0.65, 0.3], &"poseidon": [0.65, 0.3]}  # by enemy kind; other bosses have no marks on the bar
const DIAL := Vector2(16, 16)
const SKILLS := [&"roll", &"zip", &"whale"]  # frames of skills.png
const WEAK_HOLD := 1.0  ## how long a new weakness hangs over the diver
const WEAK_FLY := 0.35  ## then it flies to its place under the air
const OBJECTIVES := [&"bells", &"salvage", &"crossing"]  # frames 6 to 8 of rewards.png

var ui: UI
var boss: Node
var _boss_name := ""
var _boss_lag := 1.0
var _boss_in := 0.0
var _boss_marks: Array[float] = []  # shares of health where a phase ends

var _goal := ""
var _goal_part := -1.0
var _goal_in := 0.0  # 0 hidden, 1 shown
var _goal_on := false
var _breach := 0.0  # the meter as drawn, chasing the real one
var _was_ready := false
var _curse := &""
var denied := 0.0
var _waits := {&"roll": 0.0, &"zip": 0.0, &"whale": 0.0}  # as of the last frame
var _weak := &""
var _weak_t := 0.0

var _hp := 0
var _shield := 0
var _pearls := 0
var _brass := 0
var _charms := {}
var _pops := {}  # what popped -> time left
var _hurt := 0.0
var _t := 0.0
var _edge: ColorRect


func _ready() -> void:
	UiKit.full_rect(self)
	mouse_filter = MOUSE_FILTER_IGNORE
	_edge = ColorRect.new()
	_edge.mouse_filter = MOUSE_FILTER_IGNORE
	_edge.show_behind_parent = true
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/ui/edge.gdshader")
	_edge.material = m
	UiKit.full_rect(_edge)
	add_child(_edge)


## Forget old values so a new run doesn't start with everything popping.
func snap() -> void:
	var run: Game.Run = Game.run
	_pops.clear()
	_hurt = 0.0
	if run:
		_hp = run.hp
		_shield = run.shield
		_pearls = run.pearls
		_brass = run.brass
		_charms = run.charms.duplicate()
		_breach = run.breach
		_curse = run.curse
	_weak = &""  # so it takes hold again in the next boss room


func set_boss(b: Node) -> void:
	boss = b
	_boss_in = 0.0
	_boss_lag = 1.0
	if b:
		var n := String(b.title)
		_boss_name = n.left(1).to_upper() + n.substr(1)
		_boss_marks.assign(PHASES.get(b.get("kind"), []))


## The last text stays up while it slides away, so a finished objective doesn't just blink out.
func set_objective(text: String, part: float) -> void:
	if text:
		if text != _goal and _goal_in > 0.0:
			_pops["goal"] = 0.25
		_goal = text
		_goal_part = part
	_goal_on = not text.is_empty()


func bottom() -> float:
	return 57.0 if _goal_in > 0.0 else 36.0


static func rooms_left(n: int) -> String:
	return "last room" if n <= 1 else "%d rooms left" % n


func low_air() -> bool:
	return Game.run != null and Game.run.hp == 1 and visible


func _process(dt: float) -> void:
	var run: Game.Run = Game.run
	if not visible or run == null:
		return
	var frozen := get_tree().paused
	_t += dt
	for k: Variant in _pops.keys():
		_pops[k] -= dt
		if _pops[k] <= 0.0:
			_pops.erase(k)
	_watch(run)
	_watch_skills(run, dt)
	_watch_weakness(run, dt)
	_hurt = maxf(_hurt - dt * 2.5, 0.0)
	_goal_in = move_toward(_goal_in, 1.0 if _goal_on else 0.0, dt * 5.0)
	_breach = move_toward(_breach, run.breach, dt * (0.6 if run.breach > _breach else 2.5))
	var danger := 0.0
	if low_air() and not frozen:
		danger = 0.25 + 0.3 * maxf(sin(_t * 4.5), 0.0)
	_edge.visible = danger > 0.0 or _hurt > 0.0
	_edge.material.set_shader_parameter("amount", maxf(danger, _hurt * 0.65))
	_edge.material.set_shader_parameter("size", size)
	if is_instance_valid(boss):
		_boss_in = minf(_boss_in + dt * 2.0, 1.0)
		_boss_lag = maxf(move_toward(_boss_lag, _boss_part(), dt * 0.35), _boss_part())
	else:
		boss = null
	queue_redraw()


func _watch(run: Game.Run) -> void:
	if run.hp < _hp:
		_hurt = 1.0
		for i in range(run.hp, _hp):
			_pops["air%d" % i] = 0.35
	elif run.hp > _hp:
		for i in range(_hp, run.hp):
			_pops["air%d" % i] = 0.2
	if run.shield < _shield:
		_pops["shield"] = 0.35
	if run.pearls != _pearls:
		_pops["pearls"] = 0.12
	if run.brass != _brass:
		_pops["brass"] = 0.12
	for id: StringName in run.charms:
		if run.charms[id] != _charms.get(id, 0):
			_pops["charm%s" % id] = 0.6
			_charms[id] = run.charms[id]
	if run.curse != _curse:
		_curse = run.curse
		_pops["curse"] = 0.6
	var ready := Breach.can(run)
	if ready and not _was_ready:
		_pops["whale"] = 0.6
	_was_ready = ready
	_hp = run.hp
	_shield = run.shield
	_pearls = run.pearls
	_brass = run.brass


func _watch_skills(run: Game.Run, dt: float) -> void:
	denied = maxf(denied - dt, 0.0)
	var player := ui.player()
	if player == null or ui.busy():
		return
	var now := {&"roll": player.roll_wait(), &"zip": player.zip_wait(), &"whale": run.whale_wait}
	for id: StringName in SKILLS:
		if now[id] <= 0.0 and _waits[id] > 0.0:
			_pops["skill%s" % id] = 0.3
			Sfx.play(&"skill_ready", 0.0, -9.0 if id == &"roll" else -4.0)
	_waits = now
	if Input.is_action_just_pressed(&"dodge") and UiReticle.dodge_move(player).wait > Player.BUFFER:
		denied = 0.25


func _watch_weakness(run: Game.Run, dt: float) -> void:
	if ui.busy():
		return
	if run.weakness != _weak:
		_weak = run.weakness
		_weak_t = 0.0
		if _weak:
			Sfx.play(&"weakness", 0.0)
	_weak_t += dt


func _boss_part() -> float:
	return clampf(boss.hp / maxf(boss.max_hp, 1.0), 0.0, 1.0) if is_instance_valid(boss) else 0.0


func _draw() -> void:
	var run: Game.Run = Game.run
	if run == null:
		return
	if run.depth == Game.BASE:  # nothing to count but the savings
		_backing(Rect2(3, 3, UiKit.text_width(str(Game.meta.brass)) + 22, 16))
		UiKit.draw_icon(self, "brass", 0, COIN, Vector2(7, 6))
		UiKit.text(self, Vector2(20, 6), str(Game.meta.brass))
		return
	var jolt := Vector2(roundf(sin(_hurt * 40.0) * 3.0 * _hurt), 0)
	# dark backing, because the north wall behind this is busy
	var bubbles := run.max_hp + run.shield
	var low := UiKit.text_width("Low air") + 6.0 if run.hp == 1 else 0.0
	_backing(Rect2(3, 3, minf(bubbles, 10) * 13 + 5 + low, 18 + (13 if bubbles > 10 else 0)))
	_draw_air(run, Vector2(6, 6) + jolt)
	_draw_purse(run)
	_draw_place(run)
	_draw_charms(run)
	_draw_whale(run)
	_draw_dials(run)
	_draw_streak(run)
	if _goal_in > 0.0:
		_draw_objective(run)
	if boss:
		_draw_boss()
	if _weak:
		_draw_weakness(run)


func _backing(r: Rect2) -> void:
	draw_rect(r, Color(UiKit.INK, 0.6))


func _draw_air(run: Game.Run, at: Vector2) -> void:
	var per_row := 10
	for i in run.max_hp + run.shield:
		var p := at + Vector2(i % per_row * 13, i / per_row * 13)
		var frame := 2 if i >= run.max_hp else (0 if i < run.hp else 1)
		var pop: float = _pops.get("air%d" % i, 0.0)
		if frame == 0 and (pop > 0.0 or (run.hp == 1 and sin(_t * 9.0) > 0.0)):
			p.y -= 2
		UiKit.draw_icon(self, "hud_air", frame, AIR, p)
		if frame == 1 and pop > 0.0:
			_burst(p + AIR / 2.0, 1.0 - pop / 0.35, UiKit.FOAM)
	if _pops.has("shield"):
		_burst(at + Vector2((run.max_hp + run.shield) * 13 + 6, 6), 1.0 - _pops.shield / 0.35, UiKit.GOLD)
	if run.hp == 1 and sin(_t * 9.0) > -0.3:
		UiKit.text(self, at + Vector2((run.max_hp + run.shield) * 13 + 5, 1), "Low air", UiKit.CORAL)


## A bubble bursting: eight dots flying outward.
func _burst(center: Vector2, t: float, color: Color, from := 4.0) -> void:
	for k in 8:
		var p := center + Vector2.from_angle(k * TAU / 8.0) * (from + t * from * 2.2)
		var s := 2.0 if t < 0.5 else 1.0
		draw_rect(Rect2(p.round(), Vector2(s, s)), Color(color, 1.0 - t * 0.6))


func _draw_purse(run: Game.Run) -> void:
	var y := 23 + (13 if run.max_hp + run.shield > 10 else 0) + (15 if _weak_home() else 0)
	var wide := UiKit.text_width(str(maxi(run.pearls, run.brass)))
	_backing(Rect2(3, y - 2, wide + 22, 26 if run.brass > 0 else 14))
	for entry: Array in [["pearl", "pearls", run.pearls], ["brass", "brass", run.brass]]:
		if entry[0] == "brass" and entry[2] == 0:
			continue
		var up := -2 if _pops.has(entry[1]) else 0
		UiKit.draw_icon(self, entry[0], 0, COIN, Vector2(7, y + up))
		UiKit.text(self, Vector2(20, y + up), str(entry[2]), UiKit.GOLD if up else UiKit.CREAM)
		y += 12
	if run.curse:
		_draw_curse(run, y + 3)


func _weak_home() -> bool:
	return _weak != &"" and _weak_t >= WEAK_HOLD + WEAK_FLY


## Hangs over the diver for a second, then settles under the air for the rest of the fight.
func _draw_weakness(run: Game.Run) -> void:
	var info := UiKit.weakness(_weak)
	if info.is_empty():
		return
	var cell := Vector2(12, 12)
	var slot := Vector2(6, 22 + (13 if run.max_hp + run.shield > 10 else 0))
	if _weak_home():
		var pop := maxf(0.25 - (_weak_t - WEAK_HOLD - WEAK_FLY), 0.0) * 4.0
		var plate := Rect2(3, slot.y - 1, UiKit.text_width(info.name) + 23, 14)
		_backing(plate)
		draw_rect(plate, Color(UiKit.CREAM, pop))
		draw_rect(Rect2(plate.position, Vector2(1, plate.size.y)), UiKit.CORAL)
		UiKit.draw_icon(self, "weaknesses", info.frame, cell, slot)
		UiKit.text(self, slot + Vector2(15, 1), info.name, UiKit.CORAL)
		return
	var wide := UiKit.text_width(info.name, 20) + 30.0
	var over := ui.player_on_screen() - Vector2(wide / 2.0, 62)
	over = over.clamp(Vector2(4, 40), Vector2(size.x - wide - 4, size.y - 70))
	var fly := ease(clampf((_weak_t - WEAK_HOLD) / WEAK_FLY, 0.0, 1.0), 2.0)
	var into := clampf(_weak_t / 0.18, 0.0, 1.0)
	var at := over.lerp(slot, fly) + Vector2(sin(_t * 80.0) * 3.0 * maxf(1.0 - _weak_t * 4.0, 0.0), (1.0 - into) * -14.0)
	draw_arc(ui.player_on_screen(), 10.0 + 60.0 * (1.0 - into), 0.0, TAU, 32, Color(UiKit.CORAL, 0.8 * float(into < 1.0)), 2.0)
	UiKit.draw_icon(self, "weaknesses", info.frame, cell, at, 2.0 if fly < 0.6 else 1.0, Color(1, 1, 1, into))
	if fly < 0.3:
		UiKit.text(self, at + Vector2(29, 2), info.name, Color(UiKit.CORAL, into), 20)


func _draw_curse(run: Game.Run, y: float) -> void:
	var s := rooms_left(run.curse_rooms)
	var up := roundf(absf(sin(_pops.get("curse", 0.0) * 10.0)) * 4.0)
	var plate := Rect2(3, y - 1, UiKit.text_width(s) + 23, 14)
	_backing(plate)
	draw_rect(Rect2(plate.position, Vector2(1, plate.size.y)), UiKit.CORAL)
	UiKit.draw_icon(self, "curses", UiKit.CURSES.keys().find(run.curse), Vector2(12, 12), Vector2(6, y - up))
	UiKit.text(self, Vector2(21, y + 1 - up), s, UiKit.CORAL)


func _draw_place(run: Game.Run) -> void:
	var right := size.x - 7.0
	var last := UiKit.rooms_in(run.depth) - 1
	var wide := maxf(UiKit.text_width(UiKit.depth_name(run.depth)), last * 10.0 + 12.0)
	_backing(Rect2(right - wide - 4, 3, wide + 8, 27))
	UiKit.text(self, Vector2(right, 5), UiKit.depth_name(run.depth), UiKit.CREAM, 10, UiKit.RIGHT)
	var here := UiKit.room_in(run.depth, run.room)
	var x := right - last * 10.0 - 8.0
	for i in last + 1:
		var c := Vector2(x + i * 10.0 + 3.0, 23)
		var tint := UiKit.GOLD if i < here else (UiKit.CREAM if i == here else UiKit.STEEL)
		if UiKit.has_boss(run.depth, i):  # bosses are red diamonds
			tint = UiKit.CORAL if i >= here else UiKit.GOLD
			for d in range(-4, 5):
				var h := 4 - absi(d)
				draw_rect(Rect2(c.x + d, c.y - h - 1, 1, h * 2 + 3), UiKit.CREAM if i == here else UiKit.INK)
			for d in range(-3, 4):
				var h := 3 - absi(d)
				draw_rect(Rect2(c.x + d, c.y - h, 1, h * 2 + 1), tint)
		else:
			var r := 3.0 if i == here else 2.0
			draw_rect(Rect2(c - Vector2(r, r) - Vector2.ONE, Vector2(r, r) * 2 + Vector2.ONE * 3), UiKit.INK)
			draw_rect(Rect2(c - Vector2(r, r), Vector2(r, r) * 2 + Vector2.ONE), tint)
			if i > here:
				draw_rect(Rect2(c - Vector2(r - 1, r - 1), Vector2(r - 1, r - 1) * 2 + Vector2.ONE), UiKit.DEEP)


## In a boss room the bar has the bottom centre, so the charms keep to the left of it.
func _charms_per_row() -> int:
	var crowns := 26.0 if boss is Kings else 0.0
	return maxi(int(((_boss_bar().position.x - crowns if boss else size.x - 122.0) - 7.0) / 22.0), 1)


## Lowest line tips may reach down to: above the charm rows and the boss's name.
func floor_line() -> float:
	var rows := ceili(Game.run.charms.size() / float(_charms_per_row())) if Game.run else 0
	return size.y - 38.0 - maxi(rows - 1, 0) * 22.0


func _draw_charms(run: Game.Run) -> void:
	var per_row := _charms_per_row()
	var i := 0
	for id: StringName in run.charms:
		var p := Vector2(5 + i % per_row * 22, size.y - 25 - i / per_row * 22)
		var pop: float = _pops.get("charm%s" % id, 0.0)
		if pop > 0.0:
			p.y -= roundf(absf(sin(pop * 10.0)) * 6.0)
		var tone := Color(1, 1, 1, 0.4) if boss and i >= per_row and pop <= 0.0 else Color.WHITE  # don't hide the floor
		UiKit.draw_icon(self, "charms", Charms.index(id), CHARM, p, 1.0, tone)
		if run.charms[id] > 1:
			var n := run.stacks(id)  # one less while divided
			UiKit.text(self, p + Vector2(22, 11), str(n), Color(UiKit.CREAM if n == run.charms[id] else UiKit.CORAL, tone.a), 10, UiKit.RIGHT)
		i += 1


## The whale meter: an outline that fills from the tail. Full, it bobs, glows and names its key.
func _draw_whale(run: Game.Run) -> void:
	var big := WHALE * 2.0
	var at := Vector2(size.x - big.x - 6.0, size.y - big.y - 5.0)
	var ready := Breach.can(run)
	var wave := sin(_t * 5.0)
	if ready:
		at.y -= roundf(1.0 + wave * 2.0)
		for r: float in [24.0, 18.0]:
			draw_circle(at + big / 2.0, r + wave, Color(UiKit.FOAM, 0.1))
	var his := _whale_taken()
	UiKit.draw_icon(self, "whale_icon", 2 if his else 0, WHALE, at, 2.0)  # his colour, until the diver's has filled it up again
	var fill := ceilf(WHALE.x * _breach)
	if fill > 0.0:
		var tint := Color.WHITE if ready else Color(0.72, 0.86, 0.92)
		draw_texture_rect_region(UiKit.tex("whale_icon"), Rect2(at, Vector2(fill, WHALE.y) * 2.0),
			Rect2(WHALE.x, 0, fill, WHALE.y), tint)
	if _pops.has("whale"):
		_burst(at + big / 2.0, 1.0 - _pops.whale / 0.6, UiKit.FOAM, 14.0)
	if ready and run.kind() != &"rest":  # in the shop that key buys
		var key: String = UiNotices.KEYS[ui.device].special
		var w := UiKit.text_width(key) + 7.0
		var cap := Rect2(size.x - w - 7.0, size.y - 53.0, w, 14)
		draw_rect(cap.grow(1), UiKit.INK)
		draw_rect(cap, UiKit.NAVY if wave < 0.4 else UiKit.BLUE)
		draw_rect(Rect2(cap.position + Vector2(0, 13), Vector2(w, 1)), UiKit.GOLD)
		UiKit.text(self, cap.position + Vector2(4, 2), key, UiKit.GOLD, 10, UiKit.LEFT, false)
	if his:
		var words := "Call her back" if ready else "His"
		var right := size.x - 7.0 - (UiKit.text_width(UiNotices.KEYS[ui.device].special) + 13.0 if ready else 0.0)
		UiKit.text(self, Vector2(right, size.y - 51.0), words, (UiKit.GOLD if wave > -0.4 else UiKit.CREAM) if ready else UiKit.CORAL, 10, UiKit.RIGHT)


func _whale_taken() -> bool:
	return boss is Boss and (boss as Boss).holds_whale()


## One dial per move, left of the whale: dark while it waits, filling up from the bottom.
func _draw_dials(run: Game.Run) -> void:
	var player := ui.player()
	if player == null:
		return
	var dodge: StringName = UiReticle.dodge_move(player).name
	var gaps := [player.roll_gap(), player.zip_gap(), Breach.WAIT]
	var waits := [player.roll_wait(), player.zip_wait(), run.whale_wait]
	for i in SKILLS.size():
		var wait: float = waits[i]
		var next: bool = SKILLS[i] == dodge
		var pop: float = _pops.get("skill%s" % SKILLS[i], 0.0) / 0.3
		var at := Vector2(size.x - 114.0 + i * 21.0, size.y - 23.0 - roundf(pop * 3.0))
		if next and denied > 0.0:
			at.x += roundf(sin(denied * 60.0) * 2.0)
		var box := Rect2(at, DIAL)
		draw_rect(box.grow(2), UiKit.INK)
		draw_rect(box.grow(1), (UiKit.CORAL if denied > 0.0 else UiKit.GOLD) if next else UiKit.NAVY)
		draw_rect(box, UiKit.DEEP)
		var part := clampf(1.0 - wait / gaps[i], 0.0, 1.0) if wait > 0.0 else 1.0
		var ready := wait <= 0.0 and (i != 2 or Breach.can(run))
		var frame := 3 if i == 2 and _whale_taken() and not ready else i  # she is in his colours too
		UiKit.draw_icon(self, "skills", frame, DIAL, at, 1.0, Color(0.32, 0.36, 0.48))
		var high := roundf(DIAL.y * part)
		var tint := Color.WHITE if ready else Color(0.66, 0.72, 0.82)
		draw_texture_rect_region(UiKit.tex("skills"), Rect2(at + Vector2(0, DIAL.y - high), Vector2(DIAL.x, high)),
			Rect2(DIAL.x * frame, DIAL.y - high, DIAL.x, high), tint)
		if wait > 1.0:
			UiKit.text(self, at + Vector2(8, 3), str(ceili(wait)), UiKit.CREAM, 10, UiKit.CENTER)
		if pop > 0.0:
			draw_rect(box, Color(UiKit.CREAM, pop * 0.7))
			draw_rect(box.grow(2.0 + (1.0 - pop) * 5.0), Color(UiKit.CREAM, pop), false, 1.0)


func _draw_objective(run: Game.Run) -> void:
	var right := size.x - 7.0 + roundf((1.0 - _goal_in) * 40.0)
	var a := _goal_in
	var up := 2.0 if _pops.has("goal") else 0.0
	var w := UiKit.text_width(_goal)
	var icon := OBJECTIVES.find(run.objective)
	var plate := Rect2(right - w - 5, 32, w + 9, 21 if _goal_part >= 0.0 else 15)
	if icon >= 0:
		plate = plate.grow_individual(17, 0, 0, 0)
	draw_rect(plate, Color(UiKit.INK, 0.7 * a))
	draw_rect(Rect2(plate.end.x - 1, plate.position.y, 1, plate.size.y), Color(UiKit.GOLD, a))
	if icon >= 0:
		UiKit.draw_icon(self, "rewards", 6 + icon, Vector2(16, 16), plate.position + Vector2(1, 0), 1.0, Color(1, 1, 1, a))
	UiKit.text(self, Vector2(right, 34 - up), _goal, Color(UiKit.GOLD if up else UiKit.CREAM, a), 10, UiKit.RIGHT)
	if _goal_part < 0.0:
		return
	var hurry := _goal_part < 0.35
	var bar := Rect2(right - w, 47, w, 3)
	draw_rect(bar.grow(1), Color(UiKit.INK, a))
	var tint := UiKit.GOLD if not hurry else (UiKit.CORAL if sin(_t * 14.0) > 0.0 else UiKit.CREAM)
	draw_rect(Rect2(bar.position, Vector2(roundf(w * clampf(_goal_part, 0.0, 1.0)), 3)), Color(tint, a))


func _draw_streak(run: Game.Run) -> void:
	if run.streak <= 0:
		return
	# sits above the whale, which keeps the corner
	var at := Vector2(size.x - 7.0, size.y - 79.0)
	UiKit.text(self, at, "Heave x%d" % run.streak, UiKit.GOLD, 10, UiKit.RIGHT)
	for i in 5:
		var r := Rect2(at.x - 44 + i * 9, at.y + 14, 7, 4)
		draw_rect(r.grow(1), UiKit.INK)
		draw_rect(r, UiKit.GOLD if i < run.streak else UiKit.NAVY)


## Bottom centre: at the top it would sit on the boss itself.
func _boss_bar() -> Rect2:
	var w := clampf(size.x - 296.0, 170.0, 280.0)
	return Rect2(roundf((size.x - w) / 2.0), size.y - 14.0, w, 6)


func _draw_boss() -> void:
	var bar := _boss_bar()
	var pips := _boss_marks.size() + 1 if _boss_marks else 0
	var wide := UiKit.text_width(_boss_name) + 12.0 + pips * 10.0
	var plate := Rect2(roundf((size.x - wide) / 2.0), bar.position.y - 16.0, wide, 13)
	_backing(plate)
	UiKit.text(self, plate.position + Vector2(6, 2), _boss_name, UiKit.CREAM)
	draw_rect(bar.grow(2), UiKit.INK)
	draw_rect(bar.grow(1), UiKit.SAND)
	draw_rect(bar, UiKit.DEEP)
	var full := bar.size.x * ease(_boss_in, 0.4)
	draw_rect(Rect2(bar.position, Vector2(roundf(full * _boss_lag), 6)), UiKit.CREAM)
	var part := _boss_part()
	var now := roundf(full * part)
	draw_rect(Rect2(bar.position, Vector2(now, 6)), UiKit.RED)
	draw_rect(Rect2(bar.position, Vector2(now, 2)), UiKit.CORAL)
	for m in _boss_marks:  # where the next phase begins
		var x := bar.position.x + roundf(bar.size.x * m)
		draw_rect(Rect2(x - 2, bar.position.y - 3, 4, 12), UiKit.INK)
		draw_rect(Rect2(x - 1, bar.position.y - 2, 2, 10), UiKit.GOLD if part > m else UiKit.STEEL)
	for i in pips:  # one seal per phase, broken from the left as they pass
		var broken := i < _boss_marks.size() and part <= _boss_marks[i]
		var c := plate.position + Vector2(wide - pips * 10.0 + i * 10.0, 6)
		for d in range(-3, 4):
			var h := 3 - absi(d)
			draw_rect(Rect2(c.x + d, c.y - h, 1, h * 2 + 1), UiKit.STEEL if broken else UiKit.LIME)
	if boss is Kings:
		_draw_poise(bar, (boss as Kings).poise_marks())


## One small crown at each end of the bar, the elder's on the left: it empties with his poise, goes grey while he lies on the floor
## and turns into the shared one while nothing can hurt him.
func _draw_poise(bar: Rect2, marks: Array) -> void:
	var cell := Vector2(24, 24)
	for i in 2:
		var at := Vector2(bar.position.x - 26.0 if i == 0 else bar.end.x + 2.0, bar.position.y - 14.0)
		var frame: int = 2 if marks[i][1] else i
		UiKit.draw_icon(self, "king_crowns", frame, cell, at, 1.0, Color(0.3, 0.33, 0.42))
		var high := 0.0 if marks[i][2] else ceilf(11.0 * marks[i][0])
		draw_texture_rect_region(UiKit.tex("king_crowns"), Rect2(at + Vector2(0, 20.0 - high), Vector2(24, high)), Rect2(cell.x * frame, 20.0 - high, 24, high))
		if marks[i][2] and sin(_t * 12.0) > 0.0:
			UiKit.text(self, at + Vector2(12, 0), "Down", UiKit.CORAL, 10, UiKit.CENTER)
