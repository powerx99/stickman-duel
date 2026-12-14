extends Node
## Scripted demo/capture v4: mocap idle stand -> walk right -> stop
## (idle) -> mocap jump -> walk left -> crouch. Screenshots of the
## idle stand and the jump at apex. Music muted so the demo movie
## is silent, as before.
## Run under a display (or Xvfb): godot --path . res://tools/capture_idle_jump.tscn
## Movie: add --write-movie <file>.avi --fixed-fps 30

var main: Node2D
var t := 0.0
var shots_done := {}


func _ready() -> void:
	main = preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.show_arena()  # demo arena; game opens on the menu
	main.player.position.x = 420.0  # room to walk right across the arena
	if main.music != null:
		main.music.stop()


func _process(delta: float) -> void:
	t += delta
	_press("move_right", t >= 1.6 and t < 3.4)
	_press("move_left", t >= 5.6 and t < 6.9)
	_press("crouch", t >= 7.3 and t < 8.1)
	if t >= 4.3 and not shots_done.has("jump_press"):
		shots_done["jump_press"] = true
		Input.action_press("jump")
	if t >= 4.4 and shots_done.has("jump_press") \
			and not shots_done.has("jump_rel"):
		shots_done["jump_rel"] = true
		Input.action_release("jump")

	# Idle screenshot while standing before the walk.
	if t >= 1.2:
		_shot("kaji-berdiri-mocap")
	# Jump screenshot near apex (clip phase ~27.5, physics apex).
	var fig: Node2D = main.player.figure
	if not main.player.is_on_floor() and fig.jump_phase >= 26.5 \
			and fig.jump_phase <= 29.5:
		_shot("kaji-lompat-mocap")
	if t >= 8.4:
		get_tree().quit()


func _press(action: StringName, on: bool) -> void:
	if on and not Input.is_action_pressed(action):
		Input.action_press(action)
	elif not on and Input.is_action_pressed(action):
		Input.action_release(action)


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
