extends Node2D
## Kaji: white stickman, round head outline, two-segment limbs, darker
## far-side limbs (per stickman_character sheet proportions: head radius
## 30, torso 140, upper arm 62, forearm 58; legs 78+78 chosen here).
## Origin is at the feet, ground level.
##
## Poses: standing idle, walking, jumping and crouching all play the
## real CMU motion-capture clips from the stickman motion library
## (the same data as the city-walker stickman): idle CMU 77_02, walk
## CMU 16_15, jump-in-place CMU 16_01, deep crouch CMU 77_09 (same
## subject/yaw as idle), exported to data/*_clip.json and played via
## scripts/mocap_clip.gd. Poses blend over a few frames between
## states. Walk phase advances with ground distance so the planted
## foot does not slide: one clip frame per (clip speed x scale) px
## travelled, at any controller speed. Idle plays in real time.
## Jump phase is synced to the physics arc (see _update_anim).

const S := 1.15               # sheet units -> screen px (~400 px tall fighter)
const HEAD_R := 30.0 * S
const TORSO := 140.0 * S
const UPPER_ARM := 62.0 * S
const FOREARM := 58.0 * S
const THIGH := 78.0 * S
const SHIN := 78.0 * S
const LINE_W := 13.0

const COL_NEAR := Color(0.96, 0.96, 0.95)        # Kaji white
const COL_FAR := Color(0.55, 0.58, 0.64)         # far-side limbs, darker
const COL_HEAD_FILL := Color(0.07, 0.08, 0.11)   # dark inside the head outline

# Mocap clips: clip px (figure ~420 tall at scale 1) -> Godot px,
# chosen so Kaji keeps his current height. Ground px per walk clip
# frame is then clip.speed * MOCAP_SCALE (~7.7 px), so at the
# controller's 540 px/s top speed the walk plays ~2.34x real time:
# a brisk walk, feet planted. Idle/jump use the same scale so the
# figure does not change size between states.
const MOCAP_SCALE := 1.05
const WALK_SCALE := MOCAP_SCALE  # name kept for tests
const BLEND_IN := 0.13        # seconds to blend into walk/jump/crouch
const BLEND_OUT := 0.16       # seconds to blend back out
const WALK_START_PHASE := 12.0  # clip frame, legs passing (feet together)

# Jump clip (66 frames @30fps) anatomy, read from the data: frames
# 0-20 crouch anticipation (feet planted), 21 takeoff, 28 apex,
# 34-35 touchdown, 36-40 landing absorb crouch, 41-50 recover to
# standing, 51-65 quiet stand. Controller physics jumps instantly
# (no anticipation delay), so playback starts at takeoff and the
# airborne span is mapped onto the physics arc by vertical velocity;
# the absorb/recover span then plays in real time after touchdown.
const JUMP_TAKEOFF_FRAME := 20.0    # full extension, arms swinging up
const JUMP_TOUCHDOWN_FRAME := 35.0  # feet back on the ground
const JUMP_RECOVER_FRAME := 50.0    # standing again
# Controller jump velocity magnitude (player.gd JUMP_VELOCITY); the
# arc maps vy -1180..+1180 onto takeoff..touchdown frames, so clip
# apex (frame ~27.5) lands on physics apex (vy = 0).
const JUMP_VY := 1180.0

const MocapClip := preload("res://scripts/mocap_clip.gd")

var player: CharacterBody2D  # set by main.gd

# Animation state, exposed for tests.
var walk_weight := 0.0        # 0 = not walking, 1 = full mocap walk
var walk_phase := 0.0         # walk clip time in frames
var idle_phase := 0.0         # idle clip time in frames (loops)
var jump_weight := 0.0        # 0 = not jumping, 1 = full mocap jump
var jump_phase := 0.0         # jump clip time in frames
var crouch_weight := 0.0      # 0 = not crouching, 1 = full mocap crouch
var crouch_phase := 0.0       # crouch clip time in frames (loops)

var _idle = MocapClip.new("res://data/idle_clip.json")
var _walk = MocapClip.new("res://data/walk_clip.json")
var _jump = MocapClip.new("res://data/jump_clip.json")
var _crouch = MocapClip.new("res://data/crouch_clip.json")
var _was_grounded := true
var _landing := false         # playing the absorb/recover span
var _joints := {}             # last computed pose, local px, y down
var _near_t := {"arm_near": 1.0, "arm_far": 0.0, "leg_near": 1.0, "leg_far": 0.0}

