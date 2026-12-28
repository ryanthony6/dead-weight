class_name Bomb
extends Node2D
## Left behind by Depth Charge.

const FUSE := 0.55

var world: World
var gone := false
var _left := FUSE
var sprite: Sprite2D


func setup(w: World, at: Vector2) -> void:
	world = w
	position = at
	sprite = Art.sprite("bomb", 2)
	sprite.position.y = -3
	add_child(sprite)


func tick(dt: float) -> void:
	_left -= dt
	sprite.frame = int(_left * 16.0) % 2
	if _left <= 0.0 and not gone:
		gone = true
		Sfx.play(&"keg", 0.08, -3.0, 1.2)
		world.explode(position, 40.0, 18.0 * world.player.damage_scale())
