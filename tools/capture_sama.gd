extends Node2D
## Harness sama-persis v0.8: tiap karakter dirender sendiri pada
## pose, skala layar, dan warna latar yang sama dengan still
## promosi sumbernya (frame 0 skeleton Remotion), plus satu pose
## serangan. Hasil: /tmp/sama-<id>.png + sama-<id>-serang.png,
## lalu tools/sama_sheet.py menyusun lembar perbandingan.
## Run under a display (or Xvfb):
##   godot --path . res://tools/capture_sama.tscn

const K := 1.05  # px game per unit dunia promosi (figure.gd)

var fig: Node2D
var bg := Color("#111216")
var t := 0.0
var step := 0
var shots: Array = []


func _ready() -> void:
	fig = Node2D.new()
	fig.set_script(preload("res://scripts/figure.gd"))
	fig.idle_only = true
	fig.standalone_facing = 1
	fig.frozen_time = 1.0
	add_child(fig)
	shots = [
		["kaji", "#111216", 1.0, _pose_kaji(), "", 0.0],
		["udin", "#111216", 1.0, _pose_kaji(), "", 0.0],
		["zeno", "#2b3140", 1.8, _pose_zeno(), "", 0.0],
		["yui", "#20242f", 2.18, _pose_yui(), "", 0.0],
		["zeton", "#111216", 2.0, _pose_zeton(), "", 0.0],
		["kaji-serang", "#111216", 1.6, _pose_kaji(), "slash", 0.65],
		["udin-serang", "#111216", 1.6, _pose_kaji(), "punch", 0.65],
		["zeno-serang", "#2b3140", 1.8, _pose_zeno(), "fire_punch", 0.65],
		["yui-serang", "#20242f", 2.18, _pose_yui(), "katana_down", 0.65],
		["zeton-serang", "#111216", 2.0, _pose_zeton(), "heavy_punch", 0.65],
	]
	_apply(0)


func _apply(i: int) -> void:
	var s: Array = shots[i]
	var id := String(s[0]).split("-")[0]
	bg = Color(s[1])
	fig.set_character(id)
	fig.scale = Vector2.ONE * (float(s[2]) / K)
	fig.position = Vector2(760, 980)
	fig.pose_override = s[3]
	fig.combat_pose = s[4]
	fig.combat_pose_t = s[5]
	fig._joints = fig._compute_pose()
	queue_redraw()
	fig.queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1920, 1080), bg)


func _process(delta: float) -> void:
	t += delta
	if t >= 0.7:
		t = 0.0
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var path := "/tmp/sama-%s.png" % shots[step][0]
		img.save_png(path)
		print("SHOT ", path)
		step += 1
		if step >= shots.size():
			get_tree().quit()
		else:
			_apply(step)


# --- Pose skeleton promosi frame 0 (unit dunia, y ke bawah) -------

func _w(x: float, y: float) -> Vector2:
	return Vector2(x, y) * K


func _dir(deg: float, len: float) -> Vector2:
	# Sudut sumber: 0 = bawah, 90 = depan, 180 = atas.
	return Vector2(sin(deg_to_rad(deg)), cos(deg_to_rad(deg))) * len


func _ik(from: Vector2, to: Vector2, l1: float, l2: float,
		bend: float) -> Vector2:
	var d0 := to - from
	var d := minf(d0.length(), l1 + l2 - 0.01)
	var base := atan2(d0.x, d0.y)
	var off := acos(clampf((l1 * l1 + d * d - l2 * l2)
		/ (2.0 * l1 * d), -1.0, 1.0))
	var ang := base + bend * off
	return from + Vector2(sin(ang), cos(ang)) * l1


func _pose(hip: Vector2, neck: Vector2, head: Vector2,
		elbow_n: Vector2, hand_n: Vector2, elbow_f: Vector2,
		hand_f: Vector2, knee_n: Vector2, foot_n: Vector2,
		knee_f: Vector2, foot_f: Vector2) -> Dictionary:
	return {
		"hip": hip * K, "neck": neck * K, "head": head * K,
		"shoulder": neck * K,
		"elbow_near": elbow_n * K, "hand_near": hand_n * K,
		"elbow_far": elbow_f * K, "hand_far": hand_f * K,
		"knee_near": knee_n * K, "ankle_near": foot_n * K,
		"toe_near": foot_n * K,
		"knee_far": knee_f * K, "ankle_far": foot_f * K,
		"toe_far": foot_f * K,
	}


