class_name SleeperLook
extends RefCounted
## Everything about the Sleeper that can be seen: head, wings, body, the seal and the light in it.
## Works in room coordinates; the boss itself only marks the spot that can be hurt.

const LIME := Color("acd152")
const EYES := [Vector2(-25, 4), Vector2(25, 4)]  ## from the middle of the head
const CROWN := Vector2(0, -32)
const SEAL := Vector2(0, 11)  ## from the middle of the body
const FEELERS := [Vector2(-196, 11), Vector2(-84, 8), Vector2(88, 9), Vector2(202, 12)]  ## x from the middle, joints

var boss: Sleeper
var world: World
var back := Node2D.new()  ## feelers, behind everything
var window := Control.new()  ## cuts wings, body and head off at the edge of the drop while they rise or sink
var feelers := Node2D.new()
var seal := Node2D.new()
var light := Node2D.new()  ## eyes and rays, bright in the dark
var body: Sprite2D
var wings: Array[Sprite2D] = []

var head_y := 0.0
var _head_to := 0.0
var _body_y := 0.0
var _body_to := 0.0
var _body_speed := 90.0
var _unfold := -1.0  ## 0..1 once the wings open
var _unfold_time := 1.0
var _eyes := 0.0
var _roar := 0.0
var _breath := 0.0
var _pulse := 0.0
var _floored := false
var _cracked := false
var _sink := -1.0
var _sink_time := 2.0
var _age := 0.0
var _here := 0.0  ## fades in on arrival


func setup(b: Sleeper) -> void:
	boss = b
	world = b.world
	b.add_child(back)
	b.move_child(back, 0)
	body = Art.sprite("sleeper_body", 2, true)
	body.visible = false
	window.clip_contents = true
	window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(window)
	b.move_child(window, 1)
	for side in 2:
		var w := Art.sprite("sleeper_wing", 3, true)
		w.flip_h = side == 0
		w.visible = false
		window.add_child(w)
		wings.append(w)
	window.add_child(body)
	b.remove_child(b.sprite)
	window.add_child(b.sprite)
	feelers.draw.connect(_draw_feelers)
	back.add_child(feelers)
	seal.material = Art.unlit()
	seal.draw.connect(_draw_seal)
	b.add_child(seal)
	light.material = Art.unlit(true)
	light.draw.connect(_draw_light)
	b.add_child(light)
	_head_to = b.top() - 4.0
	head_y = _head_to + 26.0


# ---------------------------------------------------------------------- orders
func breathe() -> void:
	_breath = 2.0


func roar(seconds: float) -> void:
	_roar = seconds


func open_eyes(amount: float) -> void:
	_eyes = amount


func pulse() -> void:
	_pulse = 1.0


func drop() -> void:
	_floored = true
	_head_to = boss.top() + 32.0


func lift() -> void:
	_floored = false
	_head_to = boss.top() - (4.0 if boss.phase == 1 else -10.0)  # awake it leans in


func stand(seconds: float) -> void:
	body.visible = true
	_body_y = boss.top() + 210.0
	_body_to = boss.top() + 50.0
	_body_speed = (_body_y - _body_to) / seconds
	_head_to = boss.top() - 24.0


func spread(seconds: float) -> void:
	_unfold = 0.0
	_unfold_time = seconds
	for w in wings:
		w.visible = true


func crack() -> void:
	_cracked = true
	body.frame = 1
	roar(2.4)


func sink(seconds: float) -> void:
	_sink = 0.0
	_sink_time = seconds


# ------------------------------------------------------------------ where things are
func eye() -> Vector2:
	return Vector2(boss.middle(), head_y + EYES[0].y)


func crown() -> Vector2:
	return Vector2(boss.middle(), head_y) + CROWN


func seal_y() -> float:
	return _body_y + SEAL.y


func _bob() -> float:
	var deep := sin((2.0 - _breath) / 2.0 * PI) * 5.0 if _breath > 0.0 else 0.0
	return sin(_age * 1.3) * 1.6 - deep


func _under() -> float:
	return ease(clampf(_sink / _sink_time, 0.0, 1.0), 2.2) * 190.0 if _sink >= 0.0 else 0.0


func tick(dt: float) -> void:
	_age += dt
	_here = move_toward(_here, 1.0, dt * 0.9)
	_roar = maxf(0.0, _roar - dt)
	_breath = maxf(0.0, _breath - dt)
	_pulse = move_toward(_pulse, 0.0, dt * 3.0)
	var fast := 260.0 if _floored else 70.0
	head_y = move_toward(head_y, _head_to, dt * fast)
	if body.visible:
		_body_y = move_toward(_body_y, _body_to, dt * _body_speed)
	if _unfold >= 0.0:
		_unfold = minf(1.0, _unfold + dt / _unfold_time)
	if _sink >= 0.0:
		_sink += dt
	feelers.queue_redraw()
	light.queue_redraw()
	seal.queue_redraw()


