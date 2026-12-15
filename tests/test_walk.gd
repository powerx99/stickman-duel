extends Node
## Mocap walk test: blend in/out, phase advancing with ground distance,
## and planted-foot slide at constant speed (world x of the support
## toe should stay put while that foot is down).
## Run: godot --headless --path . res://tests/test_walk.tscn

var failures := 0


func _ready() -> void:
	var main: Node2D = preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	main.show_arena()  # game opens on the menu; START first
	main.ai_enabled = false  # tes gerak: COM jangan ikut campur
	main.opponent.position.x = 1750.0  # jauh dari jalur ukur jalan
	await _frames(10)
	var p: CharacterBody2D = main.player
	var fig: Node2D = p.figure

	_check("starts in mocap idle", fig.walk_weight == 0.0,
		"weight=%.2f" % fig.walk_weight)

	# Walk right: blend in, reach top speed, then measure over 2 s.
	Input.action_press("move_right")
	await _frames(60)
	_check("blend reaches full mocap walk", fig.walk_weight > 0.99
		and absf(p.velocity.x - 540.0) < 1.0,
		"weight=%.2f vx=%.1f" % [fig.walk_weight, p.velocity.x])

	# Teleport back left (velocity kept) so the 2 s measurement at top
	# speed does not hit the right wall.
	p.position.x = 250.0
	await _frames(2)
	var x0 := p.position.x
	var phase0: float = fig.walk_phase
	# Track each toe's world x during its support intervals.
	var slide := {"toe_near": 0.0, "toe_far": 0.0}
	var anchor := {"toe_near": null, "toe_far": null}
	var support := {"toe_near": "L", "toe_far": "R"}  # near leg = clip legL
	for i in range(120):
		await get_tree().physics_frame
		for toe in slide:
			if fig._walk.foot_down(support[toe], fig.walk_phase):
				var wx: float = fig.joint_world(toe).x
				if anchor[toe] == null:
					anchor[toe] = wx
				slide[toe] = maxf(slide[toe], absf(wx - anchor[toe]))
			else:
				anchor[toe] = null
	var dist := p.position.x - x0
	var frames_advanced: float = fig.walk_phase - phase0
	var expected: float = dist / (fig._walk.speed * fig.WALK_SCALE)
	_check("phase advances with ground distance",
		absf(frames_advanced - expected) < 1.5,
		"dist=%.1fpx phase +%.1f frames, expected %.1f (%.2fx real time)"
		% [dist, frames_advanced, expected,
			frames_advanced / 2.0 / fig._walk.fps])
	_check("planted toe slide small at constant speed",
		slide["toe_near"] < 6.0 and slide["toe_far"] < 6.0,
		"max drift near=%.2fpx far=%.2fpx over 2s" % [slide["toe_near"], slide["toe_far"]])

	# Stop: blend back to mocap idle.
	Input.action_release("move_right")
	await _frames(45)
	_check("blend back to idle after stop", fig.walk_weight == 0.0
		and absf(p.velocity.x) < 1.0,
		"weight=%.2f vx=%.2f" % [fig.walk_weight, p.velocity.x])

	# Walk left: facing flips, mocap mirrors, phase still advances
	# (phase re-snaps to the passing pose when a walk starts from idle,
	# so measure advance after the first half second).
	Input.action_press("move_left")
	await _frames(30)
	var phase1: float = fig.walk_phase
	await _frames(30)
	_check("walk left mirrors mocap", p.facing == -1 and fig.walk_weight > 0.99
		and fig.walk_phase > phase1 + 20.0,
		"facing=%d weight=%.2f phase +%.1f" % [p.facing, fig.walk_weight,
			fig.walk_phase - phase1])
	Input.action_release("move_left")

	print("TEST RESULT: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(1 if failures > 0 else 0)


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame


func _check(name: String, ok: bool, detail: String) -> void:
	print("%s %s — %s" % ["PASS" if ok else "FAIL", name, detail])
	if not ok:
		failures += 1
