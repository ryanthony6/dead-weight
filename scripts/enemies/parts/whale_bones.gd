class_name WhaleBones
extends Node2D
## A row of old ribs at the wall. What the Undertaker lives on.

const BONE := Color("9a8a74")
const LIGHT := Color("d8c6a2")

var side := 1.0  ## 1 grows to the right, out of the left wall
var gnawed := 0.0


func _draw() -> void:
	for i in 6:
		var y := (i - 2.5) * 11.0
		var long := 30.0 - absf(i - 2.5) * 4.0 - gnawed * 4.0
		var rib := PackedVector2Array()
		for k in 9:
			var t := k / 8.0
			rib.append(Vector2(side * long * sin(t * 1.7), y - 7.0 * sin(t * PI) + t * 3.0).round())
		draw_polyline(rib, Art.INK, 5.0)
		draw_polyline(rib, BONE, 3.0)
		draw_polyline(rib.slice(0, 7), LIGHT, 1.0)
	draw_line(Vector2(0, -34), Vector2(0, 32), Art.INK, 7.0)
	draw_line(Vector2(0, -33), Vector2(0, 31), BONE, 5.0)
	for i in 7:
		draw_rect(Rect2(-3, -33 + i * 10, 6, 2), LIGHT)
