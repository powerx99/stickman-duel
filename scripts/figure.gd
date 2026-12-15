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
const Characters := preload("res://scripts/characters.gd")

var player: CharacterBody2D  # set by main.gd
# Tampilan karakter (v0.5): warna + ciri khas di atas pose mocap yang
# sama. idle_only = figur berdiri sendiri (lawan COM / pratinjau menu)
# tanpa CharacterBody2D, hanya clip idle menghadap standalone_facing.
var character_id := "kaji"
var idle_only := false
var standalone_facing := 1
var _time := 0.0
# Pose kombat prosedural (v0.6) di atas pose mocap: main.gd mengisi
# combat_pose + combat_pose_t (0..1 selama serangan), blocking,
# dodging, hitstun, ko_amount (0..1 jatuh), sheathed (Yui ultimate).
var combat_pose := ""
var combat_pose_t := 0.0
var blocking := false
var dodging := false
var hitstun := false
var ko_amount := 0.0
var sheathed := false


func set_character(id: String) -> void:
	character_id = id if Characters.is_valid(id) else "kaji"
	queue_redraw()


func _facing() -> int:
	return player.facing if player != null else standalone_facing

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
	_time += delta
	if player != null:
		_update_anim(delta)
		_joints = _compute_pose()
	elif idle_only:
		idle_phase += delta * _idle.fps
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
	_apply_combat_pose(pose)
	return pose



