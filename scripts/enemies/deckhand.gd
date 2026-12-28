extends Enemy
## Walks up, raises its arms, lunges.

enum { WALK, WIND, LUNGE, REST }

var state := WALK
var timer := 0.0


func ready_up() -> void:
	title = "a deckhand"
	max_hp = 24.0
	speed = 48.0
	radius = 7.0
	set_sprite("deckhand", 6)


func think(dt: float) -> void:
	timer -= dt
	match state:
		WALK:
			attacking = false
			var d := path_dir()
			face(d)
			velocity = d * speed
			animate(0, 4, 7.0)
			if to_player().length() < 46.0 and world.may_attack(self):
				state = WIND
				attacking = true
				timer = 0.48
				squash(0.2)
		WIND:
			velocity = -facing * 12.0
			face(to_player())
			sprite.frame = 4
			if timer <= 0.0:
				state = LUNGE
				timer = 0.24
		LUNGE:
			velocity = facing * 205.0
			sprite.frame = 5
			if timer <= 0.0:
				state = REST
				timer = 0.55
		REST:
			velocity = Vector2.ZERO
			sprite.frame = 0
			if timer <= 0.0:
				state = WALK
