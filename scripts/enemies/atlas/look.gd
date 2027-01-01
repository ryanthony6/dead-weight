class_name AtlasLook
extends RefCounted
## What can be seen of Atlas besides his head and arms: his body, the rim of the dome across his neck, three discs that show how much
## of the load is off him, and how he sits in the end. Works in room coordinates.

const BEHIND := 20.0  ## sorted this far north of the wall's foot, so his hands are in front of the rim
const LEAN := 14.0  ## how far his head goes aside once the dome lies on one shoulder

var boss: Atlas
var world: World
var stand := Node2D.new()  ## behind everyone, at the foot of the wall
var body: Sprite2D
var beam: Sprite2D
var discs := Node2D.new()
var shift := 0.0  ## how far he has walked from the middle, at the very end
var gone_up := 0.0  ## 0..1, the rim lifted out of sight onto the columns
var press := 0.0  ## how far it has sunk
var tilt := 0.0
var _age := 0.0
var _flare := 0.0


func setup(b: Atlas) -> void:
	boss = b
	world = b.world
	stand.position = Vector2(0, b.top().y - BEHIND)
	world._actors.add_child(stand)
	beam = Art.sprite("atlas_dome", 1)
	beam.vframes = 3
	stand.add_child(beam)
	body = Art.sprite("atlas_body", 2, true)
	stand.add_child(body)
	discs.material = Art.unlit()
	discs.draw.connect(_draw_discs)
	stand.add_child(discs)
	tick(0.0)


func remove() -> void:
	stand.queue_free()


func flare() -> void:
	_flare = 1.0


## How far the weight has pushed him down, for his arms and head.
func strain() -> Vector2:
	return Vector2(shift, roundf(press))


func tick(dt: float) -> void:
	_age += dt
	_flare = move_toward(_flare, 0.0, dt * 2.0)
	var held := boss.columns.standing() if boss.columns else 0
	var want := -2.0 * held + (5.0 if boss.one_armed() else 0.0)
	press = lerpf(press, want, 1.0 - exp(-6.0 * dt))
	var lean := 0.0
	if boss.phase == 3 and not boss.lies() and boss.dying < 0.0:
		lean = 0.016
	elif boss.one_armed():
		lean = -0.01 * boss.busy_side()
	tilt = lerpf(tilt, lean, 1.0 - exp(-5.0 * dt))
	var mid := boss.top().x
	var breath := roundf(sin(_age * 1.4))
	body.position = Vector2(mid + shift, BEHIND + 10.0 + press * 0.5 + breath * 0.5).round()
	body.frame = 1 if boss.lies() else 0
	beam.frame = boss.phase - 1 if not boss.changing() else beam.frame
	var up := -8.0 if boss.lies() else 0.0
	beam.position = Vector2(mid, BEHIND - 23.0 + press + up - 40.0 * gone_up).round()
	beam.rotation = tilt
	discs.queue_redraw()


func paint(flash: float) -> void:
	(body.material as ShaderMaterial).set_shader_parameter("flash", flash * 0.6)


func _draw_discs() -> void:
	if boss.dying > 2.0:
		return
	var mid := Vector2(boss.top().x, BEHIND + 67.0)
	discs.draw_rect(Rect2(mid + Vector2(-31, -7), Vector2(62, 14)), Color(Art.INK))
	discs.draw_rect(Rect2(mid + Vector2(-30, -6), Vector2(60, 12)), Color("dde9e6"))
	discs.draw_rect(Rect2(mid + Vector2(-30, 3), Vector2(60, 3)), Color("8fb0bf"))
	var held := 3 if boss.lies() else boss.columns.standing()
	for i in 3:
		var at := mid + Vector2((i - 1) * 19.0, -1)
		var lit := i < held
		if lit:
			var r := 14.0 + 8.0 * _flare + sin(_age * 5.0)
			discs.draw_texture_rect(Art.tex("glow"), Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(Art.GOLD, 0.6))
		discs.draw_circle(at, 5.5, Art.INK)
		discs.draw_circle(at, 4.5, Color("fdeea0") if lit else Color("6a4524"))
		discs.draw_circle(at - Vector2(1, 1), 2.0, Color.WHITE if lit else Color("9c6a30"))
