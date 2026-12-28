class_name Tutorial
extends Node
## Teaches the four moves in the first room. Each tip goes away when the player does the thing.

signal tip(text: String)
signal finished

const KEYS := {
	&"mouse": {attack = "Left click", dodge = "right click or Space"},
	&"pad": {attack = "RT", dodge = "LT"},
	&"keys": {attack = "J", dodge = "K"},
}
const STEPS := [
	[&"throw", "{attack} to throw the anchor"],
	[&"haul", "{attack} again to haul it back"],
	[&"zip", "Throw it, then {dodge} to zip there and slam"],
	[&"heave", "{attack} just as it lands in your hand for a Heave"],
]

var world: World
var step := 0
var _device := &""


func start(w: World) -> void:
	world = w
	world.hold_waves = true
	world.player.did.connect(_on_did)
	world.cleared.connect(_end)


func _process(_dt: float) -> void:
	if world and world.player and world.player.device != _device:
		_show()


func _show() -> void:
	_device = world.player.device
	tip.emit((STEPS[step][1] as String).format(KEYS[_device]))


func _on_did(what: StringName) -> void:
	if step < STEPS.size() and what == STEPS[step][0]:
		step += 1
		if step == STEPS.size() - 1:
			world.hold_waves = false  # learn the timing on something that bites
		if step == STEPS.size():
			_end()
		else:
			_show()


func _end() -> void:
	if is_queued_for_deletion():
		return
	tip.emit("")
	finished.emit()
	queue_free()
