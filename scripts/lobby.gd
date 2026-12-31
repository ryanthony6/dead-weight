class_name Lobby
extends Node2D
## The diver's own base, between runs. World builds it like any other room: a locker, a book and an open hatch.

const ROWS: Array[String] = [
	"#....................#",
	"......................",
	"......................",
	"......................",
	"......................",
	"......................",
	"......................",
	"......................",
	"#....................#",
]
const REACH := 24.0
const HATCH := &"dive"
## What can be used here -> where it stands, counted from the middle of the north wall.
const SPOTS := {&"locker": Vector2(-56, 4), HATCH: Vector2(0, 6), &"book": Vector2(56, 4)}
const PROMPTS := {
	&"locker": "Locker: spend your brass [%s]",
	HATCH: "Hatch: start a dive [%s]",
	&"book": "Book: the charms and curses you've met [%s]",
}

const GO_ON := "Hatch: go on with your last dive, or start a new one [%s]"

var world: World
var near := &""
var _said := ""
var _age := 0.0
var _locker: Sprite2D
var _book: Sprite2D
var _stove: Sprite2D
var _windows: Array[Sprite2D] = []


static func plan() -> Dictionary:
	return {id = "lobby", rows = ROWS, features = [] as Array[StringName]}


func setup(w: World) -> void:
	world = w
	var r := w.room.rect
	position = Vector2(r.get_center().x, r.position.y)
	y_sort_enabled = true  # the furniture sorts with the diver
	_locker = _stand("locker", 2, SPOTS[&"locker"])
	_book = _stand("book_stand", 4, SPOTS[&"book"])
	for x: float in [-136.0, 136.0]:
		var s := _stand("base_window", 4, Vector2(x, 0))
		s.position.y = -1
		_windows.append(s)
	_stove = _stand("stove", 3, Vector2(r.size.x / 2.0 - 20.0, 62))
	_block(_stove.position)
	w._add_light(_stove, Color("ea7f38"), 0.7, 0.45).position.y = -10
	var bunk := _stand("bunk", 1, Vector2(24.0 - r.size.x / 2.0, 66))
	for y in [-24.0, -8.0]:
		_block(bunk.position + Vector2(-8, y))
		_block(bunk.position + Vector2(8, y))


## A sprite whose bottom edge stands at `at`.
func _stand(sheet: String, frames: int, at: Vector2) -> Sprite2D:
	var s := Art.sprite(sheet, frames)
	s.position = at
	s.offset.y = -s.texture.get_height() / 2.0
	add_child(s)
	return s


## Makes the tile under `at` solid, for furniture that isn't against the wall.
func _block(at: Vector2) -> void:
	var c := world.room.cell(position + at + Vector2(0, -4))
	world.room.set_prop(c, true)
	var shape := RectangleShape2D.new()
	shape.size = Vector2(16, 14)
	var cs := CollisionShape2D.new()
	cs.shape = shape
	var body := StaticBody2D.new()
	body.collision_mask = 0
	body.position = world.room.centre(c) - position
	body.add_child(cs)
	add_child(body)


func tick(dt: float) -> void:
	_age += dt
	if String(Game.run.anchor) != Game.meta.anchor:  # swapped at the locker
		Game.run.anchor = StringName(Game.meta.anchor)
		world.player.anchor.refit()
	var here := world.player.global_position - position
	near = &""
	for id: StringName in SPOTS:
		if here.distance_to(SPOTS[id]) < REACH:
			near = id
	var line: String = "" if near == &"" else (GO_ON if near == HATCH and not Game.aside.is_empty() else PROMPTS[near]) % ("A" if world.player.device == &"pad" else "E")
	if line != _said:
		_said = line
		world.prompt.emit(line)
	_locker.frame = int(near == &"locker")
	_book.frame = int(_age * 5.0) % 4 if near == &"book" else 0
	_stove.frame = int(_age * 7.0) % 3
	for i in _windows.size():
		_windows[i].frame = int(_age * 1.6 + i * 2) % 4
	queue_redraw()


func use() -> void:
	if near == HATCH:
		world.door_entered.emit(HATCH)
	elif near != &"":
		world.lobby_used.emit(near)


func _draw() -> void:
	for id: StringName in [&"locker", &"book"]:
		draw_set_transform(SPOTS[id] + Vector2(0, -1), 0.0, Vector2(1.0, 0.35))
		draw_circle(Vector2.ZERO, 15.0, Color(Art.INK, 0.45))
		if id == near:
			draw_arc(Vector2.ZERO, 18.0, 0, TAU, 32, Art.GOLD, 1.5)
	draw_set_transform(Vector2.ZERO)
