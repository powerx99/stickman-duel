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

# v0.8: desain sama persis promosi. K = px game per unit dunia
# promosi (sheet: kepala r30, torso 140, lengan 62+58, kaki 82+82,
# garis 13). Semua ukuran gambar di bawah = ukuran sumber Remotion
# (StickmanDuel/StickmanDark/StickmanSamuraiPixel/StickmanZetonV3)
# dikali K, tanpa pembesaran/pengecilan lain.
const K := 1.05
const HEAD_R := 30.0 * K
const TORSO := 140.0 * K
const UPPER_ARM := 62.0 * K
const FOREARM := 58.0 * K
const THIGH := 82.0 * K
const SHIN := 82.0 * K
const LINE_W := 13.0 * K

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
# Untuk harness perbandingan pose-sama (tools/capture_sama.gd):
# pose_override menggantikan pose mocap, frozen_time membekukan
# animasi aura supaya screenshot bisa dibandingkan frame promosi.
var pose_override := {}
var frozen_time := -1.0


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
	_time = frozen_time if frozen_time >= 0.0 else _time + delta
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
	if not pose_override.is_empty():
		_near_t = {"arm_near": 1.0, "arm_far": 0.0,
			"leg_near": 1.0, "leg_far": 0.0}
		var op := pose_override.duplicate()
		_apply_combat_pose(op)
		return op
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
	# Pose harness perbandingan tidak ditimpa sikap siaga.
	if not pose_override.is_empty() and combat_pose == "" \
			and not blocking and not dodging and not hitstun \
			and ko_amount <= 0.0:
		return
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
		# Sikap siaga hanya saat berdiri; jalan/lompat/jongkok
		# tetap pose mocap (dicampur halus menurut bobotnya).
		var gw := 1.0 - maxf(walk_weight,
			maxf(jump_weight, crouch_weight))
		if gw <= 0.001:
			return
		var orig := {}
		for key in ["elbow_near", "hand_near", "elbow_far",
				"hand_far", "neck", "head"]:
			orig[key] = pose[key]
		# Sikap siaga = pose sumber promosi tiap karakter (offset
		# tangan dari leher, unit dunia x K; sudut 0 = ke bawah).
		if character_id == "zeton":
			# Flex dua bisep V3 dari samping: siku keluar 94,
			# tangan naik 76 dari siku (near depan, far belakang).
			_set_arm_exact(pose, "near", Vector2(f * 111.0, 40.0),
				Vector2(f * 131.0, -36.0))
			_set_arm_exact(pose, "far", Vector2(-f * 94.0, 40.0),
				Vector2(-f * 114.0, -36.0))
		elif character_id == "zeno":
			# StickmanDark: siku dir(38,62)/dir(-34,62), tangan
			# dir(14,58)/dir(-6,58) dari siku.
			_set_arm_exact(pose, "near", Vector2(f * 38.2, 48.9),
				Vector2(f * 52.2, 105.2))
			_set_arm_exact(pose, "far", Vector2(-f * 34.7, 51.4),
				Vector2(-f * 40.8, 109.1))
			_lean(pose, f * 10.0)
		elif character_id == "yui" and not sheathed:
			# Chudan StickmanSamuraiPixel: tangan depan leher+(80,54),
			# tangan belakang 34 di belakangnya sepanjang sumbu katana
			# 100 derajat; siku IK menekuk ke bawah-belakang.
			_set_arm_exact(pose, "near", Vector2(f * 52.0, 96.0),
				Vector2(f * 80.0, 54.0))
			_set_arm_exact(pose, "far", Vector2(f * 30.0, 98.0),
				Vector2(f * 46.5, 59.9))
		elif character_id == "kaji":
			# Pose ready StickmanDuel: uaF45 faF95, uaB-35 faB15.
			_set_arm_exact(pose, "near", Vector2(f * 43.8, 43.8),
				Vector2(f * 101.6, 38.8))
			_set_arm_exact(pose, "far", Vector2(-f * 35.6, 50.8),
				Vector2(-f * 20.6, 106.8))
		elif character_id == "udin":
			# Tinju siaga: dua tangan terangkat di depan dada.
			_set_arm_exact(pose, "near", Vector2(f * 34.0, 52.0),
				Vector2(f * 66.0, 6.0))
			_set_arm_exact(pose, "far", Vector2(f * 6.0, 58.0),
				Vector2(f * 38.0, 16.0))
		if gw < 0.999:
			for key in orig:
				pose[key] = (orig[key] as Vector2).lerp(pose[key], gw)
			pose["shoulder"] = pose["neck"]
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


## Pasang lengan dengan siku+tangan eksplisit (offset unit dunia
## promosi dari bahu, x mengikuti arah hadap, dikali K).
func _set_arm_exact(pose: Dictionary, side: String, elbow_off: Vector2,
		hand_off: Vector2) -> void:
	var f := float(_facing())
	var shoulder: Vector2 = pose["shoulder"]
	pose["elbow_" + side] = shoulder + Vector2(f * elbow_off.x,
		elbow_off.y) * K
	pose["hand_" + side] = shoulder + Vector2(f * hand_off.x,
		hand_off.y) * K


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
	match character_id:
		"yui":
			_draw_yui(j)
		"zeno":
			_draw_zeno(j)
		"zeton":
			_draw_zeton(j)
		_:
			_draw_plain(j)


## Warna promosi, digeser ke warna flash saat kena pukul.
func _c(hex: String) -> Color:
	return _tint(Color(hex))


## Unit dunia promosi -> px game.
func _u(v: float) -> float:
	return v * K


func _chain(pts: Array, col: Color, width: float = LINE_W) -> void:
	var arr := PackedVector2Array()
	for p in pts:
		arr.append(p)
	draw_polyline(arr, col, width, true)
	# Ujung bulat seperti linecap round SVG; lingkaran sendi hanya
	# untuk warna pekat (warna transparan akan bertumpuk jadi titik).
	draw_circle(pts[0], width * 0.5, col)
	draw_circle(pts[pts.size() - 1], width * 0.5, col)
	if col.a >= 0.99:
		for p in pts:
			draw_circle(p, width * 0.5, col)


## Warna transparan promosi (opacity grup SVG) sebagai warna pekat
## hasil campuran di atas latar arena gelap #111216, supaya bentuk
## yang bertumpuk tidak makin gelap/terang seperti alpha biasa.
func _blend_over(col: Color, alpha: float) -> Color:
	var bg := Color("#111216")
	return Color(col.r * alpha + bg.r * (1.0 - alpha),
		col.g * alpha + bg.g * (1.0 - alpha),
		col.b * alpha + bg.b * (1.0 - alpha))


func _seg(a: Vector2, b: Vector2, col: Color,
		width: float = LINE_W) -> void:
	_chain([a, b], col, width)


func _poly(pts: Array, col: Color) -> void:
	var arr := PackedVector2Array()
	for p in pts:
		arr.append(p)
	if Geometry2D.triangulate_polygon(arr).is_empty():
		return
	draw_colored_polygon(arr, col)


func _ellipse(c: Vector2, rx: float, ry: float, col: Color,
		rot: float = 0.0) -> void:
	var pts := PackedVector2Array()
	for i in range(33):
		var a := TAU * float(i) / 32.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
	draw_colored_polygon(pts, col)


func _hash(n: int) -> float:
	# Hash integer deterministik (lebih murah dari sin di HP).
	var x := (n * 2654435761) & 0xffffffff
	x = (x ^ (x >> 13)) * 1274126177 & 0xffffffff
	x = x ^ (x >> 16)
	return float(x % 100000) / 100000.0


# --- Kaji / Udin: Stick persis StickmanDuel.tsx ----------------------------
# Anggota belakang warna sama opacity 0.72, torso, kaki depan, kepala
# lingkaran SOLID r30, pedang garis 8 (pommel -22, ujung +170 dari
# tangan, palang di +16 selebar 17x2), lengan depan, tangan r9.
# Tanpa garis tepi, tanpa kepala berongga.