func paint(flash: float) -> void:
	var o := -boss.global_position  # children think in room coordinates
	window.position = o + Vector2(boss.middle() - 400.0, -200.0)
	window.size = Vector2(800.0, 200.0 + boss.floor_top() + (26.0 if body.visible else 200.0))
	var inside := Vector2(400.0 - boss.middle(), 200.0)  # from room to frame coordinates
	back.position = o
	light.position = o
	seal.position = o
	var x := boss.middle()
	var shake := Vector2(sin(_age * 70.0) * 2.0, 0) if _cracked and _sink < 0.0 else Vector2.ZERO
	var tone := Color(1, 1, 1, _here * (1.0 - smoothstep(0.75, 1.0, _sink / _sink_time) if _sink >= 0.0 else 1.0))
	var s := boss.sprite
	s.position = inside + Vector2(x, head_y + _bob() + _under()) + shake
	s.scale = Vector2.ONE
	s.modulate = tone
	s.frame = 4 if _floored else (3 if _roar > 0.0 else (2 if _eyes > 0.75 else (1 if _eyes > 0.25 else 0)))
	body.position = inside + Vector2(x, _body_y + _bob() * 0.5 + _under()) + shake
	body.modulate = tone
	(body.material as ShaderMaterial).set_shader_parameter("flash", flash)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var beat := sin(_age * 1.7) * 3.0
		wings[i].position = inside + Vector2(x + side * lerpf(120.0, 146.0, maxf(_unfold, 0.0)), _body_y - 74.0 + beat + _under())
		wings[i].frame = clampi(int(_unfold * 3.0), 0, 2)
		wings[i].modulate = Color(tone.r, tone.g, tone.b, tone.a * clampf(_unfold * 4.0, 0.0, 1.0))


# ---------------------------------------------------------------------- drawing
## Arms of something else entirely, feeling their way up out of the drop. They never leave it.
func _draw_feelers() -> void:
	var sheet := Art.tex("sleeper_tendril")
	var wild := 1.0 + 0.6 * (boss.phase - 1)
	for i in FEELERS.size():
		var at := Vector2(boss.middle() + FEELERS[i].x, boss.floor_top() - 2.0 + _under())
		var heading := -PI / 2.0
		var count := int(FEELERS[i].y)
		for j in count:
			heading += sin(_age * wild + i * 2.1 + j * 0.45) * 0.17
			var frame := mini(int(j * 7.0 / count), 6)
			feelers.draw_texture_rect_region(sheet, Rect2((at - Vector2(10, 10)).round(), Vector2(20, 20)), Art.cell(sheet, frame, 7),
				Color(0.62, 0.62, 0.7, _here))
			at += Vector2.from_angle(heading) * (9.0 - j * 0.35)


func _draw_light() -> void:
	var glow := Art.tex("glow")
	var x := boss.middle()
	if _eyes > 0.6 and _under() < 40.0:
		var hot := 1.0 if boss.gaze and boss.gaze.busy() else 0.45
		for e: Vector2 in EYES:
			var eye_at := Vector2(x, head_y + _bob() + _under()) + e
			var r := 22.0 + 10.0 * hot + sin(_age * 6.0) * 2.0
			light.draw_texture_rect(glow, Rect2(eye_at - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(LIME, 0.35 + 0.45 * hot))
	var at := _seal_at()
	if at == Vector2.INF:
		return
	if _seal_lit() or _pulse > 0.0:
		var r := (24.0 if boss.phase == 2 else 31.0) + 14.0 * _pulse + sin(_age * 6.0) * 2.0
		light.draw_texture_rect(glow, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(LIME, 0.32 + 0.45 * _pulse))
	if _cracked and _sink < 0.6:
		_draw_rays(at)


## The seal itself: on the crown while it sits, in the chest once it stands.
func _draw_seal() -> void:
	var at := _seal_at()
	if at == Vector2.INF or _cracked or (boss.phase == 3 and _seal_lit()):  # the body has it painted on, open
		return
	var sheet := Art.tex("seal")
	seal.draw_texture_rect_region(sheet, Rect2((at - Vector2(16, 16)).round(), Vector2(32, 32)), Art.cell(sheet, 1 if _seal_lit() else 0, 3))


func _seal_at() -> Vector2:
	if boss.phase == 2 and not boss.changing():
		return crown() + Vector2(0, _bob())
	if boss.phase == 3 and body.visible:
		var at := Vector2(boss.middle(), _body_y + _bob() * 0.5 + _under()) + SEAL
		if at.y < boss.floor_top() + 10.0:  # not while it is still below the edge
			return at
	return Vector2.INF


## Lit means now is the time to hit it.
func _seal_lit() -> bool:
	if boss.phase == 2:
		return boss.rift != null and boss.rift.seal_gate() != null
	return not boss.dim()


func _draw_rays(at: Vector2) -> void:
	var grown := clampf(boss.dying / 1.2, 0.0, 1.0)
	for i in 9:
		var a := i * TAU / 9.0 + _age * 0.35 + sin(i * 5.0) * 0.4
		var wide := 0.05 + 0.04 * sin(_age * 3.0 + i)
		var far := (150.0 + 60.0 * sin(i * 2.3)) * grown
		var core := Color(Color("fdeea0"), 0.4 * grown)
		light.draw_polygon(PackedVector2Array([at, at + Vector2.from_angle(a - wide) * far, at + Vector2.from_angle(a + wide) * far]),
			PackedColorArray([core, Color(core, 0.0), Color(core, 0.0)]))
