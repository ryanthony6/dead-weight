extends Objective
## Platforms over a drop. Get to the far side; nobody has to die for it.

const SMALL := 9  ## a platform this many tiles or fewer is a guard post, not a way across

var _shore := 0.0  ## stand north of this and you're over
var _posted := false


func hint() -> String:
	return "Throw across, then {dodge} to follow. Just reach the far side"


func setup() -> void:
	_shore = world.room.rect.position.y + 3.0 * Room.T
	world.goal_changed.emit("Reach the far hatch", -1.0)


func tick(dt: float) -> void:
	if not _posted:
		_posted = true
		_post_guards()
	_wait -= dt
	var swimmers := (world.enemies + world._rising).filter(func(e: Enemy) -> bool: return e.flying).size()
	if _wait <= 0.0 and swimmers < (3 if Game.run.curse == &"crew" else 2):
		_wait = 4.6 - 0.5 * Game.run.depth
		var kind: StringName = [&"puffer", &"jelly"].pick_random() if Game.run.depth > 0 else &"puffer"
		world.spawn(kind, world.spawn_spot(kind))
	var p := world.player
	if p.state == Player.NORMAL and p.global_position.y < _shore and not world.room.pit_at(p.global_position):
		world.finish_goal()


## Shooters on the platforms nobody needs to cross.
func _post_guards() -> void:
	var posts := _islands()
	posts.shuffle()
	var kinds: Array = [[&"gunner"], [&"gunner", &"urchin"], [&"gunner", &"urchin", &"gunner"]][Game.run.depth]
	var most := 2 + Game.run.depth + (2 if Game.run.curse == &"crew" else 0)
	for i in mini(posts.size(), most):
		world.spawn(kinds[i % kinds.size()], posts[i])


func _islands() -> Array[Vector2]:
	var room := world.room
	var seen := {}
	var out: Array[Vector2] = []
	for y in room.size.y:
		for x in room.size.x:
			var c := Vector2i(x, y)
			if room.value(c) != 0 or seen.has(c):
				continue
			var cells: Array[Vector2i] = [c]
			seen[c] = true
			var i := 0
			while i < cells.size():
				for k in 4:
					var n: Vector2i = cells[i] + Room.DIRS[k]
					if room.value(n) == 0 and not seen.has(n):
						seen[n] = true
						cells.append(n)
				i += 1
			if cells.size() <= SMALL:
				var sum := Vector2.ZERO
				for q in cells:
					sum += room.centre(q)
				out.append(sum / cells.size())
	return out


func pay_spot() -> Vector2:
	var top := world.room.rect.position.y + 26.0
	return Vector2((world.player.global_position.x + world.room.rect.get_center().x) / 2.0, top)


func bot_goal() -> Vector2:
	return Vector2(world.room.rect.get_center().x, world.room.rect.position.y + 20.0)
