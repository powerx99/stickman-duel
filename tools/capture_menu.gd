extends Node
## Capture: menu utama, pilih petarung, pilih latar, atur
## pertandingan, setting, arena Desa Jepang (Yui vs Zeno + HUD).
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
	# Pilihan contoh supaya ciri khas karakter/latar kelihatan.
	main.p1_id = "yui"
	main.com_id = "zeno"
	main.stage_id = "jepang"
	main.round_time = 60
	main.round_count = 3
	main._sync_menu_settings()


func _process(delta: float) -> void:
	t += delta
	match step:
		0:
			if t >= 1.0:
				step = 1
				_shot("menu-utama-v05")
		1:
			if t >= 1.6:
				step = 2
				main.main_menu.open_screen("character")
		2:
			if t >= 2.6:
				step = 3
				_shot("pilih-petarung")
		3:
			if t >= 3.2:
				step = 4
				main.main_menu.open_screen("stage")
		4:
			if t >= 4.2:
				step = 5
				_shot("pilih-latar")
		5:
			if t >= 4.8:
				step = 6
				main.main_menu.open_screen("rules")
		6:
			if t >= 5.8:
				step = 7
				_shot("atur-pertandingan")
		7:
			if t >= 6.4:
				step = 8
				main.main_menu.open_screen("setting")
		8:
			if t >= 7.4:
				step = 9
				_shot("menu-setting-v05")
		9:
			if t >= 8.0:
				step = 10
				main.show_arena()
				if main.music != null:
					main.music.stop()
		10:
			if t >= 9.2:
				step = 11
				_shot("arena-desa-jepang-yui-zeno")
		11:
			if t >= 9.8:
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