func _draw_plain(j: Dictionary) -> void:
	var d: Dictionary = Characters.data(character_id)
	var col: Color = _tint(d["near"])
	var far := _blend_over(col, 0.72)
	_chain([j["shoulder"], j["elbow_far"], j["hand_far"]], far)
	_chain([j["hip"], j["knee_far"], j["ankle_far"], j["toe_far"]], far)
	_seg(j["hip"], j["neck"], col)
	_chain([j["hip"], j["knee_near"], j["ankle_near"], j["toe_near"]], col)
	draw_circle(j["head"], HEAD_R, col)
	if character_id == "kaji":
		_draw_kaji_sword(j)
	_chain([j["shoulder"], j["elbow_near"], j["hand_near"]], col)
	draw_circle(j["hand_near"], _u(9.0), col)
	if character_id == "udin":
		draw_circle(j["hand_far"], _u(9.0), far)


func _sword_dir() -> Vector2:
	var f := float(_facing())
	# Pose ready promosi sw=150 derajat (0=bawah, 90=depan, 180=atas)
	# -> vektor (sin150, cos150) = (0.5, -0.866) menghadap kanan.
	var ang := deg_to_rad(150.0)
	if combat_pose in ["slash", "heavy_slash"]:
		ang = deg_to_rad(lerpf(232.0, 58.0, smoothstep(0.0, 1.0,
			clampf((combat_pose_t - 0.30) / 0.35, 0.0, 1.0))))
	elif combat_pose == "thrust":
		ang = deg_to_rad(96.0)
	return Vector2(sin(ang) * f, cos(ang))


func _draw_kaji_sword(j: Dictionary) -> void:
	var hand: Vector2 = j["hand_near"]
	var dir := _sword_dir()
	var blade := _c("#7fd8ff")
	_seg(hand - dir * _u(22.0), hand + dir * _u(170.0), blade, _u(8.0))
	var g0 := hand + dir * _u(16.0)
	var perp := Vector2(-dir.y, dir.x)
	_seg(g0 - perp * _u(17.0), g0 + perp * _u(17.0), blade, _u(8.0))


# --- Zeno: Body + api heat-grid persis StickmanDark.tsx ---------------------
# Rim crimson 3px layar pada skala promosi 1.8 = 1.667 unit dunia,
# opacity 0.9; badan #08080b, jauh #0d0d12, kepalan r10, mata pixel
# sel 9px layar = 5 unit. Api: emitter tiap 13 unit sepanjang badan,
# 4 partikel per emitter, splat ke heat grid sel 10px layar = 5.556
# unit, ambang 0.62/1.05, rim satu sel #4a1830, ujung bara #b02a33,
# kolam api di kaki. Grid dihitung ulang 30x/detik dan digambar
# sebagai run mendatar menyatu supaya ringan di HP.

const ZENO_CELL := 10.0 / 1.8 * K
const ZENO_FLAME := Color("#050507")
const ZENO_FLAME_MID := Color("#15101c")
const ZENO_EDGE := Color("#4a1830")
const ZENO_HOT := Color("#b02a33")
var _zeno_cells: Array = []       # [Rect2, Color] run menyatu
var _zeno_front: Array = []       # bara di depan badan
var _zeno_next := 0.0


func _draw_zeno(j: Dictionary) -> void:
	if _time >= _zeno_next or _zeno_cells.is_empty():
		_zeno_next = _time + 1.0 / 20.0
		_compute_zeno_flames(j)
	for cell in _zeno_cells:
		draw_rect(cell[0], _tint(cell[1]))
	var rim := _c("#7a2436")
	rim.a = 0.9
	var rim_w := _u(3.0 / 1.8)
	var body := _c("#08080b")
	var far := _c("#0d0d12")
	var chains := [
		[j["shoulder"], j["elbow_far"], j["hand_far"]],
		[j["hip"], j["knee_far"], j["ankle_far"], j["toe_far"]],
		[j["hip"], j["neck"]],
		[j["hip"], j["knee_near"], j["ankle_near"], j["toe_near"]],
		[j["shoulder"], j["elbow_near"], j["hand_near"]],
	]
	for c in chains:
		_chain(c, rim, LINE_W + rim_w * 2.0)
	draw_circle(j["head"], HEAD_R + rim_w, rim)
	draw_circle(j["hand_far"], _u(10.0) + rim_w, rim)
	draw_circle(j["hand_near"], _u(10.0) + rim_w, rim)
	for i in chains.size():
		_chain(chains[i], far if i < 2 else body)
	draw_circle(j["head"], HEAD_R, body)
	draw_circle(j["hand_far"], _u(10.0), far)
	draw_circle(j["hand_near"], _u(10.0), body)
	# Mata pixel miring marah (sel 5 unit, asal head+(8,2)/1.8 unit).
	var f := float(_facing())
	var e := _u(5.0)
	var ex: float = (j["head"] as Vector2).x + f * _u(8.0 / 1.8)
	var ey: float = (j["head"] as Vector2).y + _u(2.0 / 1.8)
	var pulse := 0.92 + 0.08 * sin(TAU * _time * 30.0 / 45.0)
	var eye := _c("#ff3b30")
	eye.a = pulse
	var core := _c("#ffd0c0")
	# eyeCells(ex-31/1.8, +1) dan eyeCells(ex+13/1.8, -1), dicerminkan
	# mengikuti arah hadap.
	var cells := [
		[ex - f * _u(31.0 / 1.8), ey - e, eye],
		[ex - f * _u(31.0 / 1.8) + f * e, ey, eye],
		[ex - f * _u(31.0 / 1.8) + f * e, ey, core],
		[ex + f * _u(13.0 / 1.8), ey, eye],
		[ex + f * _u(13.0 / 1.8) + f * e, ey - e, eye],
		[ex + f * _u(13.0 / 1.8), ey, core],
	]
	for cell in cells:
		var x: float = cell[0] if f > 0.0 else cell[0] - e
		draw_rect(Rect2(x, cell[1], e, e), cell[2])
	for cell in _zeno_front:
		if (cell[0] as Rect2).get_center().distance_to(j["head"]) \
				> HEAD_R + ZENO_CELL * 2.0:
			draw_rect(cell[0], _tint(cell[1]))


