extends Node
## Scripted controller test: simulates input actions headlessly and asserts
## movement, jump, crouch and boundary behaviour with printed numbers.
## Run: godot --headless --path . res://tests/test_controller.tscn

var failures := 0


func _ready() -> void:
	var main: Node2D = preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.show_arena()  # game opens on the menu; START first
	main.ai_enabled = false  # tes gerak: COM jangan ikut campur
	await _frames(10)
	var p: CharacterBody2D = main.player
	var floor_y: float = main.FLOOR_Y

	_check("spawn grounded on floor", p.is_on_floor() and absf(p.position.y - floor_y) < 2.0,
		"y=%.1f floor=%.1f" % [p.position.y, floor_y])

	# Walk right for 1 second.
	var x0 := p.position.x
	Input.action_press("move_right")
	await _frames(60)
	var walk_dx := p.position.x - x0
	var top_speed := p.velocity.x
	_check("walk right 1s moves ~480-540px", walk_dx > 420.0 and walk_dx < 560.0,
		"dx=%.1f top_speed=%.1f facing=%d" % [walk_dx, top_speed, p.facing])
	Input.action_release("move_right")
	await _frames(30)
	_check("stops after release", absf(p.velocity.x) < 1.0,
		"vx=%.2f" % p.velocity.x)

	# Jump: leaves ground, rises, lands back.
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	var min_y := p.position.y
	var airborne := false
	for i in range(90):
		await get_tree().physics_frame
		min_y = minf(min_y, p.position.y)
		if not p.is_on_floor():
			airborne = true
	_check("jump rises and lands", airborne and floor_y - min_y > 180.0
		and p.is_on_floor() and absf(p.position.y - floor_y) < 2.0,
		"apex_height=%.1f landed_y=%.1f" % [floor_y - min_y, p.position.y])

	# Crouch: state on, and cannot move while crouching.
	var cx := p.position.x
	Input.action_press("crouch")
	Input.action_press("move_right")
	await _frames(40)
	_check("crouch blocks movement", p.crouching and absf(p.position.x - cx) < 1.0,
		"crouching=%s dx=%.2f" % [p.crouching, p.position.x - cx])
	Input.action_release("crouch")
	Input.action_release("move_right")
	await _frames(10)

	# Boundary: hold left 6 seconds, must clamp at the left wall.
	Input.action_press("move_left")
	await _frames(360)
	Input.action_release("move_left")
	_check("left wall clamp", p.position.x > main.WALL_L and p.position.x < main.WALL_L + 90.0,
		"x=%.1f wall=%.1f facing=%d" % [p.position.x, main.WALL_L, p.facing])

	print("TEST RESULT: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame


func _check(name: String, ok: bool, detail: String) -> void:
	print("%s %s — %s" % ["PASS" if ok else "FAIL", name, detail])
	if not ok:
		failures += 1
