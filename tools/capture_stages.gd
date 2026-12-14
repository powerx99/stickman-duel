extends Node
## Capture: pratinjau Kota China + Kota Senja, arena Kota China
## (Zeton vs Kaji), pilih petarung dengan kursor Zeton.
## Run under a display (or Xvfb): godot --path . res://tools/capture_stages.tscn

var main: Node2D
var t := 0.0
var step := 0


func _ready() -> void:
	main = preload("res://scenes/main.tscn").instantiate()
	main.settings_path = "user://capture_stages_settings.cfg"
	DirAccess.remove_absolute(
		ProjectSettings.globalize_path(main.settings_path))
	add_child(main)
	if main.music != null:
		main.music.stop()
	main.update_checker.auto_check = false
	main.p1_id = "zeton"
	main.com_id = "kaji"
	main.stage_id = "china"
	main._sync_menu_settings()
	main.main_menu.open_screen("stage")


func _process(delta: float) -> void:
	t += delta
	match step:
		0:
			if t >= 1.2:
				step = 1
				_shot("pilih-latar-china")
		1:
			if t >= 1.8:
				step = 2
				main.stage_id = "kota"
				main._sync_menu_settings()
				main.main_menu.open_screen("stage")
		2:
			if t >= 2.8:
				step = 3
				_shot("pilih-latar-kota")
		3:
			if t >= 3.4:
				step = 4
				main.main_menu.open_screen("character")
		4:
			if t >= 4.4:
				step = 5
				_shot("pilih-petarung-zeton")
		5:
			if t >= 5.0:
				step = 6
				main.stage_id = "china"
				main.show_arena()
				if main.music != null:
					main.music.stop()
		6:
			if t >= 6.2:
				step = 7
				_shot("arena-kota-china-zeton-kaji")
		7:
			if t >= 6.8:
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
