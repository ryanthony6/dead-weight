class_name Hit
## One blow landing on an enemy.

var kind: StringName  ## throw, haul, zip, slam, chain, bolt, blast, wall, burn
var damage: float
var dir: Vector2  ## the way the target gets knocked
var push: float  ## knockback speed before the target's weight
var from: Vector2  ## where the blow came from; shields compare this with their facing
var heave: bool
var pierce := false  ## goes through shields and shells


func _init(k: StringName, dmg: float, d := Vector2.ZERO, p := 0.0, src := Vector2.ZERO, h := false) -> void:
	kind = k
	damage = dmg
	dir = d
	push = p
	from = src
	heave = h
