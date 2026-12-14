extends Node2D
## Dark duel arena backdrop: flat dark fill, floor band, ground line,
## faint side posts marking the stage boundaries. Scenery stays minimal
## for the controller test; real backgrounds come later.

const FLOOR_Y := 920.0
const WALL_L := 110.0
const WALL_R := 1810.0


func _draw() -> void:
	# Background with a soft centre glow behind the fighter.
	draw_rect(Rect2(0, 0, 1920, 1080), Color(0.043, 0.047, 0.07))
	for i in range(24, 0, -1):
		var r := float(i) * 46.0
		draw_circle(Vector2(960, 620), r, Color(0.10, 0.11, 0.16, 0.05))
	# Floor.
	draw_rect(Rect2(0, FLOOR_Y, 1920, 1080 - FLOOR_Y), Color(0.09, 0.10, 0.13))
	draw_line(Vector2(0, FLOOR_Y), Vector2(1920, FLOOR_Y),
		Color(0.35, 0.39, 0.50), 4.0, true)
	# Floor boards hint.
	for x in range(120, 1920, 240):
		draw_line(Vector2(x, FLOOR_Y + 6), Vector2(x - 60, 1080),
			Color(0.13, 0.14, 0.18), 3.0, true)
	# Boundary posts.
	for x in [WALL_L, WALL_R]:
		draw_rect(Rect2(x - 5, FLOOR_Y - 430, 10, 430), Color(0.16, 0.18, 0.24))
		draw_circle(Vector2(x, FLOOR_Y - 445), 13, Color(0.45, 0.20, 0.16))