## Pose kombat prosedural: lengan (dan kaki untuk injakan) digerakkan
## dari pose mocap ke pose aba-aba lalu pose pukul lalu kembali.
## Offset dalam px lokal dari bahu, x mengikuti arah hadap.
func _apply_combat_pose(pose: Dictionary) -> void:
	var f := float(_facing())
	if ko_amount > 0.0:
		var ang := -f * 1.38 * clampf(ko_amount, 0.0, 1.0)
		for key in pose:
			if not key.begins_with("_t_"):
				pose[key] = (pose[key] as Vector2).rotated(ang) \
					+ Vector2(0, -6.0 * ko_amount)
		return
	if blocking:
		_set_arm(pose, "near", Vector2(f * 96.0, -64.0))
		_set_arm(pose, "far", Vector2(f * 84.0, -138.0))
		pose["neck"] = (pose["neck"] as Vector2) + Vector2(f * 10.0, 4.0)
		pose["head"] = (pose["head"] as Vector2) + Vector2(f * 10.0, 6.0)
		return
	if dodging:
		_lean(pose, -f * 52.0)
		_set_arm(pose, "near", Vector2(-f * 70.0, -30.0))
		_set_arm(pose, "far", Vector2(f * 60.0, -120.0))
		return
	if hitstun:
		_lean(pose, -f * 44.0)
		_set_arm(pose, "near", Vector2(-f * 96.0, -190.0))
		_set_arm(pose, "far", Vector2(-f * 60.0, -40.0))
		return
	if combat_pose == "":
		if character_id == "zeton":
			# Sikap siaga: lengan otot menekuk di depan badan
			# (pose promosi), tidak menggantung menyatu dengan torso.
			_set_arm(pose, "near", Vector2(f * 104.0, 36.0))
			_set_arm(pose, "far", Vector2(f * 62.0, 88.0))
		elif character_id == "zeno":
			# Sikap promosi: lengan terentang siap, badan membungkuk.
			_set_arm(pose, "near", Vector2(f * 92.0, 52.0))
			_set_arm(pose, "far", Vector2(-f * 78.0, 36.0))
			_lean(pose, f * 14.0)
		elif character_id == "yui" and not sheathed:
			# Sikap siaga chudan promosi: dua tangan memegang katana
			# di depan badan, bilah mengarah ke lawan.
			_set_arm(pose, "near", Vector2(f * 134.0, -16.0))
			_set_arm(pose, "far", Vector2(f * 98.0, -6.0))
		return
	var t := clampf(combat_pose_t, 0.0, 1.0)
	# Titik kunci aba-aba -> pukul untuk tangan dekat (offset bahu).
	var wind := Vector2(-60.0, -90.0)
	var strike := Vector2(205.0, -80.0)
	var both := false
	match combat_pose:
		"slash":
			wind = Vector2(-72.0, -196.0); strike = Vector2(214.0, -36.0)
		"heavy_slash":
			wind = Vector2(-92.0, -238.0); strike = Vector2(224.0, 66.0)
		"thrust", "katana_thrust":
			wind = Vector2(-64.0, -88.0); strike = Vector2(256.0, -96.0)
		"punch", "fire_punch", "heavy_punch":
			wind = Vector2(-54.0, -66.0); strike = Vector2(196.0, -96.0)
		"uppercut":
			wind = Vector2(-44.0, 46.0); strike = Vector2(152.0, -214.0)
		"smash", "slam":
			wind = Vector2(-70.0, -248.0); strike = Vector2(186.0, 58.0)
			both = true
		"grab":
			wind = Vector2(-40.0, -60.0); strike = Vector2(238.0, -84.0)
			both = true
		"sweep":
			wind = Vector2(-120.0, -120.0); strike = Vector2(238.0, -24.0)
			both = true
		"ground_slam":
			wind = Vector2(-66.0, -252.0); strike = Vector2(158.0, 128.0)
			both = true
		"katana_down":
			wind = Vector2(-62.0, -246.0); strike = Vector2(204.0, 74.0)
		"katana_diag":
			wind = Vector2(-96.0, -164.0); strike = Vector2(234.0, 12.0)
		"nukitsuke":
			wind = Vector2(-128.0, 34.0); strike = Vector2(264.0, -62.0)
		"ultimate":
			wind = Vector2(-118.0, 40.0); strike = Vector2(268.0, -30.0)
		"breath":
			# Kepala menengadah lalu menyembur ke depan, tangan ke belakang.
			var back := sin(clampf(t / 0.45, 0.0, 1.0) * PI * 0.5)
			var fwd := clampf((t - 0.42) / 0.18, 0.0, 1.0) \
				* (1.0 - clampf((t - 0.82) / 0.18, 0.0, 1.0))
			pose["head"] = (pose["head"] as Vector2) \
				+ Vector2(f * (-38.0 * back + 52.0 * fwd),
					-26.0 * back + 18.0 * fwd)
			pose["neck"] = (pose["neck"] as Vector2) \
				+ Vector2(f * (-16.0 * back + 26.0 * fwd), 0.0)
			_set_arm(pose, "near", Vector2(-f * 96.0, 30.0))
			_set_arm(pose, "far", Vector2(-f * 82.0, -70.0))
			return
		"stomp":
			var lift := sin(clampf(t / 0.55, 0.0, 1.0) * PI)
			pose["knee_near"] = (pose["knee_near"] as Vector2) \
				+ Vector2(f * 66.0 * lift, -104.0 * lift)
			pose["ankle_near"] = (pose["ankle_near"] as Vector2) \
				+ Vector2(f * 92.0 * lift, -150.0 * lift)
			pose["toe_near"] = (pose["toe_near"] as Vector2) \
				+ Vector2(f * 92.0 * lift, -150.0 * lift)
			_set_arm(pose, "near", Vector2(-f * 88.0, -150.0))
			_set_arm(pose, "far", Vector2(f * 70.0, -60.0))
			return
		"flurry":
			# Pukulan bergantian cepat kanan-kiri.
			var ph := t * 5.0
			var near_out := 0.5 + 0.5 * sin(ph * TAU)
			_set_arm(pose, "near", Vector2(f * lerpf(-40.0, 198.0,
				near_out), -96.0))
			_set_arm(pose, "far", Vector2(f * lerpf(198.0, -40.0,
				near_out), -80.0))
			_lean(pose, f * 18.0)
			return
	# Ultimate: aba-aba panjang tersarung, tebasan di akhir.
	var strike_at := 0.80 if combat_pose == "ultimate" else 0.55
	var hand := _keyframe_hand(pose, "near", wind, strike, t, strike_at)
	_set_arm(pose, "near", hand)
	if both:
		var hand_far := _keyframe_hand(pose, "far",
			wind + Vector2(-16.0, 26.0), strike + Vector2(-22.0, 30.0),
			t, strike_at)
		_set_arm(pose, "far", hand_far)
	elif character_id == "yui":
		# Tangan jauh tetap di gagang katana, di belakang tangan dekat.
		_set_arm(pose, "far", hand + Vector2(-f * 36.0, 9.0))
	else:
		# Tangan jauh menjaga keseimbangan di belakang.
		_set_arm(pose, "far", Vector2(-f * 66.0, -52.0))
	_lean(pose, f * lerpf(-12.0, 26.0,
		clampf(t / strike_at, 0.0, 1.0)) * sin(t * PI))


func _keyframe_hand(pose: Dictionary, side: String, wind: Vector2,
		strike: Vector2, t: float, strike_at: float) -> Vector2:
	var f := float(_facing())
	var shoulder: Vector2 = pose["shoulder"]
	var rest: Vector2 = pose["hand_" + side] - shoulder
	var w := Vector2(f * wind.x, wind.y)
	var s := Vector2(f * strike.x, strike.y)
	if t < strike_at - 0.16:
		var u := smoothstep(0.0, 1.0, t / maxf(strike_at - 0.16, 0.01))
		return rest.lerp(w, u)
	if t < strike_at + 0.10:
		var u := smoothstep(0.0, 1.0,
			(t - (strike_at - 0.16)) / 0.26)
		return w.lerp(s, u)
	var u := smoothstep(0.0, 1.0,
		(t - (strike_at + 0.10)) / maxf(1.0 - strike_at - 0.10, 0.01))
	return s.lerp(rest, u)


## Pasang lengan: tangan di offset dari bahu, siku di tengah
## dengan tekukan ke bawah-belakang supaya anatomi masuk akal.
func _set_arm(pose: Dictionary, side: String, hand_off: Vector2) -> void:
	var shoulder: Vector2 = pose["shoulder"]
	var hand := shoulder + hand_off
	var elbow := shoulder.lerp(hand, 0.52) \
		+ Vector2(-float(_facing()) * 14.0, 34.0)
	pose["hand_" + side] = hand
	pose["elbow_" + side] = elbow


