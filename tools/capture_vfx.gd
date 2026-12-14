extends Node
## Scripted VFX demo/capture: hit flash -> impact -> shockwave -> heavy.
## Saves a screenshot mid-burst for each effect; also used with
## --write-movie for the demo video.
## Run under a display (or Xvfb): godot --path . res://tools/capture_vfx.tscn

var main: Node2D
var t := 0.0
var done := {}


func _ready() -> void:
	main = preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.show_arena()  # demo arena; game opens on the menu


func _process(delta: float) -> void:
	t += delta
	# Timeline (seconds). Effects fired via the same demo triggers the
	# 1/2/3/4 keys and touch buttons use.
	_at(0.7, "flash", func() -> void: main.demo_hit_flash())
	_shot(0.78, "vfx-hit-flash")          # ~0.08 s into the 0.20 s burst
	_at(1.5, "impact", func() -> void: main.demo_impact())
	_shot(1.63, "vfx-impact")             # sparks mid-flight
	_at(2.5, "shock", func() -> void: main.demo_shockwave())
	_shot(2.82, "vfx-shockwave")          # ring well expanded
	_at(3.7, "heavy", func() -> void: main.demo_heavy())
	_shot(3.95, "vfx-heavy")
	_at(5.0, "flash2", func() -> void: main.demo_hit_flash())
	_at(5.6, "impact2", func() -> void: main.demo_impact())
	if t >= 6.4:
		get_tree().quit()


func _at(at: float, name: String, action: Callable) -> void:
	if t >= at and not done.has(name):
		done[name] = true
		action.call()


func _shot(at: float, name: String) -> void:
	if t >= at and not done.has(name):
		done[name] = true
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var dir := OS.get_environment("HOME") + "/workspace/your_files/image/godot"
		DirAccess.make_dir_recursive_absolute(dir)
		var path := dir + "/" + name + ".png"
		var err := img.save_png(path)
		print("SHOT %s -> %s (err=%d, %dx%d)" % [name, path, err, img.get_width(), img.get_height()])
