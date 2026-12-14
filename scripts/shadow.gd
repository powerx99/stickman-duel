extends Node2D
## Soft ellipse ground shadow; main.gd positions/scales/fades it.


func _draw() -> void:
	var pts := PackedVector2Array()
	for i in range(33):
		var a := TAU * float(i) / 32.0
		pts.append(Vector2(cos(a) * 95.0, sin(a) * 16.0))
	draw_colored_polygon(pts, Color(0, 0, 0, 1))
