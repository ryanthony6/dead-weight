class_name WeightPlate
extends Feature
## A stone plate in the floor that sinks while the anchor rests on it. Nobody in the room is heavy enough to do it alone.
## It is a feature of its own, so any room can have some: `WeightPlate.put(world, at)`, then look at `pressed`.
## Whatever it works says when it has had enough by setting `tired`, and how far it has recovered in `rested`.

signal went_down
signal came_up

const HALF := Vector2(17, 16)  ## the anchor counts as resting on it this close to its middle
const CATCH := 10.0  ## a throw that passes this close to the middle near its end drops onto the plate
const LATE := 0.5  ## of a throw's length: no plate takes the anchor out of the air before that

var pressed := false
var tired := false:
	set(on):
		tired = on
		_show()
var rested := 0.0  ## 0..1, drawn as a ring that fills up while it is tired
var wanted := false  ## for the dev bot: the anchor would do some good here now

var _sprite: Sprite2D


## A plate two tiles wide with its middle at `at`. It lasts as long as the room, or until take_out().
static func put(w: World, at: Vector2) -> WeightPlate:
	var p := WeightPlate.new()
	p.world = w
	p.land = w.terrain
	p.position = at
	w.terrain.add_child(p)
	w.terrain.parts.append(p)
	p._sprite = Art.sprite("plate", 3)
	p._sprite.show_behind_parent = true
	p.add_child(p._sprite)
	return p


func take_out() -> void:
	land.parts.erase(self)
	queue_free()


func tick(_dt: float) -> void:
	var on := _anchor_is_here()
	if on != pressed:
		pressed = on
		_show()
		Sfx.play(&"plate_down" if on else &"plate_up")
		if on:
			world.shake(1.4)
			world.fx.ring(position, 24.0, Art.GOLD if not tired else Art.SILVER, 0.25)
			world.fx.burst(position, Art.CREAM, 10, 80.0)
			went_down.emit()
		else:
			came_up.emit()
	if tired:
		queue_redraw()


func _anchor_is_here() -> bool:
	var a := world.player.anchor
	var off := (a.global_position - position).abs()
	return a.state == Anchor.STUCK and a.cargo == null and off.x < HALF.x and off.y < HALF.y


func _show() -> void:
	_sprite.frame = 2 if tired else (1 if pressed else 0)
	queue_redraw()


## Takes the end of a throw, so it doesn't have to be measured out to the pixel. Never one that still has somebody to hit.
func anchor_hit(anchor: Anchor, from: Vector2, to: Vector2) -> bool:
	if tired or anchor.state != Anchor.FLYING or anchor._left > anchor._reach * LATE or near_segment(position, from, to) > CATCH:
		return false
	if not world.touching(to, to + anchor.dir * anchor._left, anchor.size()).is_empty():
		return false
	anchor.pin(position)
	return true


func crowded(pos: Vector2) -> bool:
	return pos.distance_to(position) < 30.0


func targets() -> Array[Vector2]:
	var out: Array[Vector2] = []
	if wanted and not tired and position.distance_to(world.player.global_position) > 95.0:  # about where a throw comes down
		out.append(position)
	return out


func _draw() -> void:
	if tired:
		draw_arc(Vector2(0, 2), 9.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(rested, 0.0, 1.0), 24, Art.GOLD, 2.0)
	elif pressed:
		draw_rect(Rect2(-22, -22, 44, 44), Color(Art.GOLD, 0.22))
