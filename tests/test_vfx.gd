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

	# Combat FX v0.9: semua jenis efek promo spawn, dibatasi, bersih.
	var cfx = main.combat_fx
	cfx.clear_all()
	cfx.slash_arc(Vector2(960, 660), 1, Color("#7fd8ff"))
	cfx.streak(Vector2(960, 660), Vector2.RIGHT, Color("#ffd166"))
	cfx.fist_trail(Vector2(960, 660), 1, Color("#ff5a36"))
	cfx.burst(Vector2(960, 660), Color("#ff6a1a"), 20, 700.0, "ember")
	cfx.ring(Vector2(960, 660), Color("#35a2ff"), 160.0)
	cfx.ghost_trail(Vector2(700, 920), Vector2(1100, 920), 1,
		Color("#ffd23f"))
	cfx.flames(Vector2(960, 920), Color("#ff3b30"), 0.6)
	cfx.charge(Vector2(760, 920), 1, Color("#ff3b30"), 0.8)
	cfx.glint(Vector2(960, 620), Color("#ffd166"))
	cfx.slash_line(Vector2(960, 660), 1, Color("#ff7a1a"))
	cfx.crack(Vector2(960, 920), 1, Color("#7fd0ff"))
	cfx.ground_wave(Vector2(700, 920), 1, Color("#ff7a1a"), 560.0,
		"fire")
	cfx.ground_wave(Vector2(700, 920), 1, Color("#ffb03a"), 560.0,
		"dust")
	cfx.fire_breath(Vector2(760, 568), 1, 800.0)
	cfx.block_shield(Vector2(1060, 680), -1, Color("#7fd8ff"))
	cfx.screen_flash(Color.WHITE, 0.15)
	cfx.damage_number(Vector2(1060, 468), 300, Color("#ffd23f"), true)
	var kinds: Array = cfx.fx_kinds()
	_check("combat fx all kinds spawn", kinds.size() == 17
		and "arc" in kinds and "ghost" in kinds
		and "flames" in kinds and "breath" in kinds
		and "crack" in kinds and "line" in kinds,
		"kinds=%s" % str(kinds))
	for i in range(140):
		cfx.burst(Vector2(960, 660), Color.WHITE, 10, 500.0)
	_check("combat fx capped for phone", cfx.fx_count() <= cfx.MAX_FX,
		"count=%d" % cfx.fx_count())
	await _seconds(1.3)
	_check("combat fx all expire", cfx.fx_count() == 0,
		"count=%d" % cfx.fx_count())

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
