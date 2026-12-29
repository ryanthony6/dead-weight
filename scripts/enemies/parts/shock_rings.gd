class_name ShockRings
extends Feature
## Rings of shock with no gap in them. Only being untouchable gets anyone through.

const PACE := 185.0
const FAR := 330.0
const THICK := 6.0


class Ring:
	var at: Vector2
	var r := 24.0
	var hit := false


var master: Boss
var rings: Array[Ring] = []


static func install(w: World, owner_boss: Boss) -> ShockRings:
	var f := ShockRings.new()
	f.world = w
	f.land = w.terrain
	f.master = owner_boss
	f.material = Art.unlit()
	w.terrain.add_child(f)
	w.terrain.parts.append(f)
	return f


func clap(at: Vector2) -> void:
	var ring := Ring.new()
	ring.at = at
	rings.append(ring)
	Sfx.play(&"thunderclap", 0.03)


func clear() -> void:
	rings.clear()
	queue_redraw()


func tick(dt: float) -> void:
	if rings.is_empty():
		return
	for i in range(rings.size() - 1, -1, -1):
		var ring := rings[i]
		ring.r += PACE * dt
		var p := world.player
		if not ring.hit and absf(p.global_position.distance_to(ring.at) - ring.r) < THICK:
			ring.hit = world.hurt_player_circle(p.global_position, 4.0, master.title)
		if ring.r > FAR:
			rings.remove_at(i)
	queue_redraw()


## Seconds until the next one reaches `at`, for the bot. INF when none is coming.
func due(at: Vector2) -> float:
	var best := INF
	for ring in rings:
		var gap := at.distance_to(ring.at) - ring.r
		if gap > -THICK:
			best = minf(best, gap / PACE)
	return best


func _draw() -> void:
	for ring in rings:
		var a := 1.0 - smoothstep(FAR * 0.7, FAR, ring.r)
		draw_arc(ring.at, ring.r, 0.0, TAU, 96, Color(Art.CORAL, 0.35 * a), 13.0)
		draw_arc(ring.at, ring.r, 0.0, TAU, 96, Color(Art.CREAM, 0.95 * a), 3.0)
