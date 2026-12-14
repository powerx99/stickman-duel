extends Node
## Capture: popup cek update (data contoh) di atas arena + kontrol sentuh.
## Run under a display (or Xvfb): godot --path . res://tools/capture_update.tscn

var t := 0.0
var done := false


func _ready() -> void:
	var main: Node2D = preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	if main.music != null:
		main.music.stop()
	main.update_checker.auto_check = false
	main.update_checker.show_update_popup("0.3",
		"Contoh catatan rilis: karakter kedua dan arena baru.")


func _process(delta: float) -> void:
	t += delta
	if t >= 1.0 and not done:
		done = true
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var dir := OS.get_environment("HOME") \
			+ "/workspace/your_files/image/godot"
		DirAccess.make_dir_recursive_absolute(dir)
		var path := dir + "/cek-update.png"
		var err := img.save_png(path)
		print("SHOT cek-update -> %s (err=%d, %dx%d)"
			% [path, err, img.get_width(), img.get_height()])
		get_tree().quit()
