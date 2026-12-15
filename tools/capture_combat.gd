extends Node
## Capture v0.6: arena tombol kombat Kaji, momen pukulan + angka
## damage, tombol Zeno dengan cooldown berjalan, tombol Yui +
## ultimate, layar pemenang K.O.
## Run under a display (or Xvfb):
##   godot --path . res://tools/capture_combat.tscn

var main: Node2D
var t := 0.0
var step := 0


func _ready() -> void:
	main = preload("res://scenes/main.tscn").instantiate()
	main.settings_path = "user://capture_combat_settings.cfg"
	DirAccess.remove_absolute(
		ProjectSettings.globalize_path(main.settings_path))
	add_child(main)
	main.update_checker.auto_check = false
	_arena("kaji", "udin", "arena")


func _arena(p1: String, com: String, stage: String) -> void:
	main.p1_id = p1
	main.com_id = com
	main.stage_id = stage
	main.round_time = 60
	main.round_count = 3
	main.show_arena()
	main.ai_enabled = false
	if main.music != null:
		main.music.stop()
	main.player.position = Vector2(700, main.FLOOR_Y)
	main.player.facing = 1
	main.opponent.position = Vector2(1040, main.FLOOR_Y)
	main.opponent.standalone_facing = -1
	main.opponent_label.position.x = 988.0


func _process(delta: float) -> void:
	t += delta
	match step:
		0:
			if t >= 0.9:
				step = 1
				_shot("arena-kombat-kaji")
		1:
			if t >= 1.2:
				step = 2
				main.start_attack("p1", "tebas")
		2:
			if t >= 1.48:  # tepat setelah pukulan mengenai
				step = 3
				_shot("arena-kombat-pukulan")
		3:
			if t >= 2.2:
				step = 4
				_arena("zeno", "yui", "jepang")
				main.opponent.position.x = 1120.0
				main.opponent_label.position.x = 1068.0
		4:
			if t >= 2.7:
				step = 5
				main.start_attack("p1", "injakan_api")
		5:
			if t >= 4.35:  # serangan selesai, cooldown berjalan
				step = 6
				_shot("arena-kombat-zeno-cooldown")
		6:
			if t >= 5.0:
				step = 7
				_arena("yui", "zeton", "china")
		7:
			if t >= 5.9:
				step = 8
				_shot("arena-kombat-yui")
		8:
			if t >= 6.5:
				step = 9
				_arena("kaji", "udin", "arena")
				main.wins["p1"] = 1
				main.current_round = 2
				main.hp["com"] = 40
		9:
			if t >= 7.0:
				step = 10
				main.start_attack("p1", "tebas")
		10:
			if t >= 8.1:  # K.O. + figur jatuh + layar WINNER
				step = 11
				_shot("arena-kombat-winner")
		11:
			if t >= 8.7:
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