func _compute_zeno_flames(j: Dictionary) -> void:
	var frame := _time * 30.0
	# Grid lokal mengikuti rentang sendi + margin api.
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for key in j:
		if j[key] is Vector2:
			lo = lo.min(j[key])
			hi = hi.max(j[key])
	var origin := Vector2(lo.x - 110.0, lo.y - 190.0)
	var gw := int((hi.x + 110.0 - origin.x) / ZENO_CELL) + 1
	var gh := int((10.0 - origin.y) / ZENO_CELL) + 1
	var heat := PackedFloat32Array()
	heat.resize(gw * gh)
	var bounds := [gw, -1, gh, -1]  # x0, x1, y0, y1 sel berapi
	var splat := func(px: float, py: float, r: float, h: float) -> void:
		var cx := (px - origin.x) / ZENO_CELL
		var cy := (py - origin.y) / ZENO_CELL
		var x0 := maxi(0, int(ceil(cx - r - 0.5)))
		var x1 := mini(gw - 1, int(floor(cx + r - 0.5)))
		var y0 := maxi(0, int(ceil(cy - r - 0.5)))
		var y1 := mini(gh - 1, int(floor(cy + r - 0.5)))
		if x0 <= x1 and y0 <= y1:
			bounds[0] = mini(bounds[0], x0)
			bounds[1] = maxi(bounds[1], x1)
			bounds[2] = mini(bounds[2], y0)
			bounds[3] = maxi(bounds[3], y1)
		var r2 := r * r
		for yy in range(y0, y1 + 1):
			var dy := yy + 0.5 - cy
			var row := yy * gw
			for xx in range(x0, x1 + 1):
				var dx := xx + 0.5 - cx
				var d2 := dx * dx + dy * dy
				if d2 < r2:
					heat[row + xx] += h * (1.0 - d2 / r2)
	# Emitter persis sumber: segmen tiap 13 unit + 14 titik kepala.
	var emitters: Array = []  # [Vector2 px, power, out]
	var hip: Vector2 = j["hip"]
	var seg := func(a: Vector2, b: Vector2, power: float) -> void:
		var n := maxi(1, int(round(a.distance_to(b) / _u(13.0))))
		for i in range(n + 1):
			var p := a.lerp(b, float(i) / float(n))
			emitters.append([p, power, signf(p.x - hip.x)])
	seg.call(j["hip"], j["neck"], 1.0)
	seg.call(j["shoulder"], j["elbow_far"], 1.05)
	seg.call(j["elbow_far"], j["hand_far"], 1.15)
	seg.call(j["shoulder"], j["elbow_near"], 1.05)
	seg.call(j["elbow_near"], j["hand_near"], 1.15)
	seg.call(j["hip"], j["knee_far"], 0.8)
	seg.call(j["knee_far"], j["ankle_far"], 0.7)
	seg.call(j["hip"], j["knee_near"], 0.8)
	seg.call(j["knee_near"], j["ankle_near"], 0.7)
	for i in range(14):
		var an := TAU * float(i) / 14.0
		var p: Vector2 = j["head"] + Vector2(cos(an), sin(an)) * HEAD_R
		emitters.append([p, 1.35 if sin(an) < 0.3 else 0.8, cos(an)])
	var periods := [30.0, 36.0, 45.0, 60.0]
	_zeno_front = []
	for ei in emitters.size():
		var em: Array = emitters[ei]
		for k in range(3):
			var seed := ei * 3 + k
			var period: float = periods[int(_hash(seed * 3 + 1) * 4.0) % 4]
			var off: float = floor(_hash(seed * 5 + 2) * period)
			var t: float = frame + off
			var u := fmod(t, period) / period
			var cyc := int(floor(t / period)) % int(180.0 / period)
			var r1 := _hash(seed * 1009 + cyc * 37 + 11)
			var r2 := _hash(seed * 2011 + cyc * 53 + 23)
			var r3 := _hash(seed * 3011 + cyc * 71 + 41)
			var power: float = em[1]
			# Sumber (skala layar 1.8): rise*S*0.62, wob px layar,
			# drift*S*0.6 -> unit dunia: rise*0.62, wob/1.8, drift*0.6.
			var rise := (95.0 + 200.0 * r1) * power \
				* (u * 0.55 + u * u * 0.45) * 0.62
			var wob := sin(u * TAU * (0.8 + r2) + r3 * TAU) \
				* (6.0 + 16.0 * u) / 1.8
			var drift: float = em[2] * (10.0 + 26.0 * r2) * u * 0.6
			var base: Vector2 = em[0]
			var px := base.x + _u((r3 - 0.5) * 16.0 / 1.8 + wob + drift)
			var py := base.y - _u(rise)
			var size := (2.5 + 1.5 * r2) * power * pow(1.0 - u, 0.85) + 0.4
			var h := 0.8 * 1.3 * (1.0 - u)  # 3 partikel, kepadatan sama
			if k == 2 and r1 > 0.78 and u > 0.3:
				if r3 > 0.55:
					var gx: float = floor(px / ZENO_CELL) * ZENO_CELL
					var gy: float = floor(py / ZENO_CELL) * ZENO_CELL
					_zeno_front.append([Rect2(gx, gy, ZENO_CELL,
						ZENO_CELL), ZENO_HOT])
				else:
					splat.call(px, py, 0.75, 1.0)
			else:
				splat.call(px, py, size, h)
				splat.call(px - _u(wob * 0.35),
					py + size * ZENO_CELL * 0.95, size * 0.8, h * 0.8)
	# Kolam api rendah di kaki.
	for i in range(44):
		var period: float = periods[i % 4]
		var t: float = frame + floor(_hash(7000 + i * 13) * period)
		var u := fmod(t, period) / period
		var cyc := int(floor(t / period)) % int(180.0 / period)
		var gx: float = (_hash(7100 + i * 1009 + cyc * 37) - 0.5) * _u(330.0 * 0.62)
		var gy: float = -_u(2.0 / 1.8) - u * _u((40.0
			+ 70.0 * _hash(7200 + i * 2011 + cyc * 53)) / 1.8)
		splat.call(gx, gy, 2.4 * (1.0 - u) + 0.5, 0.75 * (1.0 - u))
	# Ambang + rim satu sel, digabung jadi run mendatar.
	_zeno_cells = []
	for yy in range(maxi(0, bounds[2] - 1), mini(gh - 1, bounds[3] + 1) + 1):
		if origin.y + yy * ZENO_CELL >= 0.0:
			continue
		var run_col := Color(0, 0, 0, 0)
		var run_start := maxi(0, bounds[0] - 1)
		var row := yy * gw
		for xx in range(maxi(0, bounds[0] - 1),
				mini(gw - 1, bounds[1] + 1) + 2):
			var col := Color(0, 0, 0, 0)
			if xx < gw:
				var h := heat[row + xx]
				if h >= 0.62:
					col = ZENO_FLAME if h >= 1.05 else ZENO_FLAME_MID
				else:
					var hot_below := yy + 1 < gh \
						and heat[row + gw + xx] >= 0.62
					var hot_left := xx > 0 and heat[row + xx - 1] >= 0.62
					var hot_right := xx + 1 < gw \
						and heat[row + xx + 1] >= 0.62
					var hot_above := yy > 0 \
						and heat[row - gw + xx] >= 0.62
					if hot_below or hot_left or hot_right or hot_above:
						var tip: bool = hot_below and not hot_left \
							and not hot_right
						var fl := _hash(xx * 733 + yy * 911
							+ int(frame / 3.0) % 60 * 131)
						col = ZENO_HOT if tip and fl > 0.62 \
							else ZENO_EDGE
			if col != run_col:
				if run_col.a > 0.0:
					_zeno_cells.append([Rect2(
						origin.x + run_start * ZENO_CELL,
						origin.y + yy * ZENO_CELL,
						(xx - run_start) * ZENO_CELL, ZENO_CELL),
						run_col])
				run_col = col
				run_start = xx

# --- Zeton: MuscleArm + fringe persis StickmanZetonV3.tsx -------------------
# Poligon otot meruncing membengkak (halfW/bulge sumber), deltoid
# elips 37x33, kepalan r19, garis definisi 4.5/3.6 opacity
# 0.65/0.55/0.7, sisi jauh #1f6fb8 opacity 0.85 garis #0e3a5e,
# kepala solid biru r30 + poni kurva sumber, tanpa garis tepi.

func _muscle_outline(a: Vector2, b: Vector2, half0: float,
		half1: float, bulge: float, bulge_at: float,
		side_flip: bool = false) -> Array:
	var d := b - a
	var len := maxf(d.length(), 1.0)
	var u := d / len
	var n := Vector2(-u.y, u.x)
	if n.y > 0.0:
		n = -n
	if side_flip:
		n = -n
	var top: Array = []
	var bot: Array = []
	for i in range(15):
		var t := float(i) / 14.0
		var c := a + d * t
		var base := lerpf(half0, half1, t)
		var cap := sqrt(maxf(0.12,
			1.0 - pow(absf(t - 0.5) * 2.0, 6.0) * 0.55))
		var g := exp(-pow((t - bulge_at) / 0.34, 2.0))
		top.append(c + n * (base + bulge * g) * cap)
		bot.append(c - n * base * 0.92 * cap)
	bot.reverse()
	return top + bot


func _along(a: Vector2, b: Vector2, t: float, side: float,
		side_flip: bool = false) -> Vector2:
	var d := b - a
	var len := maxf(d.length(), 1.0)
	var u := d / len
	var n := Vector2(-u.y, u.x)
	if n.y > 0.0:
		n = -n
	if side_flip:
		n = -n
	return a + d * t + n * side


