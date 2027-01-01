extends SceneTree
## Every layout, both turned ways: floor is all one piece once zips count, gaps are throwable, doors and goals are on it.

const HOP := 100.0  # centre to centre, inside the weakest throw (stone, 104 px)

func _init() -> void:
	call_deferred("go")

func go() -> void:
	var bad := 0
	var n := 0
	for what: String in LayoutsExtra.ROOMS:
		for i in LayoutsExtra.ROOMS[what].size():
			for turn in 12:
				seed(turn)
				for doors in [1, 2, 3]:
					var made := LayoutsExtra.pick(what, i)
					made.features = []
					var r := Room.new()
					r.build(made, 0, doors)
					n += 1
					var why := problem(r, what)
					if why != "":
						bad += 1
						print("BAD ", made.id, " turn ", turn, " doors ", doors, ": ", why)
					r.free()
	for who: StringName in Layouts.ARENAS:
		for doors: int in ([0] if who in [&"sleeper", &"poseidon"] else [1, 2]):  # nobody leaves the last bosses by a door
			var arena := Layouts.arena(who)
			arena.id = String(who)
			arena.features = []
			var r := Room.new()
			r.build(arena, 0, doors)
			n += 1
			var why := problem(r, "arena")
			if why != "":
				bad += 1
				print("BAD arena ", who, " doors ", doors, ": ", why)
			r.free()
	print("checked ", n, " rooms, ", bad, " bad")
	quit()

func problem(r: Room, what: String) -> String:
	# marks that become solid
	for c: Vector2i in r.marks:
		if r.marks[c] in ["b", "x", "B", "C", "L"]:
			r.set_prop(c, true)
	for c: Vector2i in r.prop_cells:
		r.set_prop(c, true)
	# islands of floor
	var island := {}
	var count := 0
	var cells_of := []
	for y in r.size.y:
		for x in r.size.x:
			var c := Vector2i(x, y)
			if r.value(c) != 0 or island.has(c):
				continue
			var q: Array[Vector2i] = [c]
			island[c] = count
			var k := 0
			while k < q.size():
				for d in 4:
					var m: Vector2i = q[k] + Room.DIRS[d]
					if r.value(m) == 0 and not island.has(m):
						island[m] = count
						q.append(m)
				k += 1
			cells_of.append(q)
			count += 1
	var home: int = island.get(r.cell(r.start), -1)
	if home < 0:
		return "start is not floor"
	# join islands a throw can bridge
	var seen := {home: true}
	var todo := [home]
	while not todo.is_empty():
		var a: int = todo.pop_back()
		for b in count:
			if seen.has(b):
				continue
			if bridged(r, cells_of[a], cells_of[b]):
				seen[b] = true
				todo.append(b)
	for b in count:
		if not seen.has(b):
			return "%d tiles at %s cut off" % [cells_of[b].size(), cells_of[b][0]]
	for d in r.door_spots:
		if not island.has(r.cell(d + Vector2(0, 8))):
			return "door has no floor"
	var want := {"bells": ["B", 3], "salvage": ["X", 1], "salvage2": ["H", 1]}
	for k: String in want:
		if k.trim_suffix("2") == what:
			var got := r.marks.values().filter(func(v: String) -> bool: return v == want[k][0]).size()
			if got != want[k][1]:
				return "%d of mark %s" % [got, want[k][0]]
	if what == "salvage":  # the box needs a 9 px clear road, so check with a fat flood
		var box: Vector2i = r.marks.find_key("X")
		var hatch: Vector2i = r.marks.find_key("H")
		if r.flood(r.centre(hatch))[r._at(box)] >= Room.FAR:
			return "no road for the box"
	if what not in ["crossing", "chasm", "deck", "planks", "mine", "dark", "current", "bells", "salvage", "plate", "pools"] and count > 1:
		return "%d islands without pits" % count
	if what == "plate":
		return plates_problem(r)
	if what == "spears":
		return spears_problem(r)
	return ""


## Every lion has a lane worth the name, every plate is whole, feeds one and can be reached by a throw from outside the light.
func plates_problem(r: Room) -> String:
	var lanes := []
	for c: Vector2i in r.marks:
		if r.marks[c] != "L":
			continue
		var back := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN].filter(func(d: Vector2i) -> bool: return r.value(c + d) == Room.WALL)
		if back.is_empty():
			return "lion at %s has no wall behind it" % c
		var end := c
		while r.value(end - back[0]) != Room.WALL:
			end -= back[0]
		if Vector2(end - c).length() < 8.0:
			return "short lane at %s" % c
		lanes.append([r.centre(c), r.centre(end)])
	var plates := []
	for c: Vector2i in r.marks:
		if r.marks[c] == "P" and r.marks.get(c + Vector2i.LEFT, "") != "P" and r.marks.get(c + Vector2i.UP, "") != "P":
			if [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE].any(func(d: Vector2i) -> bool: return r.marks.get(c + d, "") != "P"):
				return "half a plate at %s" % c
			plates.append(Vector2(c + Vector2i.ONE) * Room.T)
	if plates.is_empty() or lanes.is_empty():
		return "%d plates, %d lions" % [plates.size(), lanes.size()]
	var fed := {}
	for l: Array in lanes:
		plates.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_to(l[0]) < b.distance_to(l[0]))
		fed[plates[0]] = true
	if fed.size() < plates.size():
		return "a plate without a lion"
	for p: Vector2 in plates:
		var good := 0
		for y in r.size.y:
			for x in r.size.x:
				var at := r.centre(Vector2i(x, y))
				var gap := at.distance_to(p)
				if r.value(Vector2i(x, y)) == 0 and gap > 70.0 and gap < HOP and r.sees(at, p) \
						and lanes.all(func(l: Array) -> bool: return Geometry2D.get_closest_point_to_segment(at, l[0], l[1]).distance_to(at) > 16.0):
					good += 1
		if good < 12:
			return "only %d places to throw at the plate at %s" % [good, p]
	return ""


## From every hole there is floor that stays down, no more than three steps away, whichever way the pattern runs.
func spears_problem(r: Room) -> String:
	var bed := r.marks.keys().filter(func(c: Vector2i) -> bool: return r.marks[c] == "s")
	if bed.size() < 30:
		return "only %d holes" % bed.size()
	var spears: Script = load("res://scripts/terrain/spears.gd")
	for way: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
		for c: Vector2i in bed:
			var band: int = spears.band_of(c, way)
			var ring := {c: true}
			var safe := false
			for k in 3:
				for q: Vector2i in ring.keys():
					for d in 4:
						var n: Vector2i = q + Room.DIRS[d]
						if r.value(n) == 0:
							ring[n] = true
							# neither the band that rises now nor the one that is lit after it
							safe = safe or r.marks.get(n, "") != "s" or spears.band_of(n, way) not in [band, (band + 1) % spears.BANDS]
			if not safe:
				return "nowhere to step from %s" % c
	return ""

func bridged(r: Room, a: Array, b: Array) -> bool:
	for p: Vector2i in a:
		for q: Vector2i in b:
			if r.centre(p).distance_to(r.centre(q)) <= HOP and r.sees(r.centre(p), r.centre(q)):
				return true
	return false