func _lean(pose: Dictionary, dx: float) -> void:
	pose["neck"] = (pose["neck"] as Vector2) + Vector2(dx, 0.0)
	pose["head"] = (pose["head"] as Vector2) + Vector2(dx * 1.25, 0.0)
	pose["shoulder"] = pose["neck"]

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
	var f := float(_facing())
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
	if _joints.is_empty():
		return
	var j := _joints
	var d: Dictionary = Characters.data(character_id)
	var near_col: Color = d["near"]
	var far_col: Color = d["far"]
	var col := func(limb: String) -> Color:
		return _tint(far_col.lerp(near_col, _near_t[limb]))
	var leg_near_col: Color = col.call("leg_near")
	var leg_far_col: Color = col.call("leg_far")
	var arm_near_col: Color = col.call("arm_near")
	var arm_far_col: Color = col.call("arm_far")

	match character_id:
		"yui":
			_draw_yui(j)
			return
		"zeno":
			_draw_zeno_aura(j)
			# Rim crimson tipis mengelilingi siluet hitam (sheet Zeno).
			var rim := _tint(Color("#7a2436"))
			_draw_body(j, rim, rim, rim, rim, rim, LINE_W + 6.0)
			_draw_body(j, _tint(far_col), leg_near_col, arm_far_col,
				arm_near_col, _tint(near_col), LINE_W)
			draw_circle(j["head"], HEAD_R, _tint(d["head_fill"]))
			draw_arc(j["head"], HEAD_R, 0.0, TAU, 48, rim, 4.0, true)
			_draw_head_features(j, d)
			draw_circle(j["hand_far"], 15.0, _tint(far_col))
			draw_arc(j["hand_far"], 15.0, 0.0, TAU, 24, rim, 3.5, true)
			draw_circle(j["hand_near"], 15.0, _tint(near_col))
			draw_arc(j["hand_near"], 15.0, 0.0, TAU, 24, rim, 3.5, true)
			return
		"zeton":
			_draw_zeton(j, near_col, far_col, leg_near_col, leg_far_col)
			return
		_:  # Kaji / Udin polos
			# Garis tepi gelap tipis supaya terbaca di latar terang
			# (seperti city walker di sheet karakter).
			var outline := Color(0.05, 0.05, 0.10, 0.45)
			_draw_body(j, outline, outline, outline, outline, outline,
				LINE_W + 6.0)
			_draw_body(j, leg_far_col, leg_near_col, arm_far_col,
				arm_near_col, _tint(near_col), LINE_W)
			draw_circle(j["head"], HEAD_R, _tint(d["head_fill"]))
			draw_arc(j["head"], HEAD_R, 0.0, TAU, 48,
				_tint(near_col), LINE_W, true)
			draw_circle(j["hand_far"], 14.0, arm_far_col)
			draw_circle(j["hand_near"], 14.0, arm_near_col)
			if character_id == "kaji":
				_draw_kaji_sword(j)
				# Tangan di atas gagang pedang.
				draw_circle(j["hand_near"], 13.0, arm_near_col)


## Badan stick polos: kaki jauh, lengan jauh, torso, kaki dekat,
## lengan dekat (kepala/tangan digambar pemanggil).
func _draw_body(j: Dictionary, leg_far: Color, leg_near: Color,
		arm_far: Color, arm_near: Color, torso: Color,
		width: float) -> void:
	_draw_chain([j["hip"], j["knee_far"], j["ankle_far"], j["toe_far"]],
		leg_far, width)
	_draw_chain([j["shoulder"], j["elbow_far"], j["hand_far"]],
		arm_far, width)
	_draw_segment(j["hip"], j["neck"], torso, width)
	_draw_chain([j["hip"], j["knee_near"], j["ankle_near"], j["toe_near"]],
		leg_near, width)
	_draw_chain([j["shoulder"], j["elbow_near"], j["hand_near"]],
		arm_near, width)


func _draw_head_features(j: Dictionary, d: Dictionary) -> void:
	var head: Vector2 = j["head"]
	var f := float(_facing())
	if character_id == "zeno":
		# Dua mata pixel merah miring + inti pucat (sheet Zeno).
		for k in range(2):
			var eye := head + Vector2(f * (4.0 + k * 19.0), -3.0 + k * 2.0)
			var s := 9.0
			draw_rect(Rect2(eye - Vector2(s, s) * 0.5, Vector2(s, s)),
				_tint(Color("#ff3b30")))
			draw_rect(Rect2(eye + Vector2(-2.5, 1.0), Vector2(5, 5)),
				_tint(Color("#ffd0c0")))


# --- Zeton: biru polos, lengan sangat besar berotot -----------------------

