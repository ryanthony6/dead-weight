class_name UiDepthCard
extends UiShow
## Arriving at a new depth: the shaft rushes past, the anchor drops in, and the name lands under it.

const LINES := ["Your ship. Mostly.", "Pretty. All of it stings.", "Bring your own light.", "Something else brought one too.", "", "", "They never lost it. You did.", "He heard you coming."]
## Per depth: tint over the shaft, colour of the name's shadow.
const LOOKS := [[Color("4e3135"), Color("a8432e")], [Color("2b8a83"), Color("c92f45")], [Color("2f2131"), Color("80459a")], [Color("0c1a2e"), Color("3f6f8f")], [], [], [Color("2f6f9a"), Color("c08a2c")], [Color("122a5c"), Color("c08a2c")]]
const SHAFT := Vector2(480, 270)
const LAND := 0.5  ## when the anchor hits

var _depth := 0
var _landed := false


func _ready() -> void:
	length = 2.7
	leave = 0.35
	texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR


func setup(depth: int) -> void:
	_depth = depth


func opened() -> void:
	super()
	_landed = false


func _process(dt: float) -> void:
	super(dt)
	modulate.a = 1.0 - _part(length - leave, leave)
	if _t >= LAND and not _landed:
		_landed = true
		Sfx.play(&"land", 0.0, 2.0, 0.8)


func _draw() -> void:
	var look: Array = LOOKS[_depth]
	var theme_name: String = Game.THEMES[_depth]
	var sunk := 520.0 * (1.0 - exp(-2.4 * _t)) + _t * 14.0
	_draw_shaft(sunk, look[0], 0.32)
	if _depth == Game.ATLANTIS:
		_draw_city()
	elif _depth == Game.TIDE:
		_draw_king()
	_draw_frame("foreground_" + theme_name)
	for i in 30:  # bubbles going up past us
		var speed := 60.0 + _dice(i) * 160.0
		var p := Vector2(_dice(i, 1) * size.x, size.y - fposmod(_dice(i, 2) * size.y + _t * speed + sunk * 0.4, size.y))
		var s := 1.0 + roundf(_dice(i, 3) * 2.0)
		draw_rect(Rect2(p.round(), Vector2(s, s)), Color(UiKit.FOAM, 0.25 + 0.4 * _dice(i, 4)))
	_draw_anchor(look)


## The shaft tiles downward. Past its sides it is mirrored, so wide windows just get more rock.
func _draw_shaft(sunk: float, tint: Color, strength: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiKit.INK)
	var left := roundf((SHAFT.x - size.x) / 2.0)
	var y := -fposmod(roundf(sunk), SHAFT.y)
	while y < size.y:
		draw_texture_rect_region(UiKit.tex("drop_bg"), Rect2(0, y, size.x, SHAFT.y), Rect2(left, 0, size.x, SHAFT.y))
		y += SHAFT.y
	draw_rect(Rect2(Vector2.ZERO, size), Color(tint, strength))


## Its roofs come up at the bottom edge, gold behind them.
func _draw_city() -> void:
	var up := ease(_part(0.2, 1.2), 0.3)
	var mid := roundf(size.x / 2.0)
	draw_texture_rect(UiKit.tex("light"), Rect2(mid - 260, size.y - 130.0 * up, 520, 260), false, Color(1.0, 0.84, 0.5, 0.7 * up))
	for i in 2:
		var y := roundf(size.y - (96.0 if i == 0 else 112.0) * up)
		draw_texture_rect_region(UiKit.tex("far_city"), Rect2(mid - 150, y, 300, 170), Rect2(300 * i, 0, 300, 170), Color(1.0, 0.96, 0.84, 0.75 if i == 0 else 1.0))


## He sits at the bottom of it all, and comes up into the picture as far as his eyes.
func _draw_king() -> void:
	var up := ease(_part(0.2, 1.6), 0.3)
	var mid := roundf(size.x / 2.0)
	var y := roundf(size.y + 60.0 - 92.0 * up)
	draw_texture_rect(UiKit.tex("light"), Rect2(mid - 260, y - 130, 520, 420), false, Color(0.5, 0.8, 1.0, 0.8 * up))
	draw_texture_rect(UiKit.tex("throne"), Rect2(mid - 120, y - 8, 240, 208), false, Color(0.55, 0.68, 0.85))
	UiKit.draw_icon(self, "poseidon_tall", 12, Vector2(152, 150), Vector2(mid - 152, y - 74), 2.0, Color(0.7, 0.8, 0.95))