func _curve_pts(p: Array, n: int = 24) -> Array:
	var out: Array = []
	var segs := p.size() - 1
	for j in range(n + 1):
		var t := float(j) / float(n) * float(segs)
		var i := mini(segs - 1, int(floor(t)))
		var k := t - float(i)
		var p0: Vector2 = p[maxi(0, i - 1)]
		var p1: Vector2 = p[i]
		var p2: Vector2 = p[i + 1]
		var p3: Vector2 = p[mini(segs, i + 2)]
		var cr := func(a: float, b: float, c: float, dd: float) -> float:
			return 0.5 * (2.0 * b + (-a + c) * k
				+ (2.0 * a - 5.0 * b + 4.0 * c - dd) * k * k
				+ (-a + 3.0 * b - 3.0 * c + dd) * k * k * k)
		out.append(Vector2(cr.call(p0.x, p1.x, p2.x, p3.x),
			cr.call(p0.y, p1.y, p2.y, p3.y)))
	return out


func _muscle_arm(shoulder: Vector2, elbow: Vector2, hand: Vector2,
		fill: Color, line: Color) -> void:
	var d := elbow - shoulder
	var dlen := maxf(d.length(), 1.0)
	var delt_c := shoulder + d / dlen * _u(20.0) + Vector2(0, -_u(3.0))
	_poly(_muscle_outline(elbow, hand, _u(27.0), _u(13.0),
		_u(15.0), 0.3, true), fill)
	_poly(_muscle_outline(shoulder, elbow, _u(34.0), _u(24.0),
		_u(20.0), 0.45), fill)
	_ellipse(delt_c, _u(37.0), _u(33.0), fill, d.angle())
	draw_circle(hand, _u(19.0), fill)
	var delt_line := _curve_pts([
		_along(shoulder, elbow, 0.36, _u(23.0)),
		_along(shoulder, elbow, 0.44, _u(8.0)),
		_along(shoulder, elbow, 0.4, -_u(14.0))])
	var biceps_line := _curve_pts([
		_along(shoulder, elbow, 0.18, _u(13.0)),
		_along(shoulder, elbow, 0.48, _u(22.0)),
		_along(shoulder, elbow, 0.8, _u(11.0))])
	var vein := _curve_pts([
		_along(elbow, hand, 0.12, _u(14.0), true),
		_along(elbow, hand, 0.38, _u(7.0), true),
		_along(elbow, hand, 0.62, _u(12.0), true),
		_along(elbow, hand, 0.88, _u(5.0), true)])
	var lc := line
	lc.a = 0.65
	_chain(delt_line, lc, _u(4.5))
	lc.a = 0.55
	_chain(biceps_line, lc, _u(4.5))
	lc.a = 0.7
	_chain(vein, lc, _u(3.6))


func _draw_zeton(j: Dictionary) -> void:
	var f := float(_facing())
	var body := _c("#35a2ff")
	var far := _blend_over(_c("#1f6fb8"), 0.85)
	var neck: Vector2 = j["neck"]
	var shoulder_near := neck + Vector2(f * _u(17.0), _u(4.0))
	var shoulder_far := neck + Vector2(-f * _u(17.0), _u(4.0))
	# Urutan sumber: lengan+kaki jauh (opacity 0.85), torso, kaki
	# dekat, kepala+poni, lengan dekat.
	var far_line := _c("#0e3a5e")
	_muscle_arm(shoulder_far, j["elbow_far"], j["hand_far"],
		far, far_line)
	_chain([j["hip"], j["knee_far"], j["ankle_far"], j["toe_far"]], far)
	_seg(j["hip"], neck, body)
	_chain([j["hip"], j["knee_near"], j["ankle_near"], j["toe_near"]], body)
	draw_circle(j["head"], HEAD_R, body)
	# Poni: titik kurva sumber (dicerminkan mengikuti arah hadap).
	var head: Vector2 = j["head"]
	var fringe_src := [
		Vector2(-0.92, -0.28), Vector2(-0.55, -0.98),
		Vector2(0.25, -1.02), Vector2(0.95, -0.55),
		Vector2(0.72, 0.12), Vector2(0.42, -0.34),
		Vector2(-0.1, -0.52), Vector2(-0.62, -0.42)]
	var fringe_pts: Array = []
	for p in fringe_src:
		fringe_pts.append(head + Vector2(f * p.x, p.y) * HEAD_R)
	_poly(_curve_pts(fringe_pts, 48), _c("#17120f"))
	_muscle_arm(shoulder_near, j["elbow_near"], j["hand_near"],
		body, _c("#14507f"))


# --- Yui: Figure + Katana + aura persis StickmanSamuraiPixel.tsx ------------
# Baju (kimono/obi/hakama/sandal/lengan lebar) = bentuk poligon
# sumber dirasterkan ke grid sel 10px layar skala 2.18 = 4.587 unit,
# sel mengambil bentuk teratas di pusatnya, stroke jadi garis dalam
# satu sel. Kepala/rambut/wajah/sarung/katana halus persis sumber.
# Aura oranye heat-grid sumber (glow bilah + sedikit api).
# Raster + aura dihitung ulang 30x/detik, digambar run menyatu.

const YUI_CELL := 10.0 / 2.18 * K
var _yui_cells: Array = []
var _yui_aura_back: Array = []
var _yui_aura_front: Array = []
var _yui_next := 0.0


func _yui_axis(j: Dictionary) -> Vector2:
	var f := float(_facing())
	if combat_pose in ["katana_down", "katana_diag", "nukitsuke",
			"ultimate"]:
		var ang := lerpf(-2.2, 0.6, smoothstep(0.0, 1.0,
			clampf((combat_pose_t - 0.30) / 0.35, 0.0, 1.0)))
		if combat_pose == "ultimate":
			ang = lerpf(-2.2, 0.6, smoothstep(0.0, 1.0,
				clampf((combat_pose_t - 0.72) / 0.16, 0.0, 1.0)))
		return Vector2(cos(ang) * f, sin(ang))
	if combat_pose == "katana_thrust":
		return Vector2(f, -0.05).normalized()
	# Sumbu siaga sumber 100 derajat dari bawah.
	return Vector2(sin(deg_to_rad(100.0)) * f,
		cos(deg_to_rad(100.0))).normalized()