func _draw_zeton(j: Dictionary, near_col: Color, far_col: Color,
		leg_near_col: Color, leg_far_col: Color) -> void:
	var outline := Color(0.04, 0.08, 0.16, 0.45)
	# Kaki + torso stick polos (garis tepi lalu warna).
	for w in [LINE_W + 6.0, LINE_W]:
		var lf := outline if w > LINE_W else leg_far_col
		var ln := outline if w > LINE_W else leg_near_col
		var tc := outline if w > LINE_W else _tint(near_col)
		_draw_chain([j["hip"], j["knee_far"], j["ankle_far"],
			j["toe_far"]], lf, w)
		_draw_segment(j["hip"], j["neck"], tc, w)
		_draw_chain([j["hip"], j["knee_near"], j["ankle_near"],
			j["toe_near"]], ln, w)
	# Lengan otot: jauh dulu (lebih gelap), lalu dekat.
	var f := float(_facing())
	_draw_muscle_arm(j["shoulder"] + Vector2(-f * 16.0, 10.0),
		j["elbow_far"] + Vector2(-f * 12.0, 0),
		j["hand_far"] + Vector2(-f * 10.0, 0),
		_tint(far_col), _tint(Color("#14507f")))
	# Kepala biru solid + poni hitam kecil menyapu (V3 resmi).
	draw_circle(j["head"], HEAD_R, _tint(near_col))
	_draw_zeton_fringe(j)
	_draw_muscle_arm(j["shoulder"] + Vector2(f * 18.0, 16.0),
		j["elbow_near"] + Vector2(f * 14.0, 0),
		j["hand_near"] + Vector2(f * 12.0, 0),
		_tint(near_col), _tint(Color("#14507f")))


func _draw_muscle_arm(shoulder: Vector2, elbow: Vector2, hand: Vector2,
		col: Color, line_col: Color) -> void:
	# Proporsi promosi V3: deltoid + bisep + lengan bawah jauh lebih
	# tebal dari garis badan, dengan garis otot/urat gelap.
	var outline := Color(0.04, 0.08, 0.16, 0.40)
	draw_circle(shoulder, 36.0, outline)
	draw_circle(shoulder, 32.0, col)  # deltoid
	_draw_segment(shoulder, elbow, outline, 56.0)
	_draw_segment(shoulder, elbow, col, 50.0)
	draw_circle(shoulder.lerp(elbow, 0.42), 30.0, col)  # bisep
	_draw_segment(elbow, hand, outline, 48.0)
	_draw_segment(elbow, hand, col, 42.0)
	draw_circle(elbow.lerp(hand, 0.38), 26.0, col)  # lengan bawah
	draw_circle(hand, 27.0, col)  # kepalan besar
	# Garis otot: lengkung di bisep + urat di lengan bawah.
	var dir := (elbow - shoulder).normalized()
	var perp := Vector2(-dir.y, dir.x)
	var bicep := shoulder.lerp(elbow, 0.45)
	draw_arc(bicep, 24.0, perp.angle() - 1.1, perp.angle() + 1.1, 16,
		line_col, 5.0, true)
	var fdir := (hand - elbow).normalized()
	var fperp := Vector2(-fdir.y, fdir.x)
	var vein_a := elbow.lerp(hand, 0.25) + fperp * 8.0
	var vein_b := elbow.lerp(hand, 0.55) - fperp * 6.0
	var vein_c := elbow.lerp(hand, 0.82) + fperp * 5.0
	_draw_chain([vein_a, vein_b, vein_c], line_col, 5.0)


func _draw_zeton_fringe(j: Dictionary) -> void:
	var head: Vector2 = j["head"]
	var f := float(_facing())
	var fringe := PackedVector2Array()
	for i in range(13):
		var a := lerpf(PI * 0.92, PI * 2.08, float(i) / 12.0)
		fringe.append(head + Vector2(cos(a), sin(a)) * (HEAD_R + 3.0))
	fringe.append(head + Vector2(f * HEAD_R * 0.98, -HEAD_R * 0.05))
	fringe.append(head + Vector2(f * HEAD_R * 0.55, -HEAD_R * 0.34))
	fringe.append(head + Vector2(f * HEAD_R * 0.10, -HEAD_R * 0.52))
	fringe.append(head + Vector2(-f * HEAD_R * 0.60, -HEAD_R * 0.40))
	fringe.append(head + Vector2(-f * HEAD_R * 0.98, -HEAD_R * 0.18))
	draw_colored_polygon(fringe, _tint(Color("#17120f")))


# --- Zeno: api hitam pixel tebal -------------------------------------------