# Optional hit flash (VFX): while _flash_left > 0 the whole figure is
# tinted toward _flash_color. Default off; combat/VFX code calls flash().
var _flash_color := Color(1, 1, 1)
var _flash_left := 0.0
var _flash_total := 0.001


func flash(col: Color, dur: float = 0.14) -> void:
	_flash_color = col
	_flash_left = dur
	_flash_total = maxf(dur, 0.001)
	queue_redraw()


func is_flashing() -> bool:
	return _flash_left > 0.0


## World position of a joint in the last computed pose (for tests).
func joint_world(name: String) -> Vector2:
	return global_transform * (_joints[name] as Vector2)


func _physics_process(delta: float) -> void:
	if _flash_left > 0.0:
		_flash_left -= delta
	if player != null:
		_update_anim(delta)
		_joints = _compute_pose()
	queue_redraw()


func _update_anim(delta: float) -> void:
	var grounded := player.is_on_floor()
	var speed := absf(player.velocity.x)
	var walking: bool = grounded and speed > 20.0 and not player.crouching

	# Idle clip always advances in real time (104 frames @30fps loop,
	# ~3.47 s of quiet standing sway), so blending back to standing
	# never pops to a frozen frame.
	idle_phase += delta * _idle.fps

	# Walk: phase from ground distance, planted feet stay planted.
	if walking and walk_weight == 0.0:
		walk_phase = WALK_START_PHASE
	walk_weight = move_toward(walk_weight, 1.0 if walking else 0.0,
		(1.0 / (BLEND_IN if walking else BLEND_OUT)) * delta)
	if walk_weight > 0.0:
		# Facing flips mirror the pose; phase keeps advancing.
		walk_phase += speed * delta / (_walk.speed * MOCAP_SCALE)

	# Jump: airborne phase mapped from vertical velocity onto the
	# clip's takeoff..touchdown span, so clip apex meets physics apex
	# and clip feet touch down as the body lands. After touchdown the
	# absorb/recover span plays in real time; moving off early fades
	# it out faster so walking is not held back by the landing pose.
	if not grounded:
		_landing = false
		var u := clampf((player.velocity.y + JUMP_VY) / (2.0 * JUMP_VY),
			0.0, 1.0)
		jump_phase = lerpf(JUMP_TAKEOFF_FRAME, JUMP_TOUCHDOWN_FRAME, u)
	elif not _was_grounded:
		_landing = true
		jump_phase = JUMP_TOUCHDOWN_FRAME
	if _landing:
		jump_phase += delta * _jump.fps
		if jump_phase >= JUMP_RECOVER_FRAME or player.crouching:
			_landing = false
	var jump_target := 1.0 if (not grounded or _landing) else 0.0
	var jump_rate := 1.0 / BLEND_IN if jump_target > jump_weight \
		else 1.0 / (0.10 if walking else BLEND_OUT)
	jump_weight = move_toward(jump_weight, jump_target, jump_rate * delta)
	_was_grounded = grounded

	# Crouch: mocap deep-crouch clip (25 frames @30fps loop, ~0.83 s
	# held duck) plays in real time and blends over everything.
	# Phase only advances while crouching/blending so re-entering
	# crouch does not pop to a random loop point mid-blend... it
	# resumes where it left off, which is fine for a held pose.
	if player.crouching or crouch_weight > 0.0:
		crouch_phase += delta * _crouch.fps
	crouch_weight = move_toward(crouch_weight,
		1.0 if player.crouching else 0.0,
		(1.0 / (BLEND_IN if player.crouching else BLEND_OUT)) * delta)


## Palette colour, pushed toward the flash colour while flashing
## (strongest at the start, easing back to normal).
func _tint(col: Color) -> Color:
	if _flash_left <= 0.0:
		return col
	var k := clampf(_flash_left / _flash_total, 0.0, 1.0) * 0.92
	return col.lerp(_flash_color, k)


## Blend chain: mocap idle is the base (standing), mocap walk over
## it, mocap jump over that, mocap crouch on top. Limb
## brightness eases the same way toward each clip's depth shading.
func _compute_pose() -> Dictionary:
	var pose := _mocap_joints(_idle, idle_phase)
	var near := _near_of(pose)
	if walk_weight > 0.0:
		var w := smoothstep(0.0, 1.0, walk_weight)
		var p := _mocap_joints(_walk, walk_phase)
		pose = _lerp_pose(pose, p, w)
		near = _lerp_near(near, _near_of(p), w)
	if jump_weight > 0.0:
		var w := smoothstep(0.0, 1.0, jump_weight)
		var p := _mocap_joints(_jump, jump_phase)
		pose = _lerp_pose(pose, p, w)
		near = _lerp_near(near, _near_of(p), w)
	if crouch_weight > 0.0:
		var w := smoothstep(0.0, 1.0, crouch_weight)
		var p := _mocap_joints(_crouch, crouch_phase)
		pose = _lerp_pose(pose, p, w)
		near = _lerp_near(near, _near_of(p), w)
	_near_t = near
	return pose