func _draw_yui(j: Dictionary) -> void:
	var f := float(_facing())
	var hip: Vector2 = j["hip"]
	var neck: Vector2 = j["neck"]
	var head: Vector2 = j["head"]
	var torso_dir := (neck - hip).normalized()
	# torsoPerp persis rumus sumber perp(dir)=(-dir.y, dir.x).
	var torso_perp := Vector2(-torso_dir.y, torso_dir.x)
	var waist := hip.lerp(neck, 0.22)
	var chest := hip.lerp(neck, 0.78)
	var axis := _yui_axis(j)
	var hand_near: Vector2 = j["hand_near"]
	var hand_far := hand_near - axis * _u(34.0)
	var guard := hand_near + axis * _u(14.0)
	var tip := guard + axis * _u(235.0)
	var pommel := guard - axis * _u(62.0)

	if _time >= _yui_next or _yui_cells.is_empty():
		_yui_next = _time + 1.0 / 30.0
		_compute_yui_pixel(j, torso_dir, torso_perp, waist, chest,
			hand_near, hand_far)
		_compute_yui_aura(guard, tip, hand_near, hand_far)

	# Kuncir panjang di belakang semuanya (poligon sumber).
	var tie := head + Vector2(-f * HEAD_R * 0.72, -HEAD_R * 0.78)
	var tail_pts: Array = []
	for i in range(9):
		var t := float(i) / 8.0
		tail_pts.append(Vector2(
			tie.x - f * _u(24.0 * sin(t * PI * 0.8) + 6.0 * t),
			tie.y + _u(228.0) * t))
	var tail_w := func(t: float) -> float:
		return _u(14.5 * (1.0 - t * 0.8) + 2.0)
	var tail_poly: Array = []
	for i in range(9):
		tail_poly.append(tail_pts[i]
			+ Vector2(-f * tail_w.call(float(i) / 8.0), 0))
	tail_poly.append(tail_pts[8])
	for i in range(8, -1, -1):
		tail_poly.append(tail_pts[i]
			+ Vector2(f * tail_w.call(float(i) / 8.0) * 0.8, 0))
	_poly(tail_poly, _c("#2a1d24"))
	var hi_pts: Array = []
	for i in range(9):
		hi_pts.append(tail_pts[i]
			+ Vector2(-f * tail_w.call(float(i) / 8.0) * 0.35, 0))
	var hi := _c("#54384a")
	hi.a = 0.8
	_chain(hi_pts, hi, _u(2.2))

	# Baju pixel + kaki/tangan halus digambar dalam urutan sumber
	# lewat daftar lapisan yang disimpan _compute_yui_pixel.
	for layer in _yui_cells:
		if layer[0] == "head_marker":
			_draw_yui_head(j, tie)
		elif layer[0] == "cells":
			for cell in layer[1]:
				draw_rect(cell[0], _tint(cell[1]))
		elif layer[0] == "seg":
			_seg(layer[1], layer[2], _tint(layer[3]), layer[4])
		elif layer[0] == "poly":
			_poly(layer[1], _tint(layer[2]))
		elif layer[0] == "circ":
			draw_circle(layer[1], layer[2], _tint(layer[3]))


	# Aura belakang, katana, aura depan.
	for cell in _yui_aura_back:
		var col: Color = _tint(cell[1])
		col.a = cell[1].a
		draw_rect(cell[0], col)
	if sheathed:
		_seg(hip - axis * _u(120.0), hip + axis * _u(96.0),
			_c("#232946"), _u(15.0))
		draw_circle(hip + axis * _u(100.0), _u(12.0), _c("#c9973f"))
	else:
		_draw_katana(guard, tip, pommel, axis, hand_near, hand_far)
	for cell in _yui_aura_front:
		var col2: Color = _tint(cell[1])
		col2.a = cell[1].a
		draw_rect(cell[0], col2)


func _draw_yui_head(j: Dictionary, tie: Vector2) -> void:
	var f := float(_facing())
	var head: Vector2 = j["head"]
	# Kepala, tutup rambut, wajah.
	draw_circle(head, HEAD_R, _c("#f0cdb2"))
	draw_arc(head, HEAD_R, 0.0, TAU, 48, _c("#b98a6d"), _u(1.6), true)
	var cap: Array = []
	# Busur dari (-R, 6) mengelilingi atas ke (0.92R, -0.35R).
	var a0 := atan2(_u(6.0), -f * HEAD_R)
	var a1 := atan2(-HEAD_R * 0.35, f * HEAD_R * 0.92)
	var a_end := a1 + TAU if f > 0.0 else a1
	cap.append(head + Vector2(-f * HEAD_R, _u(6.0)))
	for i in range(1, 29):
		var a := lerpf(a0, a_end, float(i) / 28.0)
		cap.append(head + Vector2(cos(a), sin(a)) * HEAD_R)
	# Dua kurva kuadrat sumber, disampling (bukan titik kontrolnya).
	var quad := func(p0: Vector2, pc: Vector2, p1: Vector2,
			last: int = 8) -> void:
		for i in range(1, last + 1):
			var t := float(i) / 8.0
			cap.append(p0.lerp(pc, t).lerp(pc.lerp(p1, t), t))
	quad.call(head + Vector2(f * HEAD_R * 0.92, -HEAD_R * 0.35),
		head + Vector2(f * _u(4.0), -HEAD_R * 0.28),
		head + Vector2(-f * HEAD_R * 0.55, -HEAD_R * 0.1))
	quad.call(head + Vector2(-f * HEAD_R * 0.55, -HEAD_R * 0.1),
		head + Vector2(-f * HEAD_R * 0.95, -_u(2.0)),
		head + Vector2(-f * HEAD_R, _u(6.0)), 7)
	_poly(cap, _c("#2a1d24"))
	# Jambul samping di sisi belakang (depan telinga).
	_seg(head + Vector2(-f * HEAD_R * 0.82, -_u(4.0)),
		head + Vector2(-f * HEAD_R * 0.78, HEAD_R * 0.95),
		_c("#2a1d24"), _u(7.0))
	# Ikat + pin rambut.
	draw_circle(tie, _u(8.0), _c("#e56b8c"))
	draw_arc(tie, _u(8.0), 0.0, TAU, 24, _c("#b84a6b"), _u(1.6), true)
	_seg(tie + Vector2(-f * _u(13.0), -_u(9.0)),
		tie + Vector2(f * _u(12.0), _u(7.0)), _c("#c9973f"), _u(3.0))
	draw_circle(tie + Vector2(-f * _u(14.0), -_u(10.0)), _u(4.5),
		_c("#e56b8c"))
	# Mata elips + bulu mata, mulut kecil, blush.
	_ellipse(head + Vector2(f * _u(13.0), _u(1.0)),
		_u(3.4), _u(5.0), _c("#241a20"))
	_seg(head + Vector2(f * _u(16.0), -_u(4.0)),
		head + Vector2(f * _u(21.0), -_u(7.0)), _c("#241a20"), _u(2.6))
	_seg(head + Vector2(f * _u(15.0), _u(13.0)),
		head + Vector2(f * _u(20.0), _u(12.0)), _c("#a85d68"), _u(2.4))
	var blush := _c("#e56b8c")
	blush.a = 0.35
	_ellipse(head + Vector2(f * _u(4.0), _u(10.0)),
		_u(6.0), _u(3.4), blush)


func _draw_katana(guard: Vector2, tip: Vector2, pommel: Vector2,
		axis: Vector2, hand_near: Vector2, hand_far: Vector2) -> void:
	var ax_p := Vector2(-axis.y, axis.x)
	var blade_pt := func(t: float, off: float) -> Vector2:
		var base := guard.lerp(tip, t)
		var curve := sin(t * PI) * _u(5.0)
		return base + ax_p * (off - curve)
	var edge_pts: Array = []
	var spine_pts: Array = []
	for i in range(11):
		var t := float(i) / 10.0
		var wdt := _u(4.6 * (1.0 - t * 0.55))
		edge_pts.append(blade_pt.call(t, -wdt))
		spine_pts.append(blade_pt.call(t, wdt))
	var blade_poly: Array = spine_pts.duplicate()
	var rev := edge_pts.duplicate()
	rev.reverse()
	blade_poly.append_array(rev)
	_poly(blade_poly, _c("#dfe8f2"))
	var edge_line: Array = []
	var spine_line: Array = []
	for p in edge_pts:
		edge_line.append(p + ax_p * _u(2.4))
	for p in spine_pts:
		spine_line.append(p - ax_p * _u(1.6))
	var steel_edge := _c("#ffffff")
	steel_edge.a = 0.9
	_chain(edge_line, steel_edge, _u(1.8))
	var steel_shade := _c("#9fb2c8")
	steel_shade.a = 0.8
	_chain(spine_line, steel_shade, _u(1.6))
	# Gagang + belah ketupat anyaman.
	_poly([pommel + ax_p * _u(5.5), guard + ax_p * _u(5.5),
		guard - ax_p * _u(5.5), pommel - ax_p * _u(5.5)], _c("#232946"))
	for i in range(6):
		var c := pommel.lerp(guard, 0.1 + i * 0.16)
		var wrap := _c("#8d99c9")
		wrap.a = 0.9
		_poly([c + axis * _u(4.0), c + ax_p * _u(3.4),
			c - axis * _u(4.0), c - ax_p * _u(3.4)], wrap)
	# Tsuba elips + tutup pommel.
	_ellipse(guard, _u(6.0), _u(15.0), _c("#c9973f"), axis.angle())
	draw_circle(pommel, _u(6.0), _c("#c9973f"))
	# Dua tangan menggenggam + garis jari.
	for hi2 in range(2):
		var h := hand_far if hi2 == 0 else hand_near
		draw_circle(h, _u(9.5), _c("#c99a7d") if hi2 == 0
			else _c("#f0cdb2"))
		draw_arc(h, _u(9.5), 0.0, TAU, 24, _c("#b98a6d"), _u(1.6), true)
		for o in [-4.5, 0.0, 4.5]:
			_seg(h + axis * _u(o) - ax_p * _u(8.0),
				h + axis * _u(o) + ax_p * _u(3.0),
				_c("#b98a6d"), _u(1.7))