func _draw_zeno_aura(j: Dictionary) -> void:
	# Api hitam pixel rapat memeluk siluet (kepadatan promosi):
	# kotak-kotak di grid 10 px sepanjang tiap anggota badan +
	# cincin di kepala + kolam rendah di kaki. Inti #050507, tipis
	# #15101c, tepi #4a1830, bara #b02a33. Jumlah kotak dibatasi
	# (~260) supaya ringan di HP.
	var segs := [
		[j["hip"], j["knee_far"]], [j["knee_far"], j["ankle_far"]],
		[j["hip"], j["knee_near"]], [j["knee_near"], j["ankle_near"]],
		[j["shoulder"], j["elbow_far"]], [j["elbow_far"], j["hand_far"]],
		[j["shoulder"], j["elbow_near"]], [j["elbow_near"], j["hand_near"]],
		[j["hip"], j["neck"]],
	]
	var seed := 0
	for seg in segs:
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		var dir := (b - a).normalized()
		var perp := Vector2(-dir.y, dir.x)
		var steps := maxi(2, int(a.distance_to(b) / 17.0))
		for i in range(steps + 1):
			seed += 1
			var base := a.lerp(b, float(i) / float(steps))
			for side in [-1.0, 1.0]:
				var h := _hash(seed * 7 + int(side > 0.0) * 131)
				var flick := 0.5 + 0.5 * sin(_time * 6.0 + h * TAU)
				var off := 15.0 + h * 22.0 + flick * 7.0
				var size := 19.0 + h * 17.0
				var pos := _px(base + perp * side * off
					+ dir * (h - 0.5) * 14.0)
				draw_rect(Rect2(pos - Vector2(size, size) * 0.5,
					Vector2(size, size)), _fire_col(h, flick))
			if seed % 3 == 0:  # inti rapat di garis badan
				var h2 := _hash(seed * 13)
				var size2 := 24.0 + h2 * 12.0
				draw_rect(Rect2(_px(base) - Vector2(size2, size2) * 0.5,
					Vector2(size2, size2)), Color("#050507"))
	# Cincin api di kepala, lidah lebih tinggi di atas.
	var head: Vector2 = j["head"]
	for i in range(26):
		var a := TAU * float(i) / 26.0
		var h := _hash(900 + i * 29)
		var flick := 0.5 + 0.5 * sin(_time * 5.0 + h * TAU)
		var r := HEAD_R + 13.0 + h * 20.0 + flick * 8.0
		if sin(a) < -0.55:
			r += 26.0 * flick  # lidah api ke atas
		var size := 18.0 + h * 16.0
		var pos := _px(head + Vector2(cos(a), sin(a)) * r)
		draw_rect(Rect2(pos - Vector2(size, size) * 0.5,
			Vector2(size, size)), _fire_col(h, flick))
	# Kolam api rendah di kaki + bara beterbangan.
	for i in range(11):
		var x := -140.0 + i * 28.0 + sin(_time * 4.0 + float(i)) * 6.0
		var hgt := 22.0 + 16.0 * (0.5 + 0.5 * sin(_time * 5.2 + i * 1.9))
		draw_rect(Rect2(Vector2(x - 14, -hgt), Vector2(28, hgt)),
			Color("#15101c") if i % 2 == 0 else Color("#4a1830"))
	for i in range(7):
		var h := _hash(1500 + i * 41)
		var rise := fmod(h * 300.0 + _time * (36.0 + h * 30.0), 330.0)
		var pos := _px(Vector2((h - 0.5) * 260.0
			+ sin(_time * 2.6 + h * TAU) * 18.0, -rise - 30.0))
		draw_rect(Rect2(pos - Vector2(6, 6), Vector2(12, 12)),
			Color("#b02a33"))


func _fire_col(h: float, flick: float) -> Color:
	if h < 0.72:
		return Color("#050507")
	if h < 0.88:
		return Color("#15101c")
	if h < 0.96 or flick < 0.75:
		return Color("#4a1830")
	return Color("#b02a33")


func _hash(n: int) -> float:
	var x := sin(float(n) * 127.1) * 43758.5453
	return x - floor(x)


## Kuantisasi ke grid pixel 10 px (gaya pixel promosi).
func _px(v: Vector2) -> Vector2:
	return Vector2(round(v.x / 10.0) * 10.0, round(v.y / 10.0) * 10.0)


# --- Yui: samurai baju pixel ------------------------------------------------

func _draw_yui(j: Dictionary) -> void:
	var f := float(_facing())
	var skin := _tint(Color("#f0cdb2"))
	var skin_far := _tint(Color("#c99a7d"))
	_draw_yui_hair_back(j)
	_draw_yui_scabbard(j)
	# Lengan jauh: lengan lebar kimono + tangan kulit di gagang.
	_draw_yui_sleeve(j["shoulder"], j["elbow_far"], j["hand_far"],
		_tint(Color("#0f4748")))
	_draw_segment(j["elbow_far"], j["hand_far"], skin_far, 13.0)
	# Hakama kaki jauh, lalu badan kimono, kepala, hakama dekat.
	_draw_yui_hakama_leg(j["hip"], j["knee_far"], j["ankle_far"],
		j["toe_far"], _tint(Color("#1e2947")), _tint(Color("#2c3a63")))
	_draw_yui_kimono(j)
	draw_circle(j["head"], HEAD_R, skin)
	_draw_yui_hair_front(j)
	_draw_yui_face(j)
	_draw_yui_hakama_leg(j["hip"], j["knee_near"], j["ankle_near"],
		j["toe_near"], _tint(Color("#2c3a63")), _tint(Color("#46588c")))
	# Lengan dekat di atas badan, tangan di gagang katana.
	_draw_yui_sleeve(j["shoulder"], j["elbow_near"], j["hand_near"],
		_tint(Color("#17635f")))
	_draw_segment(j["elbow_near"], j["hand_near"], skin, 13.0)
	_draw_yui_katana(j)
	# Dua tangan di atas gagang.
	draw_circle(j["hand_far"], 13.0, skin_far)
	draw_circle(j["hand_near"], 13.0, skin)


