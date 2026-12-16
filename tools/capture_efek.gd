extends Node
## Capture v0.9: momen efek kombat per karakter (jejak, popup,
## api, ghost, gelombang tanah) untuk dibandingkan dengan promosi.
## Run under a display (or Xvfb):
##   godot --path . res://tools/capture_efek.tscn

var main: Node2D
var t := 0.0
var step := 0


func _ready() -> void:
	main = preload("res://scenes/main.tscn").instantiate()
	main.settings_path = "user://capture_efek_settings.cfg"
	DirAccess.remove_absolute(
		ProjectSettings.globalize_path(main.settings_path))
	add_child(main)
	main.update_checker.auto_check = false
	_arena("kaji", "udin", "arena", 340.0)


func _arena(p1: String, com: String, stage: String,
		dist: float) -> void:
	main.p1_id = p1
	main.com_id = com
	main.stage_id = stage
	main.round_time = 60
	main.round_count = 3
	main.show_arena()
	main.ai_enabled = false
	if main.music != null:
		main.music.stop()
	main.player.position = Vector2(650, main.FLOOR_Y)
	main.player.facing = 1
	main.opponent.position = Vector2(650.0 + dist, main.FLOOR_Y)
	main.opponent.standalone_facing = -1
	main.opponent_label.position.x = main.opponent.position.x - 52.0


func _process(delta: float) -> void:
	t += delta
	match step:
		0:
			if t >= 0.50:
				step = 1
				main.start_attack("p1", "tebas_berat")
		1:
			if t >= 1.18:
				step = 2
				_shot("efek-kaji-tebas-berat")
		2:
			if t >= 1.70:
				step = 3
				_arena("udin", "kaji", "kota", 210.0)
		3:
			if t >= 2.05:
				step = 4
				main.start_attack("p1", "uppercut")
		4:
			if t >= 2.68:
				step = 5
				_shot("efek-udin-uppercut")
		5:
			if t >= 3.10:
				step = 6
				_arena("zeno", "yui", "jepang", 520.0)
		6:
			if t >= 3.45:
				step = 7
				main.start_attack("p1", "semburan_api")
		7:
			if t >= 4.75:
				step = 8
				_shot("efek-zeno-semburan")
		8:
			if t >= 5.40:
				step = 9
				_arena("zeno", "kaji", "arena", 300.0)
		9:
			if t >= 5.75:
				step = 10
				main.start_attack("p1", "cengkeraman_api")
		10:
			if t >= 6.45:
				step = 11
				_shot("efek-zeno-cengkeraman")
		11:
			if t >= 7.10:
				step = 12
				_arena("yui", "zeton", "china", 360.0)
		12:
			if t >= 7.45:
				step = 13
				main.start_attack("p1", "nukitsuke")
		13:
			if t >= 8.35:
				step = 14
				_shot("efek-yui-nukitsuke")
		14:
			if t >= 9.00:
				step = 15
				_arena("yui", "kaji", "arena", 500.0)
		15:
			if t >= 9.35:
				step = 16
				main.start_attack("p1", "tebasan_kilat")
		16:
			if t >= 13.25:
				step = 17
				_shot("efek-yui-tebasan-kilat")
		17:
			if t >= 13.90:
				step = 18
				_arena("zeton", "kaji", "china", 430.0)
		18:
			if t >= 14.25:
				step = 19
				main.start_attack("p1", "hantaman_tanah")
		19:
			if t >= 15.55:
				step = 20
				_shot("efek-zeton-hantaman-tanah")
		20:
			if t >= 16.20:
				step = 21
				_arena("zeton", "udin", "arena", 240.0)
		21:
			if t >= 16.55:
				step = 22
				main.start_attack("p1", "bantingan")
		22:
			if t >= 17.48:
				step = 23
				_shot("efek-zeton-bantingan")
		23:
			if t >= 18.10:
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
