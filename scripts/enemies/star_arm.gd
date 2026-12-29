class_name StarArm
extends Enemy
## An arm the Morning Star has let go of. It inches after the diver with a beam of its own, and when its
## time is up it crawls home and grows back on.

const OUT := 9.0  ## seconds before it turns for home
const HALF := 27.0  ## from the root of the drawn arm to its middle
const REACH := 170.0

var mother: MorningStar
var index := 0
var left := OUT
var heading := 0.0
var wait := 1.3  ## until its next beam
var firing := 0.0


func ready_up() -> void:
	title = "the Morning Star's arm"
	max_hp = 36.0
	radius = 11.0
	speed = 74.0
	weight = 2.5
	touch = false
	pearls = 0
	set_sprite("starfish_arm", 40, Vector2.ZERO)
	sprite.vframes = 3


func begin(from: MorningStar, i: int, angle: float) -> void:
	mother = from
	index = i
	heading = angle


func think(dt: float) -> void:
	velocity = Vector2.ZERO
	left -= dt
	wait -= dt
	var d := to_player()
	if firing > 0.0:
		firing -= dt
		attacking = firing > 0.0
		return
	if left <= 0.0:
		_crawl(global_position.direction_to(mother.global_position), dt)
		if global_position.distance_to(mother.global_position) < mother.radius + radius + 6.0 and mother.takes_back():
			mother.regrow(index)
			leave()
		return
	if wait <= 0.35 and d.length() < REACH - 20.0 and world.room.sees(global_position, world.player.global_position):
		heading = rotate_toward(heading, d.angle(), 9.0 * dt)
		if wait <= 0.0:
			_shine(d)
		return
	var gap := d.length()
	_crawl(path_dir() if gap > 92.0 else (d.orthogonal() if index % 2 else -d.orthogonal()).normalized(), dt)


## Stretches out, pulls itself together.
func _crawl(dir: Vector2, dt: float) -> void:
	heading = rotate_toward(heading, dir.angle(), 5.0 * dt)
	velocity = Vector2.from_angle(heading) * speed * maxf(0.0, sin(age * 8.0)) * 1.5


func _shine(d: Vector2) -> void:
	heading = d.angle()
	wait = 1.45
	firing = 0.94
	attacking = true
	var dir := d.normalized()
	mother.beams.fire(self, global_position + dir * 17.0, dir, 0.66, 0.28, REACH)


## Its own light, off the anchor.
func struck_back(at: Vector2) -> void:
	hurt(Hit.new(&"blast", 30.0, at.direction_to(global_position), 200.0, at))


func leave() -> void:
	if dead:
		return
	dead = true
	mother.beams.douse(self)
	world.fx.burst(global_position, Art.ORANGE, 14, 120.0)
	world.enemies.erase(self)
	queue_free()


func on_death() -> void:
	mother.beams.douse(self)
	mother.lost(index)
	world.fx.burst(global_position, Art.ORANGE, 18, 150.0)


func _paint() -> void:
	super()
	MorningStar.pose(sprite, heading, 1 if firing > 0.0 else 0)
	sprite.offset = (-Vector2.from_angle(heading) * HALF).round()
	if left < 1.5 and left > 0.0 and firing <= 0.0:  # about to turn round
		sprite.position.x += sin(age * 60.0)