func _stepped(pts: Array, col: Color) -> void:
	var poly := PackedVector2Array()
	for p in pts:
		poly.append(_px(p))
	draw_colored_polygon(poly, col)


func _pixel_limb(a: Vector2, b: Vector2, width: float, col: Color) -> void:
	# Anggota berbaju pixel: kotak-kotak grid 10 px sepanjang garis.
	var steps := maxi(2, int(a.distance_to(b) / 11.0))
	for i in range(steps + 1):
		var pos := _px(a.lerp(b, float(i) / float(steps)))
		draw_rect(Rect2(pos - Vector2(width, width) * 0.5,
			Vector2(width, width)), col)


func _draw_yui_kimono(j: Dictionary) -> void:
	var f := float(_facing())
	var neck: Vector2 = j["neck"]
	var hip: Vector2 = j["hip"]
	var dir := (hip - neck).normalized()
	var perp := Vector2(-dir.y, dir.x)
	# Badan kimono trapesium bertepi bertangga (pixel), melebar ke bawah.
	var top_l := neck - perp * 30.0 + dir * 6.0
	var top_r := neck + perp * 30.0 + dir * 6.0
	var bot_r := hip + perp * 54.0 + dir * 26.0
	var bot_l := hip - perp * 54.0 + dir * 26.0
	_stepped([top_l, top_r, bot_r, bot_l], _tint(Color("#17635f")))
	# Sisi bayangan di belakang.
	var shade_l := neck + perp * f * 30.0 + dir * 6.0
	var shade_b := hip + perp * f * 54.0 + dir * 26.0
	var shade_i := hip + perp * f * 20.0 + dir * 26.0
	_stepped([shade_l, neck + perp * f * 4.0 + dir * 6.0, shade_i,
		shade_b], _tint(Color("#0f4748")))
	# Kerah krem V.
	var collar_top := neck + dir * 2.0
	var collar_bot := neck.lerp(hip, 0.42)
	draw_line(collar_top - perp * 20.0, collar_bot,
		_tint(Color("#f3e5cf")), 11.0, true)
	draw_line(collar_top + perp * 20.0, collar_bot,
		_tint(Color("#f3e5cf")), 11.0, true)
	# Kelim bawah krem.
	draw_line(bot_l, bot_r, _tint(Color("#f3e5cf")), 9.0, true)
	# Obi plum + tali emas + pita di belakang.
	var obi_c := neck.lerp(hip, 0.78)
	var obi_hw := 56.0
	_stepped([obi_c - perp * obi_hw - dir * 19.0,
		obi_c + perp * obi_hw - dir * 19.0,
		obi_c + perp * obi_hw + dir * 19.0,
		obi_c - perp * obi_hw + dir * 19.0], _tint(Color("#7a3b5e")))
	draw_line(obi_c - perp * obi_hw, obi_c + perp * obi_hw,
		_tint(Color("#c9973f")), 6.0, true)
	var bow := obi_c + perp * f * (obi_hw + 8.0)
	_stepped([bow, bow + Vector2(-f * 40.0, -30.0),
		bow + Vector2(-f * 44.0, 16.0)], _tint(Color("#9a4a72")))
	_stepped([bow, bow + Vector2(-f * 34.0, 34.0),
		bow + Vector2(-f * 8.0, 48.0)], _tint(Color("#7a3b5e")))


func _draw_yui_sleeve(shoulder: Vector2, elbow: Vector2, hand: Vector2,
		col: Color) -> void:
	# Lengan kimono lebar menjuntai dari lengan atas (pixel).
	var hang := elbow + Vector2(0, 92.0)
	var hang2 := shoulder.lerp(elbow, 0.35) + Vector2(0, 104.0)
	_stepped([shoulder + Vector2(0, -16.0), elbow + Vector2(0, -10.0),
		hang, hang2], col)
	_pixel_limb(shoulder, elbow, 34.0, col)


func _draw_yui_hakama_leg(hip: Vector2, knee: Vector2, ankle: Vector2,
		toe: Vector2, col: Color, fold: Color) -> void:
	# Hakama lebar pixel + garis lipatan + kelim + sandal tali pink.
	_pixel_limb(hip, knee, 50.0, col)
	_pixel_limb(knee, ankle, 44.0, col)
	var f := float(_facing())
	draw_line(hip + Vector2(f * 8.0, 6.0), ankle + Vector2(f * 8.0, -8.0),
		fold, 6.0, true)
	draw_rect(Rect2(_px(ankle) - Vector2(26, 10), Vector2(52, 14)), fold)
	# Sandal: alas gelap + tali pink di kaki.
	draw_line(ankle + Vector2(-f * 12.0, 4.0), toe + Vector2(f * 8.0, 4.0),
		_tint(Color("#2a2130")), 10.0, true)
	draw_line(ankle + Vector2(0, -6.0), toe + Vector2(-f * 6.0, 2.0),
		_tint(Color("#e56b8c")), 6.0, true)


