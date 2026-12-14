extends Node
## Scripted demo/capture: idle -> walk right -> jump -> walk left -> crouch.
## Saves screenshots at set moments; also used with --write-movie for a demo.
## Run under a display (or Xvfb): godot --path . res://tools/capture.tscn

var main: Node2D
var t := 0.0
var shots_done := {}


func _ready() -> void:
	main = preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.show_arena()  # demo arena; game opens on the menu


func _process(delta: float) -> void:
	t += delta
	# Timeline (seconds).
	_press("move_right", t >= 1.2 and t < 2.7)
	_press("move_left", t >= 3.6 and t < 4.4)
	_press("crouch", t >= 4.6 and t < 5.8)
	if t >= 2.9 and not shots_done.has("jump_press"):
		shots_done["jump_press"] = true
		Input.action_press("jump")
	if t >= 3.0 and shots_done.has("jump_press") and not shots_done.has("jump_rel"):
		shots_done["jump_rel"] = true
		Input.action_release("jump")

	_shot(0.9, "kaji-idle")
	_shot(2.3, "kaji-jalan")
	_shot(3.32, "kaji-lompat")   # near jump apex (0.44 s after press)
	_shot(5.2, "kaji-jongkok")
	if t >= 6.2:
		get_tree().quit()


func _press(action: StringName, on: bool) -> void:
	if on and not Input.is_action_pressed(action):
		Input.action_press(action)
	elif not on and Input.is_action_pressed(action):
		Input.action_release(action)


func _shot(at: float, name: String) -> void:
	if t >= at and not shots_done.has(name):
		shots_done[name] = true
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var dir := OS.get_environment("HOME") + "/workspace/your_files/image/godot"
		DirAccess.make_dir_recursive_absolute(dir)
		var path := dir + "/" + name + ".png"
		var err := img.save_png(path)
		print("SHOT %s -> %s (err=%d, %dx%d)" % [name, path, err, img.get_width(), img.get_height()])
