extends Node
## Scripted demo/capture: Android touch controller. Simulated fingers
## hold ▶ to walk, tap LOMPAT mid-walk (multi-touch), slide to ◀,
## hold JONGKOK, release. Screenshot mid-walk shows the layout with
## ▶ pressed. Music muted so the demo movie is silent.
## Run under a display (or Xvfb): godot --path . res://tools/capture_touch.tscn
## Movie: add --write-movie <file>.avi --fixed-fps 30

var main: Node2D
var tc: Control
var t := 0.0
var shots_done := {}


func _ready() -> void:
	main = preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.show_arena()  # demo arena; game opens on the menu
	main.player.position.x = 520.0
	tc = main.touch_controls
	if main.music != null:
		main.music.stop()


func _process(delta: float) -> void:
	t += delta
	# Finger 0: hold right 0.8-3.6, slide to left 3.6-5.2, release.
	if t >= 0.8 and not shots_done.has("r_down"):
		shots_done["r_down"] = true
		_touch(0, Vector2(455, 875), true)
	if t >= 3.6 and not shots_done.has("slide"):
		shots_done["slide"] = true
		_drag(0, Vector2(185, 875))
	if t >= 5.2 and not shots_done.has("r_up"):
		shots_done["r_up"] = true
		_touch(0, Vector2(185, 875), false)
	# Finger 1: tap LOMPAT at 2.2 while right is held (multi-touch).
	if t >= 2.2 and not shots_done.has("j_down"):
		shots_done["j_down"] = true
		_touch(1, Vector2(1735, 845), true)
	if t >= 2.45 and not shots_done.has("j_up"):
		shots_done["j_up"] = true
		_touch(1, Vector2(1735, 845), false)
	# Finger 2: hold JONGKOK 5.8-7.3.
	if t >= 5.8 and not shots_done.has("c_down"):
		shots_done["c_down"] = true
		_touch(2, Vector2(1455, 905), true)
	if t >= 7.3 and not shots_done.has("c_up"):
		shots_done["c_up"] = true
		_touch(2, Vector2(1455, 905), false)

	if t >= 1.8:
		_shot("kontroler-android")
	if t >= 8.0:
		get_tree().quit()


func _touch(index: int, pos: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = pos
	ev.pressed = pressed
	tc._input(ev)


func _drag(index: int, pos: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = index
	ev.position = pos
	tc._input(ev)


func _shot(name: String) -> void:
	if shots_done.has(name):
		return
	shots_done[name] = true
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var dir := OS.get_environment("HOME") + "/workspace/your_files/image/godot"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir + "/" + name + ".png"
	var err := img.save_png(path)
	print("SHOT %s t=%.2f -> %s (err=%d, %dx%d)"
		% [name, t, path, err, img.get_width(), img.get_height()])