func _draw_yui_hair_back(j: Dictionary) -> void:
	var head: Vector2 = j["head"]
	var f := float(_facing())
	var hair := _tint(Color("#2a1d24"))
	# Kuncir panjang tebal dari belakang kepala turun melewati obi.
	var tie := head + Vector2(-f * HEAD_R * 0.80, -HEAD_R * 0.62)
	var mid := head + Vector2(-f * (HEAD_R + 30.0), 84.0)
	var end := (j["hip"] as Vector2) + Vector2(-f * 62.0, 44.0)
	_draw_chain([tie, mid, end], hair, 30.0)
	_draw_chain([tie + Vector2(f * 7.0, 6.0),
		mid + Vector2(f * 7.0, 4.0), end + Vector2(f * 5.0, -6.0)],
		_tint(Color("#54384a")), 8.0)
	draw_circle(tie, 12.0, _tint(Color("#e56b8c")))  # ikat pink


func _draw_yui_hair_front(j: Dictionary) -> void:
	var head: Vector2 = j["head"]
	var f := float(_facing())
	var hair := _tint(Color("#2a1d24"))
	var cap := PackedVector2Array()
	for i in range(15):
		var a := lerpf(PI * 0.94, PI * 2.06, float(i) / 14.0)
		cap.append(head + Vector2(cos(a), sin(a)) * (HEAD_R + 4.0))
	cap.append(head + Vector2(f * HEAD_R * 0.98, -HEAD_R * 0.22))
	cap.append(head + Vector2(f * HEAD_R * 0.30, -HEAD_R * 0.46))
	cap.append(head + Vector2(-f * HEAD_R * 0.70, -HEAD_R * 0.38))
	cap.append(head + Vector2(-f * HEAD_R * 0.98, -HEAD_R * 0.10))
	draw_colored_polygon(cap, hair)
	# Jambul samping di depan telinga.
	_draw_chain([head + Vector2(f * HEAD_R * 0.92, -HEAD_R * 0.30),
		head + Vector2(f * HEAD_R * 0.98, HEAD_R * 0.42)], hair, 15.0)
	draw_arc(head, HEAD_R - 7.0, PI * 1.14, PI * 1.70, 20,
		_tint(Color("#54384a")), 7.0, true)
	# Pin emas miring + manik pink di ikat rambut.
	var pin := head + Vector2(-f * HEAD_R * 0.78, -HEAD_R * 0.80)
	draw_line(pin + Vector2(-f * 20.0, -16.0), pin + Vector2(f * 22.0, 14.0),
		_tint(Color("#c9973f")), 6.0, true)
	draw_circle(pin + Vector2(-f * 22.0, -18.0), 8.0,
		_tint(Color("#e56b8c")))


func _draw_yui_face(j: Dictionary) -> void:
	var head: Vector2 = j["head"]
	var f := float(_facing())
	var eye := head + Vector2(f * 16.0, -2.0)
	draw_circle(eye, 5.0, _tint(Color("#1c1218")))
	draw_line(eye + Vector2(-f * 4.0, -6.0), eye + Vector2(f * 10.0, -10.0),
		_tint(Color("#1c1218")), 4.5, true)  # bulu mata
	draw_arc(head + Vector2(f * 14.0, 12.0), 7.0, 0.15 * PI, 0.75 * PI,
		12, _tint(Color("#a8505e")), 3.5, true)  # mulut kecil
	var blush := head + Vector2(f * 25.0, 9.0)
	draw_circle(blush, 7.5, Color(0.91, 0.60, 0.63, 0.55))


func _draw_yui_scabbard(j: Dictionary) -> void:
	# Sarung katana di pinggang miring ke belakang + tali oranye.
	var hip: Vector2 = j["hip"]
	var f := float(_facing())
	var dir := Vector2(-f * 0.88, 0.47).normalized()
	var a := hip + Vector2(f * 18.0, -6.0)
	var b := a + dir * 168.0
	draw_line(a, b, _tint(Color("#2a2130")), 17.0, true)
	draw_circle(b, 10.0, _tint(Color("#17120f")))
	draw_line(a + dir * 26.0, a + dir * 58.0,
		_tint(Color("#ff7a1a")), 6.0, true)


