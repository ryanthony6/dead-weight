class_name Waves
## Decides who turns up in a fight.

const COST := {&"deckhand": 1.0, &"puffer": 1.0, &"crab": 2.0, &"gunner": 2.0, &"jelly": 2.0,
	&"eel": 3.0, &"urchin": 2.0, &"lurker": 3.0, &"siren": 3.0, &"hoplite": 3.0, &"ray": 2.0}
const LIMIT := {&"puffer": 3, &"urchin": 2, &"siren": 1, &"eel": 2, &"gunner": 2, &"lurker": 2, &"hoplite": 2, &"ray": 2}  ## per wave

## Per depth: kind, how often, and the first room it may appear in.
const POOL := [
	[[&"deckhand", 5.0, 0], [&"puffer", 2.0, 1], [&"crab", 3.0, 1], [&"gunner", 2.5, 2]],
	[[&"jelly", 4.0, 0], [&"deckhand", 2.0, 0], [&"puffer", 1.5, 0], [&"crab", 1.5, 0],
		[&"eel", 3.0, 1], [&"urchin", 1.5, 1], [&"gunner", 1.5, 2]],
	[[&"lurker", 4.0, 0], [&"deckhand", 2.0, 0], [&"gunner", 2.0, 0], [&"siren", 2.5, 1],
		[&"eel", 2.0, 0], [&"jelly", 2.0, 0], [&"crab", 1.5, 1], [&"urchin", 1.0, 2]],
	[[&"lurker", 4.0, 0], [&"eel", 3.0, 0], [&"jelly", 3.0, 0], [&"siren", 2.0, 0], [&"urchin", 1.5, 1], [&"gunner", 1.0, 1]],
	[],
	[],
	[[&"hoplite", 3.0, 0], [&"ray", 4.0, 0], [&"gunner", 1.5, 0], [&"jelly", 1.5, 0], [&"siren", 1.5, 1], [&"eel", 1.0, 1]],
	[],
]


## A list of waves; each wave is a list of {kind, elite}.
static func plan(run: Game.Run) -> Array:
	var level := run.strength()
	var count := 3 if level < 2 else (4 if level < 10 else (5 if level < 14 or run.tier() == 3 else 6))
	var out := []
	for i in count:
		var budget := (2.7 + level * 0.42 + i * 0.5) * (1.5 if run.curse == &"crew" else 1.0)
		out.append(_fill(budget, run))
	if run.reward == &"elite":
		for i in 1 + run.tier():
			out[mini(1 + i, out.size() - 1)].append({kind = choose(run, {}, 9.0), elite = true})
	return out


static func _fill(budget: float, run: Game.Run) -> Array:
	var wave := []
	var used := {}
	while budget >= 1.0 and wave.size() < 14:
		var kind := choose(run, used, budget)
		used[kind] = used.get(kind, 0) + 1
		budget -= COST[kind]
		wave.append({kind = kind, elite = false})
	return wave


static func choose(run: Game.Run, used: Dictionary, budget: float) -> StringName:
	var total := 0.0
	var pool := []
	for row: Array in POOL[run.depth]:
		if run.room >= row[2] and COST[row[0]] <= budget and used.get(row[0], 0) < LIMIT.get(row[0], 99):
			pool.append(row)
			total += row[1]
	var r := randf() * total
	for row: Array in pool:
		r -= row[1]
		if r <= 0.0:
			return row[0]
	return &"deckhand"