## Bentuk pixel Yui persis sumber, dirasterkan per lapisan urutan
## gambar: lengan jauh, sarung (halus), kaki belakang, torso+obi,
## kaki depan, lengan dekat. Lapisan halus (kaki/tangan kulit,
## sarung) disisipkan di urutan yang sama.
func _compute_yui_pixel(j: Dictionary, torso_dir: Vector2,
		torso_perp: Vector2, waist: Vector2, chest: Vector2,
		hand_near: Vector2, hand_far: Vector2) -> void:
	var f := float(_facing())
	var hip: Vector2 = j["hip"]
	var neck: Vector2 = j["neck"]
	var layers: Array = []
	# Lengan lebar (tamoto) sumber.
	var sleeve := func(elbow: Vector2, hand: Vector2, col: String,
			shade: String, drop: float) -> Array:
		var hem_y := maxf(elbow.y, waist.y) + _u(drop)
		var top_a := elbow + Vector2(-f * _u(13.0), -_u(8.0))
		var top_b := elbow.lerp(hand, 0.38)
		var bot_b := Vector2(top_b.x - f * _u(6.0), hem_y)
		var bot_a := Vector2(top_a.x - f * _u(10.0), hem_y + _u(6.0))
		var quad := [top_a, top_b, bot_b, bot_a]
		return [
			["poly", quad, Color(col), Color(shade)],
			["seg", bot_a, bot_b, _u(2.4), Color("#f3e5cf"), 1.0, []],
			["seg", top_a.lerp(bot_a, 0.25), top_b.lerp(bot_b, 0.25),
				_u(1.6), Color(shade), 0.7, quad],
		]
	# Hakama kaki sumber.
	var hakama := func(knee: Vector2, foot: Vector2, col: String,
			far: bool) -> Array:
		var ankle := knee.lerp(foot, 0.82)
		var sgn := -f if far else f
		var hip_side := hip + Vector2(sgn * _u(14.0 if far else 12.0),
			-_u(16.0))
		var knee_out := knee + Vector2(sgn * _u(17.0 if far else 18.0),
			_u(2.0))
		var hem_out := ankle + Vector2(sgn * _u(15.0 if far else 16.0),
			_u(4.0))
		var hem_in := ankle + Vector2(-sgn * _u(15.0), _u(6.0))
		var knee_in := knee + Vector2(-sgn * _u(16.0 if far else 14.0),
			_u(4.0))
		var hip_in := hip + Vector2(-sgn * _u(10.0 if far else 8.0),
			-_u(10.0))
		var quad := [hip_side, knee_out, hem_out, hem_in, knee_in, hip_in]
		return [
			["poly", quad, Color(col),
				Color("#212c4b" if far else "#46598c")],
			["seg", hip_side.lerp(knee_out, 0.3),
				hem_out.lerp(hem_in, 0.35), _u(1.7),
				Color("#46598c"), 0.85, quad],
			["seg", hip_in.lerp(knee_in, 0.3),
				hem_out.lerp(hem_in, 0.72), _u(1.7),
				Color("#46598c"), 0.85, quad],
			["seg", hem_out, hem_in, _u(2.2), Color("#46598c"), 1.0, []],
			["seg", foot + Vector2(-f * _u(11.0), _u(3.0)),
				foot + Vector2(f * _u(15.0), _u(3.0)), _u(4.5),
				Color("#2a2130"), 1.0, []],
			["seg", foot + Vector2(f * _u(2.0), _u(2.0)),
				foot + Vector2(f * _u(7.0), -_u(7.0)), _u(2.4),
				Color("#e56b8c"), 1.0, []],
		]
	# 1) Lengan jauh pixel + tangan kulit halus.
	var far_shapes: Array = [["seg", neck, j["elbow_far"], LINE_W,
		Color("#0f4748"), 1.0, []]]
	far_shapes.append_array(sleeve.call(j["elbow_far"], hand_far,
		"#0f4748", "#0c3a3d", 48.0))
	layers.append(["cells", _rasterize(far_shapes)])
	layers.append(["seg", j["elbow_far"], hand_far,
		Color("#c99a7d"), _u(11.0)])
	# 2) Sarung katana halus.
	var saya_top := waist + torso_perp * _u(20.0) + Vector2(0, _u(8.0))
	var saya_dir := Vector2(sin(deg_to_rad(-58.0)) * f,
		cos(deg_to_rad(-58.0)))
	var saya_end := saya_top + saya_dir * _u(118.0)
	var saya_perp := Vector2(-saya_dir.y, saya_dir.x)
	layers.append(["poly", [saya_top + saya_perp * _u(6.0),
		saya_end + saya_perp * _u(4.5), saya_end - saya_perp * _u(4.5),
		saya_top - saya_perp * _u(6.0)], Color("#2a2130")])
	layers.append(["seg", saya_top + Vector2(f * _u(2.0), _u(6.0)),
		saya_top + Vector2(-f * _u(8.0), _u(30.0)),
		Color("#ff8c2e"), _u(3.0)])
	layers.append(["circ", saya_top + Vector2(-f * _u(8.0), _u(33.0)),
		_u(4.0), Color("#ff8c2e")])
	# 3) Kaki belakang: betis kulit halus + hakama pixel.
	layers.append(["seg", j["knee_far"], j["ankle_far"],
		Color("#c99a7d"), _u(11.0)])
	layers.append(["cells", _rasterize(hakama.call(j["knee_far"],
		j["toe_far"], "#212c4b", true))])
	# 4) Torso kimono + kerah + obi + pita belakang (pixel).
	var shoulder_b := neck + torso_perp * _u(19.0)
	var shoulder_f := neck - torso_perp * _u(15.0)
	var waist_b := waist + torso_perp * _u(26.0)
	var waist_f := waist - torso_perp * _u(24.0)
	var skirt_b := hip + torso_perp * _u(30.0) + Vector2(-f * _u(4.0),
		_u(26.0))
	var skirt_f := hip - torso_perp * _u(27.0) + Vector2(f * _u(6.0),
		_u(24.0))
	var torso_quad := [shoulder_b, shoulder_f, waist_f, skirt_f,
		skirt_b, waist_b]
	var collar_top := neck + Vector2(f * _u(3.0), -_u(4.0))
	var collar_cross := chest.lerp(waist, 0.08)
	var obi_top := hip.lerp(neck, 0.34)
	var obi_bot := hip.lerp(neck, 0.1)
	var obi_quad := [obi_top + torso_perp * _u(27.0),
		obi_top - torso_perp * _u(25.0), obi_bot - torso_perp * _u(26.0),
		obi_bot + torso_perp * _u(28.0)]
	var bow_c := obi_top.lerp(obi_bot, 0.5) + torso_perp * _u(30.0)
	var bow_tail1 := bow_c + Vector2(-f * _u(16.0), _u(64.0))
	var bow_tail2 := bow_c + Vector2(f * _u(4.0), _u(70.0))
	var torso_shapes := [
		["poly", torso_quad, Color("#17635f"), Color("#0c3a3d")],
		["seg", collar_top, collar_cross, _u(5.2),
			Color("#f3e5cf"), 1.0, torso_quad],
		["seg", collar_top + torso_perp * _u(10.0),
			collar_cross - torso_perp * _u(2.0), _u(5.2),
			Color("#f3e5cf"), 1.0, torso_quad],
		["seg", collar_cross, waist_f + Vector2(-f * _u(2.0), _u(2.0)),
			_u(2.2), Color("#0c3a3d"), 0.8, torso_quad],
		["poly", obi_quad, Color("#7a3b5e"), Color("#5d2c47")],
		["seg", obi_top.lerp(obi_bot, 0.5) + torso_perp * _u(27.0),
			obi_top.lerp(obi_bot, 0.5) - torso_perp * _u(25.0),
			_u(2.4), Color("#c9973f"), 0.9, obi_quad],
		["poly", [bow_c, bow_c + Vector2(-f * _u(30.0), -_u(17.0)),
			bow_c + Vector2(-f * _u(34.0), _u(11.0))],
			Color("#9a4a72"), Color("#5d2c47")],
		["poly", [bow_c, bow_c + Vector2(-f * _u(8.0), -_u(26.0)),
			bow_c + Vector2(f * _u(10.0), -_u(8.0))],
			Color("#9a4a72"), Color("#5d2c47")],
		["poly", [bow_c + Vector2(-f * _u(7.0), _u(4.0)),
			bow_c + Vector2(f * _u(3.0), _u(6.0)), bow_tail2, bow_tail1],
			Color("#5d2c47"), Color("#7a3b5e")],
		["circ", bow_c, _u(6.5), Color("#5d2c47"), Color("#7a3b5e")],
	]
	layers.append(["cells", _rasterize(torso_shapes)])
	# 5) Kaki depan.
	layers.append(["seg", j["knee_near"], j["ankle_near"],
		Color("#f0cdb2"), _u(11.0)])
	layers.append(["cells", _rasterize(hakama.call(j["knee_near"],
		j["toe_near"], "#2c3a63", false))])
	# 6) Lengan dekat pixel + tangan kulit halus. Kepala digambar
	# sesudah lapisan ini di _draw_yui? Sumber: kepala sebelum
	# lengan dekat. Lapisan ini disimpan terpisah di akhir daftar
	# dan _draw_yui menggambar kepala di antaranya lewat penanda.
	layers.append(["head_marker"])
	var near_shapes: Array = [["seg", neck, j["elbow_near"], LINE_W,
		Color("#17635f"), 1.0, []]]
	near_shapes.append_array(sleeve.call(j["elbow_near"], hand_near,
		"#17635f", "#0c3a3d", 52.0))
	layers.append(["cells", _rasterize(near_shapes)])
	layers.append(["seg", j["elbow_near"], hand_near,
		Color("#f0cdb2"), _u(11.0)])
	_yui_cells = layers