func _draw_yui_katana(j: Dictionary) -> void:
	# Katana panjang dua tangan, aura oranye pixel memeluk bilah
	# (inti #ffd166, tengah #ffb03a, tepi #ff7a1a, halo #f26419).
	var hand: Vector2 = j["hand_near"]
	var f := float(_facing())
	if sheathed:
		var hip: Vector2 = j["hip"]
		var sdir := Vector2(f * 0.94, 0.18).normalized()
		draw_line(hip - sdir * 120.0, hip + sdir * 96.0,
			_tint(Color("#232946")), 15.0, true)
		draw_circle(hip + sdir * 100.0, 12.0, _tint(Color("#c9973f")))
		draw_line(hip + sdir * 104.0, hip + sdir * 140.0,
			_tint(Color("#17120f")), 12.0, true)
		return
	var dir := Vector2(f * 0.97, -0.22).normalized()
	if combat_pose in ["katana_down", "katana_diag", "nukitsuke",
			"ultimate"]:
		var ang := lerpf(-2.2, 0.6, smoothstep(0.0, 1.0,
			clampf((combat_pose_t - 0.30) / 0.35, 0.0, 1.0)))
		if combat_pose == "ultimate":
			ang = lerpf(-2.2, 0.6, smoothstep(0.0, 1.0,
				clampf((combat_pose_t - 0.72) / 0.16, 0.0, 1.0)))
		dir = Vector2(cos(ang) * f, sin(ang))
	elif combat_pose == "katana_thrust":
		dir = Vector2(f, -0.05).normalized()
	var perp := Vector2(-dir.y, dir.x)
	var tip := hand + dir * 262.0
	# Aura pixel di kedua sisi bilah + bara kecil.
	var aura_cols := [Color("#ffd166"), Color("#ffb03a"),
		Color("#ff7a1a"), Color("#f26419")]
	for i in range(17):
		var along := 30.0 + i * 14.0
		var h := _hash(3000 + i * 37)
		var flick := 0.5 + 0.5 * sin(_time * 10.0 + h * TAU)
		for side in [-1.0, 1.0]:
			var size := lerpf(25.0, 11.0, float(i) / 16.0) 				* (0.8 + flick * 0.45)
			var pos := _px(hand + dir * along
				+ perp * side * (7.0 + h * 9.0))
			var c: Color = aura_cols[(i + int(side > 0.0)) % 4]
			c.a = 0.88
			draw_rect(Rect2(pos - Vector2(size, size) * 0.5,
				Vector2(size, size)), c)
	for i in range(5):
		var h := _hash(3600 + i * 53)
		var pos := _px(hand + dir * (60.0 + h * 190.0)
			+ perp * (h - 0.5) * 64.0
			+ Vector2(0, -fmod(_time * 30.0 + h * 60.0, 46.0)))
		draw_rect(Rect2(pos - Vector2(5, 5), Vector2(10, 10)),
			Color("#ffb03a"))
	# Gagang navy panjang (dua tangan) + anyaman belah ketupat.
	draw_line(hand - dir * 62.0, hand + dir * 14.0,
		_tint(Color("#232946")), 14.0, true)
	for i in range(4):
		var p := hand - dir * (48.0 - i * 17.0)
		draw_rect(Rect2(p - Vector2(5, 5), Vector2(10, 10)),
			_tint(Color("#8fa3c8")))
	draw_circle(hand - dir * 66.0, 9.0, _tint(Color("#c9973f")))
	# Tsuba emas elips tegak lurus bilah.
	var tsuba := PackedVector2Array()
	for i in range(17):
		var a := TAU * float(i) / 16.0
		tsuba.append(hand + dir * 20.0
			+ perp * cos(a) * 21.0 + dir * sin(a) * 8.0)
	draw_colored_polygon(tsuba, _tint(Color("#c9973f")))
	# Bilah baja + tepi terang.
	draw_line(hand + dir * 26.0, tip, _tint(Color("#dfe8f2")), 9.0, true)
	draw_line(hand + dir * 26.0 + perp * 2.5, tip + perp * 2.5,
		Color(1, 1, 1, 0.9), 3.0, true)


# --- Kaji: pedang polos ------------------------------------------------------

func _draw_kaji_sword(j: Dictionary) -> void:
	# Pedang polos resmi (item sheet): satu garis biru muda #7fd8ff
	# dari pommel ke ujung, palang melintang warna sama.
	var hand: Vector2 = j["hand_near"]
	var f := float(_facing())
	var ang := -0.72  # siaga diagonal ke depan-atas
	if combat_pose in ["slash", "heavy_slash"]:
		ang = lerpf(-2.15, 0.55, smoothstep(0.0, 1.0,
			clampf((combat_pose_t - 0.30) / 0.35, 0.0, 1.0)))
	elif combat_pose == "thrust":
		ang = -0.06
	var dir := Vector2(cos(ang) * f, sin(ang))
	var perp := Vector2(-dir.y, dir.x)
	var blade := _tint(Color("#7fd8ff"))
	draw_line(hand - dir * 28.0, hand + dir * 196.0, blade, 10.0, true)
	var guard_c := hand + dir * 20.0
	draw_line(guard_c - perp * 20.0, guard_c + perp * 20.0, blade,
		9.0, true)


func _draw_chain(pts: Array, col: Color, width: float = LINE_W) -> void:
	for i in pts.size() - 1:
		_draw_segment(pts[i], pts[i + 1], col, width)


func _draw_segment(a: Vector2, b: Vector2, col: Color,
		width: float = LINE_W) -> void:
	draw_line(a, b, col, width, true)
	draw_circle(a, width * 0.5, col)
	draw_circle(b, width * 0.5, col)
