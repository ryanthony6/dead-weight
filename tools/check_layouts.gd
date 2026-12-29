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
		for doors: int in ([0] if who == &"sleeper" else [1, 2]):  # nobody leaves the Sleeper by a door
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
		if r.marks[c] in ["b", "x", "B", "C"]:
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
	if what not in ["crossing", "chasm", "deck", "planks", "mine", "dark", "current", "bells", "salvage"] and count > 1:
		return "%d islands without pits" % count
	return ""

func bridged(r: Room, a: Array, b: Array) -> bool:
	for p: Vector2i in a:
		for q: Vector2i in b:
			if r.centre(p).distance_to(r.centre(q)) <= HOP and r.sees(r.centre(p), r.centre(q)):
				return true
	return false
