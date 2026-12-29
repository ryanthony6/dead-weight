class_name UiCountessCard
extends UiBossCard
## She keeps her cloak shut until everyone is looking, then sweeps it open and curtseys.

const OPEN_AT := 0.35
const OPEN_TIME := 0.55
const HEMS := 5


func _dip() -> float:
	return sin(_part(OPEN_AT + 0.35, 0.6) * PI) * 12.0


func _draw() -> void:
	super()
	var shut := 1.0 - ease(_part(OPEN_AT, OPEN_TIME), -2.2)
	if shut <= 0.0 or _t < 0.1:
		return
	var top := 0.0
	var fall := size.y * ease(_part(0.08, 0.2), 0.4)  # it drops like a curtain first
	var half := size.x / 2.0
	var wide := roundf((half + 6.0) * shut)
	for x in range(0, int(wide), 2):
		var u := x / maxf(wide, 1.0)  # 0 at the screen edge, 1 where the halves meet
		var fold := 0.5 + 0.5 * cos(u * HEMS * TAU)
		var web := absf(sin(u * HEMS * PI))
		var hem := roundf(fall - web * 26.0 - (1.0 - shut) * size.y * 0.45 * u)
		var tone: Color = UiKit.BLACK.lerp(UiKit.BLOOD, 0.25 + 0.55 * fold)
		for left in [float(x), size.x - x - 2.0]:
			draw_rect(Rect2(left, top, 2, hem), tone)
			draw_rect(Rect2(left, hem - 2, 2, 2), UiKit.RED)
	for i in HEMS + 1:  # a blue light at the tip of every arm
		var u := i / float(HEMS)
		var y := fall - (1.0 - shut) * size.y * 0.45 * u - 2.0
		for left in [u * wide, size.x - u * wide]:
			var at := Vector2(left, y).round()
			draw_circle(at, 5.0, Color(UiKit.SKY, 0.35))
			draw_rect(Rect2(at - Vector2.ONE, Vector2(3, 3)), UiKit.MINT)