## Dark growths creep in from the edges as the depth takes shape.
func _draw_frame(sheet: String) -> void:
	var cell := Vector2(96, 96)
	var big := cell * 2.0
	var into := ease(_part(0.25, 0.9), 0.3)
	var low := size.y - big.y + (1.0 - into) * 150.0
	var high := -30.0 - (1.0 - into) * 150.0
	for flip in 2:  # drawn once as it is, then mirrored for the other side
		draw_set_transform(Vector2(size.x if flip else 0.0, 0), 0.0, Vector2(-1 if flip else 1, 1))
		UiKit.draw_icon(self, sheet, 0, cell, Vector2(-24, low + 30.0 + 14.0 * flip), 2.0)
		UiKit.draw_icon(self, sheet, 1 if flip else 2, cell, Vector2(-30, high), 2.0)
	draw_set_transform(Vector2.ZERO)


func _draw_anchor(look: Array) -> void:
	var mid := roundf(size.x / 2.0)
	var rest := roundf(size.y * 0.42)
	var fall := _part(0.0, LAND)
	var y := lerpf(-60.0, rest, fall * fall)
	var hit := _t - LAND
	if hit > 0.0:
		y -= absf(sin(hit * 16.0)) * 7.0 * maxf(1.0 - hit * 3.0, 0.0)
	y = roundf(y)
	_draw_chain(mid, y)
	if hit <= 0.0:
		return
	var ring := _part(LAND, 0.4)
	if ring < 1.0:
		for r: float in [30.0, 20.0]:
			draw_arc(Vector2(mid, y), r + ring * 170.0, 0, TAU, 48, Color(UiKit.CREAM, (1.0 - ring) * 0.7), 2.0)
	var at := Vector2(mid, rest + 6.0)
	var rattle := maxf(1.0 - hit * 4.0, 0.0)
	at += Vector2(sin(_t * 90.0), cos(_t * 75.0)).round() * 3.0 * rattle
	var title := UiKit.depth_name(_depth)
	UiKit.stamp(self, at, title, look[1], 30, UiKit.CENTER)
	var rule := UiKit.text_width(title, 30) * ease(_part(LAND + 0.1, 0.35), 0.3)
	draw_rect(Rect2(mid - roundf(rule / 2.0), rest + 42, rule, 1), UiKit.GOLD)
	var soft := _part(LAND + 0.3, 0.25)
	UiKit.text(self, Vector2(mid, rest + 48), LINES[_depth], Color(UiKit.BONE, soft), 10, UiKit.CENTER)
	var down: int = Game.TIER[_depth]
	var steps := maxi(3, down + 1)  # nobody told you about the fourth
	for i in steps:  # how far down that is
		var c := Vector2(mid + roundf((i - (steps - 1) / 2.0) * 14.0), rest + 68)
		draw_rect(Rect2(c - Vector2(3, 3), Vector2(6, 6)), Color(UiKit.INK, soft))
		draw_rect(Rect2(c - Vector2(2, 2), Vector2(4, 4)), Color(UiKit.GOLD if i <= down else UiKit.STEEL, soft))


## The player's own anchor, hanging down to `y`.
func _draw_chain(mid: float, y: float) -> void:
	var link := y - 40.0
	var k := 0
	while link > -12.0:
		UiKit.draw_icon(self, "chain", k % 2, Vector2(6, 6), Vector2(mid - 6, link - 6), 2.0)
		link -= 9.0
		k += 1
	var kind := Game.ANCHORS.keys().find(Game.run.anchor if Game.run else &"anchor")
	# column 4 of the rotation sheet points straight down
	draw_texture_rect_region(UiKit.tex("anchor_rot"), Rect2(mid - 24, y - 42, 48, 48), Rect2(4 * 24, kind * 24, 24, 24))
