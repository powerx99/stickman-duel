extends Node
## Capture v0.7: desain karakter disamakan dengan promosi —
## layar pilih petarung (potret pixel), arena Kaji vs Udin,
## Yui vs Zeno di Desa Jepang, Zeton vs Kaji di Kota China,
## Yui dekat (baju pixel), Zeno aura, Zeton lengan otot.
## Run under a display (or Xvfb):
##   godot --path . res://tools/capture_design.tscn

var main: Node2D
var t := 0.0
var step := 0


func _ready() -> void:
	main = preload("res://scenes/main.tscn").instantiate()
	main.settings_path = "user://capture_design_settings.cfg"
	DirAccess.remove_absolute(
		ProjectSettings.globalize_path(main.settings_path))
	add_child(main)
	main.update_checker.auto_check = false
	if main.music != null:
		main.music.stop()
	main.p1_id = "yui"
	main.com_id = "zeno"
	main.stage_id = "jepang"
	main.round_time = 60
	main.round_count = 3
	main._sync_menu_settings()
	main.main_menu.open_screen("character")


func _arena(p1: String, com: String, stage: String,
		p1x: float = 700.0, comx: float = 1080.0) -> void:
	main.p1_id = p1
	main.com_id = com
	main.stage_id = stage
	main.round_time = 60
	main.round_count = 3
	main.show_arena()
	main.ai_enabled = false
	if main.music != null:
		main.music.stop()
	main.player.position = Vector2(p1x, main.FLOOR_Y)
	main.player.facing = 1
	main.opponent.position = Vector2(comx, main.FLOOR_Y)
	main.opponent.standalone_facing = -1
	main.opponent_label.position.x = comx - 52.0


func _process(delta: float) -> void:
	t += delta
	match step:
		0:
			if t >= 1.2:
				step = 1
				_shot("desain-pilih-petarung")
		1:
			if t >= 1.8:
				step = 2
				_arena("kaji", "udin", "arena")
		2:
			if t >= 2.8:
				step = 3
				_shot("desain-kaji-udin")
		3:
			if t >= 3.4:
				step = 4
				_arena("yui", "zeno", "jepang")
		4:
			if t >= 4.6:
				step = 5
				_shot("desain-yui-zeno")
		5:
			if t >= 5.2:
				step = 6
				_arena("zeton", "kaji", "china")
		6:
			if t >= 6.4:
				step = 7
				_shot("desain-zeton-kaji")
		7:
			if t >= 7.0:
				step = 8
				_arena("yui", "udin", "kota", 860.0, 1420.0)
		8:
			if t >= 8.2:
				step = 9
				_shot("desain-yui-kota")
		9:
			if t >= 8.8:
				step = 10
				_arena("zeno", "zeton", "arena", 760.0, 1180.0)
		10:
			if t >= 10.0:
				step = 11
				_shot("desain-zeno-zeton")
		11:
			if t >= 10.6:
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