## Rasterkan bentuk ke grid YUI_CELL persis PixelLayer sumber:
## sel = bentuk teratas yang menutupi pusat sel; stroke poligon =
## garis dalam sejauh 0.62 sel dari tepi; segmen lebar maks(w/2,
## 0.56 sel). Dioptimalkan: tiap bentuk hanya menyentuh sel di
## kotak pembatasnya, poligon diisi scanline. Hasil run menyatu.
func _rasterize(shapes: Array) -> Array:
	var min_v := Vector2(1e9, 1e9)
	var max_v := Vector2(-1e9, -1e9)
	for sh in shapes:
		var pts: Array = []
		if sh[0] == "poly":
			pts = sh[1]
		elif sh[0] == "seg":
			pts = [sh[1], sh[2]]
		else:
			pts = [sh[1] + Vector2(-sh[2], -sh[2]),
				sh[1] + Vector2(sh[2], sh[2])]
		for p in pts:
			min_v = min_v.min(p - Vector2(YUI_CELL, YUI_CELL))
			max_v = max_v.max(p + Vector2(YUI_CELL, YUI_CELL))
	var gx0 := int(floor(min_v.x / YUI_CELL))
	var gy0 := int(floor(min_v.y / YUI_CELL))
	var gw := int(floor(max_v.x / YUI_CELL)) - gx0 + 1
	var gh := int(floor(max_v.y / YUI_CELL)) - gy0 + 1
	var grid: Array = []
	grid.resize(gw * gh)
	grid.fill(Color(0, 0, 0, 0))
	for sh in shapes:
		if sh[0] == "poly":
			_raster_poly(grid, gw, gh, gx0, gy0, sh[1], sh[2],
				sh[3] if sh.size() > 3 else Color(0, 0, 0, 0))
		elif sh[0] == "seg":
			_raster_seg(grid, gw, gh, gx0, gy0, sh)
		else:
			_raster_circ(grid, gw, gh, gx0, gy0, sh)
	var out: Array = []
	for yy in range(gh):
		var run_col := Color(0, 0, 0, 0)
		var run_start := 0
		var row := yy * gw
		for xx in range(gw + 1):
			var col: Color = grid[row + xx] if xx < gw \
				else Color(0, 0, 0, 0)
			if col != run_col:
				if run_col.a > 0.0:
					out.append([Rect2((gx0 + run_start) * YUI_CELL,
						(gy0 + yy) * YUI_CELL,
						(xx - run_start) * YUI_CELL, YUI_CELL),
						run_col])
				run_col = col
				run_start = xx
	return out


func _raster_poly(grid: Array, gw: int, gh: int, gx0: int, gy0: int,
		pts: Array, fill: Color, stroke: Color) -> void:
	var min_y := 1e9
	var max_y := -1e9
	for p in pts:
		min_y = minf(min_y, p.y)
		max_y = maxf(max_y, p.y)
	var y0 := maxi(0, int(floor(min_y / YUI_CELL)) - gy0)
	var y1 := mini(gh - 1, int(floor(max_y / YUI_CELL)) - gy0)
	var n := pts.size()
	for yy in range(y0, y1 + 1):
		var cy := (gy0 + yy) * YUI_CELL + YUI_CELL * 0.5
		var xs: Array = []
		for i in range(n):
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[(i + 1) % n]
			if (a.y > cy) != (b.y > cy):
				xs.append(a.x + (b.x - a.x) * (cy - a.y) / (b.y - a.y))
		xs.sort()
		var row := yy * gw
		for k in range(0, xs.size() - 1, 2):
			var xa := maxi(0, int(ceil((xs[k] - YUI_CELL * 0.5)
				/ YUI_CELL)) - gx0)
			var xb := mini(gw - 1, int(floor((xs[k + 1]
				- YUI_CELL * 0.5) / YUI_CELL)) - gx0)
			for xx in range(xa, xb + 1):
				grid[row + xx] = fill
	if stroke.a <= 0.0:
		return
	# Garis dalam: sel di dekat tepi yang pusatnya di dalam poligon.
	var lim := YUI_CELL * 0.62
	for i in range(n):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		var ex0 := maxi(0, int(floor((minf(a.x, b.x) - lim)
			/ YUI_CELL)) - gx0)
		var ex1 := mini(gw - 1, int(floor((maxf(a.x, b.x) + lim)
			/ YUI_CELL)) - gx0)
		var ey0 := maxi(0, int(floor((minf(a.y, b.y) - lim)
			/ YUI_CELL)) - gy0)
		var ey1 := mini(gh - 1, int(floor((maxf(a.y, b.y) + lim)
			/ YUI_CELL)) - gy0)
		var ab := b - a
		var len2 := maxf(ab.length_squared(), 0.001)
		for yy in range(ey0, ey1 + 1):
			var cy := (gy0 + yy) * YUI_CELL + YUI_CELL * 0.5
			var row := yy * gw
			for xx in range(ex0, ex1 + 1):
				var c := Vector2((gx0 + xx) * YUI_CELL
					+ YUI_CELL * 0.5, cy)
				var t := clampf((c - a).dot(ab) / len2, 0.0, 1.0)
				if c.distance_squared_to(a + ab * t) < lim * lim \
						and _in_poly(c, pts):
					grid[row + xx] = stroke


