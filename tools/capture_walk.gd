extends Node
## Scripted demo/capture for the mocap walk: idle guard -> walk right
## across the arena -> stop -> walk left -> jump -> crouch.
## Screenshots at walk phases (contact / passing / push-off), triggered
## by clip phase so they land on the named pose.
## Run under a display (or Xvfb): godot --path . res://tools/capture_walk.tscn
## Movie: add --write-movie <file>.avi --fixed-fps 30

var main: Node2D
var t := 0.0
var shots_done := {}


func _ready() -> void:
	main = preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.show_arena()  # demo arena; game opens on the menu
	main.player.position.x = 350.0  # room to walk right across the arena


func _process(delta: float) -> void:
	t += delta
	_press("move_right", t >= 1.0 and t < 3.6)
	_press("move_left", t >= 4.4 and t < 5.9)
	_press("crouch", t >= 7.0 and t < 8.0)
	if t >= 6.2 and not shots_done.has("jump_press"):
		shots_done["jump_press"] = true
		Input.action_press("jump")
	if t >= 6.3 and shots_done.has("jump_press") and not shots_done.has("jump_rel"):
		shots_done["jump_rel"] = true
		Input.action_release("jump")

	# Walk-phase screenshots once at full blend and top speed.
	if t > 1.7 and t < 3.6:
		var ph: float = fposmod(main.player.figure.walk_phase, 34.0)
		_phase_shot(ph, 4.0, "kaji-jalan-mocap-kontak")   # left foot contact
		_phase_shot(ph, 12.0, "kaji-jalan-mocap-silang")  # legs passing
		_phase_shot(ph, 18.0, "kaji-jalan-mocap-tolak")   # push-off, toe roll
	if t >= 8.2:
		get_tree().quit()


func _press(action: StringName, on: bool) -> void:
	if on and not Input.is_action_pressed(action):
		Input.action_press(action)
	elif not on and Input.is_action_pressed(action):
		Input.action_release(action)


func _phase_shot(ph: float, at: float, name: String) -> void:
	if ph >= at and ph < at + 3.0 and not shots_done.has(name):
		shots_done[name] = true
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var dir := OS.get_environment("HOME") + "/workspace/your_files/image/godot"
		DirAccess.make_dir_recursive_absolute(dir)
		var path := dir + "/" + name + ".png"
		var err := img.save_png(path)
		print("SHOT %s phase=%.1f -> %s (err=%d, %dx%d)"
			% [name, ph, path, err, img.get_width(), img.get_height()])
