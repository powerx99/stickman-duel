extends Node
## Mocap idle + jump test: standing plays the idle clip in real time
## (feet planted, subtle sway), jumping plays the jump clip synced
## to the physics arc (takeoff frame at jump start, clip apex near
## physics apex, touchdown frame at landing, absorb/recover after),
## and crouch blends the mocap deep-crouch clip over the top.
## Run: godot --headless --path . res://tests/test_idle_jump.tscn

var failures := 0


func _ready() -> void:
	var main: Node2D = preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.show_arena()  # game opens on the menu; START first
	main.ai_enabled = false  # tes gerak: COM jangan ikut campur
	await _frames(10)
	var p: CharacterBody2D = main.player
	var fig: Node2D = p.figure
	var floor_y: float = main.FLOOR_Y

	# --- Idle: standing still, no walk/jump/crouch weight, idle
	# phase advancing at clip fps, feet on the ground.
	var idle0: float = fig.idle_phase
	var hip0: Vector2 = fig.joint_world("hip")
	await _frames(60)  # 1 s
	var idle_adv: float = fig.idle_phase - idle0
	var toe_y: float = maxf(fig.joint_world("toe_near").y,
		fig.joint_world("toe_far").y)
	_check("idle mocap plays in real time",
		fig.walk_weight == 0.0 and fig.jump_weight == 0.0
		and fig.crouch_weight == 0.0
		and absf(idle_adv - fig._idle.fps) < 2.0,
		"idle_phase +%.1f frames in 1s (clip %.0f fps), weights w=%.2f j=%.2f c=%.2f"
		% [idle_adv, fig._idle.fps, fig.walk_weight, fig.jump_weight,
			fig.crouch_weight])
	_check("idle feet planted on floor",
		absf(toe_y - floor_y) < 12.0 and p.is_on_floor(),
		"lowest toe y=%.1f floor=%.1f hip moved %.1fpx in 1s (sway)"
		% [toe_y, floor_y, fig.joint_world("hip").distance_to(hip0)])

	# --- Jump: phase follows vertical velocity.
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	var phase_start := -1.0
	var phase_apex := -1.0
	var min_y := p.position.y
	var saw_airborne := false
	var phase_land := -1.0
	for i in range(120):
		await get_tree().physics_frame
		if not p.is_on_floor():
			saw_airborne = true
			if phase_start < 0.0:
				phase_start = fig.jump_phase
			if p.position.y < min_y:
				min_y = p.position.y
				phase_apex = fig.jump_phase
		elif saw_airborne and phase_land < 0.0:
			phase_land = fig.jump_phase
	_check("jump clip syncs to physics arc",
		saw_airborne and phase_start >= fig.JUMP_TAKEOFF_FRAME
		and phase_start < fig.JUMP_TAKEOFF_FRAME + 3.0
		and phase_apex > 25.0 and phase_apex < 30.0
		and phase_land >= fig.JUMP_TOUCHDOWN_FRAME - 1.0
		and phase_land < fig.JUMP_TOUCHDOWN_FRAME + 3.0,
		"phase takeoff=%.1f apex=%.1f (clip apex 28) touchdown=%.1f, apex height=%.0fpx"
		% [phase_start, phase_apex, phase_land, floor_y - min_y])
	_check("jump weight full while airborne, lands on floor",
		p.is_on_floor() and absf(p.position.y - floor_y) < 2.0,
		"landed y=%.1f floor=%.1f" % [p.position.y, floor_y])

	# Landing absorb/recover plays out, then back to pure idle.
	await _frames(60)
	_check("landing recover finishes back to idle",
		fig.jump_weight == 0.0 and fig.jump_phase >= fig.JUMP_RECOVER_FRAME - 1.0,
		"jump_weight=%.2f jump_phase=%.1f" % [fig.jump_weight, fig.jump_phase])

	# --- Crouch: mocap deep-crouch clip blends over mocap idle,
	# head clearly lower than standing, feet planted, clip looping
	# in real time.
	var idle_head_y: float = fig.joint_world("head").y
	Input.action_press("crouch")
	await _frames(30)
	var crouch_hip_y: float = fig.joint_world("hip").y
	var crouch_head_y: float = fig.joint_world("head").y
	var crouch_toe_y: float = maxf(fig.joint_world("toe_near").y,
		fig.joint_world("toe_far").y)
	var crouch_phase0: float = fig.crouch_phase
	await _frames(30)  # 0.5 s held
	var crouch_adv: float = fig.crouch_phase - crouch_phase0
	_check("crouch blends mocap deep crouch in",
		p.crouching and fig.crouch_weight > 0.99
		and crouch_hip_y > floor_y - 130.0
		and crouch_head_y > idle_head_y + 100.0
		and absf(crouch_toe_y - floor_y) < 12.0
		and absf(crouch_adv - fig._crouch.fps * 0.5) < 2.0,
		"crouch_weight=%.2f hip y=%.0f head y=%.0f (idle %.0f) toe y=%.1f phase +%.1f in 0.5s"
		% [fig.crouch_weight, crouch_hip_y, crouch_head_y,
			idle_head_y, crouch_toe_y, crouch_adv])
	Input.action_release("crouch")
	await _frames(30)
	_check("crouch blends back out to idle",
		fig.crouch_weight == 0.0 and not p.crouching,
		"crouch_weight=%.2f" % fig.crouch_weight)

	# --- Jump while walking left: mirroring + sync still hold.
	Input.action_press("move_left")
	await _frames(40)
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	var left_air := false
	var left_weight := 0.0
	for i in range(90):
		await get_tree().physics_frame
		if not p.is_on_floor():
			left_air = true
			left_weight = maxf(left_weight, fig.jump_weight)
	Input.action_release("move_left")
	_check("jump while walking left mirrors and syncs",
		left_air and p.facing == -1 and left_weight > 0.99
		and p.is_on_floor(),
		"facing=%d max jump_weight airborne=%.2f" % [p.facing, left_weight])

	print("TEST RESULT: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame


func _check(name: String, ok: bool, detail: String) -> void:
	print("%s %s — %s" % ["PASS" if ok else "FAIL", name, detail])
	if not ok:
		failures += 1
