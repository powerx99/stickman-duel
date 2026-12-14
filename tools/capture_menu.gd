extends Node
## Capture: menu utama + panel SETTING, ABOUT, VS ONLINE.
## Run under a display (or Xvfb): godot --path . res://tools/capture_menu.tscn

var main: Node2D
var t := 0.0
var step := 0


func _ready() -> void:
	main = preload("res://scenes/main.tscn").instantiate()
	main.settings_path = "user://capture_menu_settings.cfg"
	DirAccess.remove_absolute(
		ProjectSettings.globalize_path(main.settings_path))
	add_child(main)
	if main.music != null:
		main.music.stop()
	main.update_checker.auto_check = false


func _process(delta: float) -> void:
	t += delta
	match step:
		0:
			if t >= 1.0:
				step = 1
				_shot("menu-utama")
		1:
			if t >= 1.6:
				step = 2
				main.main_menu.open_screen("setting")
		2:
			if t >= 2.2:
				step = 3
				_shot("menu-setting")
		3:
			if t >= 2.8:
				step = 4
				main.main_menu.open_screen("about")
		4:
			if t >= 3.4:
				step = 5
				_shot("menu-about")
		5:
			if t >= 4.0:
				step = 6
				main.main_menu.open_screen("vs")
		6:
			if t >= 4.6:
				step = 7
				_shot("menu-vs-online")
		7:
			if t >= 5.2:
				get_tree().quit()


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var dir := OS.get_environment("HOME") + "/workspace/your_files/image/godot"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir + "/" + name + ".png"
	var err := img.save_png(path)
	print("SHOT %s -> %s (err=%d, %dx%d)"
		% [name, path, err, img.get_width(), img.get_height()])
