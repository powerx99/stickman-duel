extends Node
## Scripted demo/capture v5: mocap stand -> walk right -> stop ->
## mocap deep crouch (hold) -> stand -> mocap jump -> walk left ->
## crouch again facing left. Screenshot of the crouch hold (and a
## left-facing crouch check shot). Music muted so the demo movie
## is silent, as before.
## Run under a display (or Xvfb): godot --path . res://tools/capture_crouch.tscn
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
	_press("crouch", (t >= 3.8 and t < 5.3) or t >= 8.3)
	_press("move_left", t >= 6.9 and t < 8.0)
	if t >= 5.9 and not shots_done.has("jump_press"):
		shots_done["jump_press"] = true
		Input.action_press("jump")
	if t >= 6.0 and shots_done.has("jump_press") \
			and not shots_done.has("jump_rel"):
		shots_done["jump_rel"] = true
		Input.action_release("jump")

	# Crouch screenshot mid-hold, blend long finished.
	if t >= 4.6:
		_shot("kaji-jongkok-mocap")
	# Left-facing crouch check near the end.
	if t >= 8.9:
		_shot("kaji-jongkok-mocap-kiri")
	if t >= 9.2:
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