func _raster_seg(grid: Array, gw: int, gh: int, gx0: int, gy0: int,
		sh: Array) -> void:
	var a: Vector2 = sh[1]
	var b: Vector2 = sh[2]
	var lim: float = maxf(sh[3] * 0.5, YUI_CELL * 0.56)
	var col: Color = sh[4]
	col.a = sh[5]
	var clip: Array = sh[6]
	var ex0 := maxi(0, int(floor((minf(a.x, b.x) - lim)
		/ YUI_CELL)) - gx0)
	var ex1 := mini(gw - 1, int(floor((maxf(a.x, b.x) + lim)
		/ YUI_CELL)) - gx0)
	var ey0 := maxi(0, int(floor((minf(a.y, b.y) - lim)
		/ YUI_CELL)) - gy0)
	var ey1 := mini(gh - 1, int(floor((maxf(a.y, b.y) + lim)
		/ YUI_CELL)) - gy0)
	var ab := b - a
	var len2 := maxf(ab.length_squared(), 0.001)
	for yy in range(ey0, ey1 + 1):
		var cy := (gy0 + yy) * YUI_CELL + YUI_CELL * 0.5
		var row := yy * gw
		for xx in range(ex0, ex1 + 1):
			var c := Vector2((gx0 + xx) * YUI_CELL + YUI_CELL * 0.5, cy)
			var t := clampf((c - a).dot(ab) / len2, 0.0, 1.0)
			if c.distance_squared_to(a + ab * t) <= lim * lim \
					and (clip.is_empty() or _in_poly(c, clip)):
				grid[row + xx] = col


func _raster_circ(grid: Array, gw: int, gh: int, gx0: int, gy0: int,
		sh: Array) -> void:
	var c0: Vector2 = sh[1]
	var r: float = sh[2]
	var ex0 := maxi(0, int(floor((c0.x - r) / YUI_CELL)) - gx0)
	var ex1 := mini(gw - 1, int(floor((c0.x + r) / YUI_CELL)) - gx0)
	var ey0 := maxi(0, int(floor((c0.y - r) / YUI_CELL)) - gy0)
	var ey1 := mini(gh - 1, int(floor((c0.y + r) / YUI_CELL)) - gy0)
	for yy in range(ey0, ey1 + 1):
		var cy := (gy0 + yy) * YUI_CELL + YUI_CELL * 0.5
		var row := yy * gw
		for xx in range(ex0, ex1 + 1):
			var c := Vector2((gx0 + xx) * YUI_CELL + YUI_CELL * 0.5, cy)
			var dd := c.distance_to(c0)
			if dd <= r:
				grid[row + xx] = sh[4] if sh.size() > 4 \
					and dd > r - YUI_CELL * 0.62 else sh[3]


func _in_poly(p: Vector2, pts: Array) -> bool:
	var inside := false
	var jj := pts.size() - 1
	for i in pts.size():
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[jj]
		if (a.y > p.y) != (b.y > p.y) and p.x < (b.x - a.x) \
				* (p.y - a.y) / (b.y - a.y) + a.x:
			inside = not inside
		jj = i
	return inside


## Aura katana heat-grid persis sumber (skala layar 2.18 -> unit:
## jarak layar /2.18). Glow sepanjang bilah + 18 lidah api kecil.
func _compute_yui_aura(guard: Vector2, tip: Vector2,
		hand_near: Vector2, hand_far: Vector2) -> void:
	var frame := _time * 30.0
	var cell := YUI_CELL
	var origin := Vector2(minf(guard.x, tip.x) - 90.0,
		minf(guard.y, tip.y) - 150.0)
	var gw := int((maxf(guard.x, tip.x) + 90.0 - origin.x) / cell) + 1
	var gh := int((maxf(guard.y, tip.y) + 70.0 - origin.y) / cell) + 1
	var heat := PackedFloat32Array()
	heat.resize(gw * gh)
	var splat := func(px: float, py: float, r: float, h: float) -> void:
		var cx := (px - origin.x) / cell
		var cy := (py - origin.y) / cell
		var x0 := maxi(0, int(floor(cx - r)))
		var x1 := mini(gw - 1, int(ceil(cx + r)))
		var y0 := maxi(0, int(floor(cy - r)))
		var y1 := mini(gh - 1, int(ceil(cy + r)))
		var r2 := r * r
		for yy in range(y0, y1 + 1):
			var dy := yy + 0.5 - cy
			var row := yy * gw
			for xx in range(x0, x1 + 1):
				var dx := xx + 0.5 - cx
				var d2 := dx * dx + dy * dy
				if d2 < r2:
					heat[row + xx] += h * (1.0 - d2 / r2)
	var pulse := 0.9 + 0.1 * sin(TAU * frame / 45.0)
	var axis := (tip - guard).normalized()
	var ax_p := Vector2(-axis.y, axis.x)
	for i in range(47):
		var t := float(i) / 46.0
		var c := guard.lerp(tip, t) - ax_p * sin(t * PI) * _u(5.0)
		splat.call(c.x, c.y, 2.3, 0.24 * pulse * (0.75 + 0.45 * t))
		splat.call(c.x, c.y, 1.15, 0.46 * pulse * (0.8 + 0.4 * t))
	for hpos in [hand_near, hand_far]:
		splat.call(hpos.x, hpos.y, 2.0, 0.22 * pulse)
	var periods := [30.0, 36.0, 45.0, 60.0]
	_yui_aura_front = []
	for i in range(18):
		var t0 := 0.06 + 0.9 * _hash(4000 + i * 17)
		var period: float = periods[int(_hash(4100 + i * 19) * 4.0) % 4]
		var off: float = floor(_hash(4200 + i * 23) * period)
		var tt: float = frame + off
		var u := fmod(tt, period) / period
		var cyc := int(floor(tt / period)) % int(180.0 / period)
		var r1 := _hash(4300 + i * 1009 + cyc * 37)
		var r2 := _hash(4400 + i * 2011 + cyc * 53)
		var bx := guard.x + (tip.x - guard.x) * t0
		var by := guard.y + (tip.y - guard.y) * t0
		var rise := _u((34.0 + 78.0 * r1) / 2.18) \
			* (u * 0.6 + u * u * 0.4)
		var wob := _u(sin(u * TAU * (0.8 + r2) + r1 * TAU)
			* (4.0 + 9.0 * u) / 2.18)
		var px := bx + wob + _u(u * 14.0 / 2.18) * float(_facing())
		var py := by - rise
		if i >= 15 and u > 0.45:
			var col := Color("#ffb03a")
			col.a = 0.9
			_yui_aura_front.append([Rect2(floor(px / cell) * cell,
				floor(py / cell) * cell, cell, cell), col])
		else:
			var size := 1.5 * (1.0 - u) + 0.45
			splat.call(px, py, size, 1.0 * (1.0 - u))
			splat.call(px - wob * 0.3, py + size * cell * 0.9,
				size * 0.8, 0.65 * (1.0 - u))
	_yui_aura_back = []
	for yy in range(gh):
		var run_col := Color(0, 0, 0, 0)
		var run_start := 0
		for xx in range(gw + 1):
			var col := Color(0, 0, 0, 0)
			if xx < gw:
				var h := heat[yy * gw + xx]
				if h >= 1.35:
					col = Color("#ffd166")
					col.a = 0.95
				elif h >= 0.75:
					col = Color("#ffb03a")
					col.a = 0.95
				elif h >= 0.4:
					col = Color("#ff7a1a")
					col.a = 0.9
				elif h >= 0.18:
					col = Color("#f26419")
					col.a = 0.45
			if col != run_col:
				if run_col.a > 0.0:
					_yui_aura_back.append([Rect2(
						origin.x + run_start * cell,
						origin.y + yy * cell,
						(xx - run_start) * cell, cell), run_col])
				run_col = col
				run_start = xx