func _pose_kaji() -> Dictionary:
	# StickmanDuel pose ready (base): lean8 thF38 shF4 thB-12
	# shB-42 uaF45 faF95 uaB-35 faB15.
	var dy_f := 82.0 * cos(deg_to_rad(38.0)) \
		+ 82.0 * cos(deg_to_rad(4.0))
	var dy_b := 82.0 * cos(deg_to_rad(-12.0)) \
		+ 82.0 * cos(deg_to_rad(-42.0))
	var hip := Vector2(0, -6.5 - maxf(dy_f, dy_b))
	var knee_n := hip + _dir(38, 82)
	var foot_n := knee_n + _dir(4, 82)
	var knee_f := hip + _dir(-12, 82)
	var foot_f := knee_f + _dir(-42, 82)
	var neck := hip + Vector2(sin(deg_to_rad(8.0)),
		-cos(deg_to_rad(8.0))) * 140.0
	var head := neck + Vector2(sin(deg_to_rad(8.0)),
		-cos(deg_to_rad(8.0))) * 42.0
	var elbow_n := neck + _dir(45, 62)
	var hand_n := elbow_n + _dir(95, 58)
	var elbow_f := neck + _dir(-35, 62)
	var hand_f := elbow_f + _dir(15, 58)
	return _pose(hip, neck, head, elbow_n, hand_n, elbow_f, hand_f,
		knee_n, foot_n, knee_f, foot_f)


func _pose_zeno() -> Dictionary:
	# StickmanDark frame 0: breath=sway=0.
	var leg_h := minf(82.0 * cos(deg_to_rad(-17.0))
		+ 82.0 * cos(deg_to_rad(-6.0)),
		82.0 * cos(deg_to_rad(15.0)) + 82.0 * cos(deg_to_rad(5.0)))
	var foot_f := Vector2(-82.0 * sin(deg_to_rad(17.0))
		- 82.0 * sin(deg_to_rad(6.0)), -6.5)
	var foot_n := Vector2(82.0 * sin(deg_to_rad(15.0))
		+ 82.0 * sin(deg_to_rad(5.0)), -6.5)
	var hip := Vector2(0, -6.5 - leg_h + 7.0)
	var knee_f := _ik(hip, foot_f, 82, 82, -1)
	var knee_n := _ik(hip, foot_n, 82, 82, 1)
	var neck := hip + _dir(175, 140)
	var head := neck + _dir(163, 42)
	var elbow_f := neck + _dir(-34, 62)
	var hand_f := elbow_f + _dir(-6, 58)
	var elbow_n := neck + _dir(38, 62)
	var hand_n := elbow_n + _dir(14, 58)
	return _pose(hip, neck, head, elbow_n, hand_n, elbow_f, hand_f,
		knee_n, foot_n, knee_f, foot_f)


func _pose_yui() -> Dictionary:
	# StickmanSamuraiPixel frame 0: breath=sway=0.
	var foot_n := Vector2(64, -6.5)
	var foot_f := Vector2(-80, -6.5)
	var hip := Vector2(0, -148)
	var knee_n := _ik(hip, foot_n, 82, 82, 1)
	var knee_f := _ik(hip, foot_f, 82, 82, 1)
	var neck := hip + _dir(171, 140)
	var head := neck + _dir(167, 42)
	var axis := _dir(100, 1)
	var hand_n := neck + Vector2(80, 54)
	var hand_f := hand_n - axis * 34.0
	var elbow_n := _ik(neck, hand_n, 62, 58, -1)
	var elbow_f := _ik(neck, hand_f, 62, 58, -1)
	return _pose(hip, neck, head, elbow_n, hand_n, elbow_f, hand_f,
		knee_n, foot_n, knee_f, foot_f)


func _pose_zeton() -> Dictionary:
	# StickmanZetonV3 frame 0: breath=sway=flex=0, flex depan.
	var hip := Vector2(0, -152)
	var knee_n := hip + _dir(30, 82)
	var foot_n := knee_n + _dir(10, 82)
	var knee_f := hip + _dir(-30, 82)
	var foot_f := knee_f + _dir(-10, 82)
	var neck := hip + Vector2(0, -140)
	var head := neck + Vector2(0, -42)
	var elbow_n := neck + Vector2(94, 40)
	var hand_n := elbow_n + Vector2(20, -76)
	var elbow_f := neck + Vector2(-94, 40)
	var hand_f := elbow_f + Vector2(-20, -76)
	return _pose(hip, neck, head, elbow_n, hand_n, elbow_f, hand_f,
		knee_n, foot_n, knee_f, foot_f)
