extends Node
## Scripted VFX test: spawns hit flash / impact / shockwave (directly and
## via the demo triggers), asserts they appear, the figure flashes and
## recovers, and every effect frees itself. Printed numbers, headless.
## Run: godot --headless --path . res://tests/test_vfx.tscn

const VFX := preload("res://scripts/vfx.gd")

var failures := 0


func _ready() -> void:
	var main: Node2D = preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.show_arena()  # game opens on the menu; START first
	main.ai_enabled = false  # tes gerak: COM jangan ikut campur
	await _frames(10)
	var figure: Node2D = main.player.get_node("Figure")
	var base := _vfx_count()
	_check("no effects at start", base == 0, "count=%d" % base)

	# Hit flash via demo trigger: effect spawns, figure flashes.
	main.demo_hit_flash()
	await _frames(2)
	_check("hit flash spawns + figure flashing",
		_vfx_count() == base + 1 and figure.is_flashing(),
		"count=%d flashing=%s" % [_vfx_count(), figure.is_flashing()])
	await _seconds(0.45)
	_check("hit flash freed + figure recovered",
		_vfx_count() == base and not figure.is_flashing(),
		"count=%d flashing=%s" % [_vfx_count(), figure.is_flashing()])

	# Impact + shockwave spawned directly through the VFX API.
	VFX.impact(main, Vector2(1100, 620), Vector2.RIGHT)
	VFX.shockwave(main, Vector2(960, 920))
	await _frames(2)
	_check("impact + shockwave spawn", _vfx_count() == base + 2,
		"count=%d" % _vfx_count())
	await _seconds(1.1)
	_check("impact + shockwave freed", _vfx_count() == base,
		"count=%d" % _vfx_count())

	# Heavy demo: three effects at once plus camera shake, all clean up.
	main.demo_heavy()
	await _frames(2)
	_check("heavy spawns 3 effects + shake",
		_vfx_count() == base + 3 and main._shake > 1.0,
		"count=%d shake=%.1f" % [_vfx_count(), main._shake])
	await _seconds(1.6)
	_check("heavy effects freed + shake settled",
		_vfx_count() == base and main._shake == 0.0,
		"count=%d shake=%.2f" % [_vfx_count(), main._shake])

	# Spam: 20 mixed effects, all must clean up (no leaks).
	for i in range(20):
		match i % 3:
			0:
				VFX.hit_flash(main, Vector2(960, 600))
			1:
				VFX.impact(main, Vector2(960, 600), Vector2.LEFT)
			2:
				VFX.shockwave(main, Vector2(960, 920), VFX.DEFAULT_COLOR, 0.7)
	await _frames(2)
	var spammed := _vfx_count()
	await _seconds(1.6)
	_check("20 spammed effects all freed",
		spammed == base + 20 and _vfx_count() == base,
		"spawned=%d after=%d" % [spammed, _vfx_count()])

	print("TEST RESULT: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _vfx_count() -> int:
	return get_tree().get_nodes_in_group("vfx").size()


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame


func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _check(name: String, ok: bool, detail: String) -> void:
	print("%s %s — %s" % ["PASS" if ok else "FAIL", name, detail])
	if not ok:
		failures += 1