func _lerp_pose(a: Dictionary, b: Dictionary, w: float) -> Dictionary:
	var out := {}
	for key in a:
		if key.begins_with("_t_"):
			out[key] = lerpf(a[key], b[key], w)
		else:
			out[key] = (a[key] as Vector2).lerp(b[key], w)
	return out


func _near_of(pose: Dictionary) -> Dictionary:
	return {"arm_near": pose["_t_arm_near"], "arm_far": pose["_t_arm_far"],
		"leg_near": pose["_t_leg_near"], "leg_far": pose["_t_leg_far"]}


func _lerp_near(a: Dictionary, b: Dictionary, w: float) -> Dictionary:
	var out := {}
	for key in a:
		out[key] = lerpf(a[key], b[key], w)
	return out


## Mocap clip pose as local px joints (y down, facing applied).
## Near/far mapping by clip depth: armR and legL face the viewer.
func _mocap_joints(clip, phase: float) -> Dictionary:
	var f := float(player.facing)
	var p: Dictionary = clip.sample(phase)
	var j := {}
	var map := {
		"hip": "hip", "neck": "neck", "head": "head", "shoulder": "neck",
		"elbow_near": "elbowR", "hand_near": "handR",
		"elbow_far": "elbowL", "hand_far": "handL",
		"knee_near": "kneeL", "ankle_near": "ankleL", "toe_near": "toeL",
		"knee_far": "kneeR", "ankle_far": "ankleR", "toe_far": "toeR",
	}
	for key in map:
		var v: Vector3 = p[map[key]]
		j[key] = Vector2(f * v.x, -v.y) * MOCAP_SCALE
	var depth := func(names: Array) -> float:
		var s := 0.0
		for n in names:
			s += (p[n] as Vector3).z
		return s / names.size()
	var pair := func(a: Array, b: Array) -> float:
		return clampf(0.5 + (depth.call(a) - depth.call(b)) / 50.0, 0.0, 1.0)
	j["_t_arm_near"] = pair.call(["elbowR", "handR"], ["elbowL", "handL"])
	j["_t_arm_far"] = 1.0 - j["_t_arm_near"]
	j["_t_leg_near"] = pair.call(["kneeL", "ankleL", "toeL"], ["kneeR", "ankleR", "toeR"])
	j["_t_leg_far"] = 1.0 - j["_t_leg_near"]
	return j


func _draw() -> void:
	if player == null or _joints.is_empty():
		return
	var j := _joints
	var col := func(limb: String) -> Color:
		return _tint(COL_FAR.lerp(COL_NEAR, _near_t[limb]))
	# Far limbs, torso, head, near limbs.
	_draw_chain([j["hip"], j["knee_far"], j["ankle_far"], j["toe_far"]], col.call("leg_far"))
	_draw_chain([j["shoulder"], j["elbow_far"], j["hand_far"]], col.call("arm_far"))
	_draw_segment(j["hip"], j["neck"], _tint(COL_NEAR))
	draw_circle(j["head"], HEAD_R, _tint(COL_HEAD_FILL))
	draw_arc(j["head"], HEAD_R, 0.0, TAU, 48, _tint(COL_NEAR), LINE_W, true)
	_draw_chain([j["hip"], j["knee_near"], j["ankle_near"], j["toe_near"]], col.call("leg_near"))
	_draw_chain([j["shoulder"], j["elbow_near"], j["hand_near"]], col.call("arm_near"))
	# Fists: filled circles clearly wider than the arm line.
	draw_circle(j["hand_far"], 12.5, col.call("arm_far"))
	draw_circle(j["hand_near"], 14.0, col.call("arm_near"))


func _draw_chain(pts: Array, col: Color) -> void:
	for i in pts.size() - 1:
		_draw_segment(pts[i], pts[i + 1], col)


func _draw_segment(a: Vector2, b: Vector2, col: Color) -> void:
	draw_line(a, b, col, LINE_W, true)
	draw_circle(a, LINE_W * 0.5, col)
	draw_circle(b, LINE_W * 0.5, col)


