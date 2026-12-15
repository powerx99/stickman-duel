extends Node
## Touch controller test: feeds synthetic multi-touch events into
## scripts/touch_controls.gd and asserts the player flags and movement.
## Key case: hold right with finger 0, tap jump with finger 1 at the
## same time (multi-touch), slide finger 0 to the left button, release.
## Run: godot --headless --path . res://tests/test_touch.tscn

var failures := 0
var tc: Control
var p: CharacterBody2D


func _ready() -> void:
	var main: Node2D = preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.show_arena()  # game opens on the menu; START first
	main.ai_enabled = false  # tes gerak: COM jangan ikut campur
	await _frames(10)
	p = main.player
	tc = main.touch_controls
	p.position.x = 700.0

	# Finger 0 holds right: Kaji walks right.
	_touch(0, Vector2(455, 875), true)
	await _frames(30)
	_check("hold right walks", p.touch_right and p.velocity.x > 300.0,
		"touch_right=%s vx=%.0f" % [p.touch_right, p.velocity.x])

	# Finger 1 taps LOMPAT while finger 0 still holds right.
	_touch(1, Vector2(1735, 845), true)
	await _frames(3)
	var airborne := not p.is_on_floor()
	_touch(1, Vector2(1735, 845), false)
	_check("multi-touch jump while holding right",
		airborne and p.touch_right and not p.touch_jump,
		"airborne=%s touch_right=%s touch_jump=%s"
		% [airborne, p.touch_right, p.touch_jump])
	await _frames(70)  # land again

	# Slide finger 0 from right button to left button without lifting.
	_drag(0, Vector2(185, 875))
	await _frames(5)
	_check("slide switches direction",
		p.touch_left and not p.touch_right and p.facing == -1,
		"touch_left=%s touch_right=%s facing=%d"
		% [p.touch_left, p.touch_right, p.facing])
	_touch(0, Vector2(185, 875), false)
	await _frames(30)
	_check("release stops", not p.touch_left and absf(p.velocity.x) < 1.0,
		"touch_left=%s vx=%.2f" % [p.touch_left, p.velocity.x])

	# JONGKOK hold: crouches and blocks movement.
	_touch(2, Vector2(1610, 600), true)
	_touch(3, Vector2(455, 875), true)
	await _frames(20)
	_check("crouch button crouches, blocks walk",
		p.crouching and absf(p.velocity.x) < 1.0,
		"crouching=%s vx=%.2f" % [p.crouching, p.velocity.x])
	_touch(2, Vector2(1610, 600), false)
	_touch(3, Vector2(455, 875), false)

	# Touching empty screen presses nothing.
	_touch(4, Vector2(960, 400), true)
	await _frames(3)
	_check("empty area presses nothing",
		not (p.touch_left or p.touch_right or p.touch_jump or p.touch_crouch),
		"flags all false")
	_touch(4, Vector2(960, 400), false)

	print("TEST RESULT: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _touch(index: int, pos: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = pos
	ev.pressed = pressed
	tc._input(ev)


func _drag(index: int, pos: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = index
	ev.position = pos
	tc._input(ev)


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame


func _check(name: String, ok: bool, detail: String) -> void:
	print("%s %s — %s" % ["PASS" if ok else "FAIL", name, detail])
	if not ok:
		failures += 1
